import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import '../models/medicine_models.dart';

/// Holds the comparison result for a single extracted bill item.
class MedicineComparisonResult {
  final ExtractedBillItem originalItem;
  final CatalogueMedicine? matchedCatalogEntry;
  final CatalogueMedicine? verifiedAlternative;
  final double estimatedSavingInr;
  final String statusMessage;

  MedicineComparisonResult({
    required this.originalItem,
    this.matchedCatalogEntry,
    this.verifiedAlternative,
    required this.estimatedSavingInr,
    required this.statusMessage,
  });

  bool get hasVerifiedMatch => verifiedAlternative != null;
}

/// Holds the full bill-level comparison and savings summary.
class BillSavingsSummary {
  final List<MedicineComparisonResult> items;
  final double originalTotalInr;
  final double totalEstimatedSavingInr;
  final double estimatedSavingPercentage;

  BillSavingsSummary({
    required this.items,
    required this.originalTotalInr,
    required this.totalEstimatedSavingInr,
    required this.estimatedSavingPercentage,
  });
}

class CatalogueMatcherService {
  List<CatalogueMedicine> _catalogue = [];

  /// Loads the local demo JSON catalogue from Flutter assets.
  Future<void> loadCatalogue({
    String assetPath = 'assets/data/demo_catalogue.json',
  }) async {
    final rawJson = await rootBundle.loadString(assetPath);
    final List<dynamic> decoded = json.decode(rawJson) as List<dynamic>;
    _catalogue = decoded
        .map((entry) => CatalogueMedicine.fromJson(entry as Map<String, dynamic>))
        .toList();
  }

  /// Allows direct injection for unit tests or fallback demo data.
  void loadFromList(List<CatalogueMedicine> entries) {
    _catalogue = entries;
  }

  String _normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  bool _sameIngredients(List<String> a, List<String> b) {
    if (a.length != b.length || a.isEmpty) return false;
    final setA = a.map(_normalize).toSet();
    final setB = b.map(_normalize).toSet();
    return setA.length == setB.length && setA.containsAll(setB);
  }

  /// Matches extracted bill items against the demo catalogue conservatively.
  /// Only suggests a lower-cost alternative when active ingredients, strength,
  /// dosage form, and equivalence_review == 'verified_for_demo' all match.
  BillSavingsSummary evaluateBill(List<ExtractedBillItem> extractedItems) {
    final List<MedicineComparisonResult> results = [];
    double originalTotal = 0.0;
    double totalSaving = 0.0;

    for (final item in extractedItems) {
      originalTotal += item.totalPriceInr;

      if (item.strength.trim().isEmpty) {
        results.add(
          MedicineComparisonResult(
            originalItem: item,
            estimatedSavingInr: 0.0,
            statusMessage: 'No verified match (missing strength)',
          ),
        );
        continue;
      }

      // 1. Identify the billed medicine in the verified demo catalogue
      CatalogueMedicine? billedCatalogMatch;
      final normalizedBillName = _normalize(item.brandName);
      final normalizedBillStrength = _normalize(item.strength);

      for (final entry in _catalogue) {
        if (entry.equivalenceReview != 'verified_for_demo') continue;
        final catalogName = _normalize(entry.brandName);
        final catalogStrength = _normalize(entry.strength);

        if (catalogStrength == normalizedBillStrength &&
            (catalogName.contains(normalizedBillName) ||
                normalizedBillName.contains(catalogName))) {
          billedCatalogMatch = entry;
          break;
        }
      }

      if (billedCatalogMatch == null) {
        results.add(
          MedicineComparisonResult(
            originalItem: item,
            estimatedSavingInr: 0.0,
            statusMessage: 'No verified match',
          ),
        );
        continue;
      }

      // 2. Find a lower-unit-price equivalent with identical ingredients, strength & form
      CatalogueMedicine? bestAlternative;
      double bestUnitPrice = item.unitPriceInr;

      for (final candidate in _catalogue) {
        if (candidate.equivalenceReview != 'verified_for_demo') continue;
        if (_normalize(candidate.brandName) ==
            _normalize(billedCatalogMatch.brandName)) {
          continue;
        }

        final bool exactStrength =
            _normalize(candidate.strength) == _normalize(billedCatalogMatch.strength);
        final bool exactForm =
            _normalize(candidate.dosageForm) == _normalize(billedCatalogMatch.dosageForm);
        final bool exactIngredients = _sameIngredients(
          candidate.activeIngredients,
          billedCatalogMatch.activeIngredients,
        );

        if (exactStrength &&
            exactForm &&
            exactIngredients &&
            candidate.unitPriceInr < bestUnitPrice) {
          bestUnitPrice = candidate.unitPriceInr;
          bestAlternative = candidate;
        }
      }

      if (bestAlternative == null) {
        results.add(
          MedicineComparisonResult(
            originalItem: item,
            matchedCatalogEntry: billedCatalogMatch,
            estimatedSavingInr: 0.0,
            statusMessage: 'No verified match',
          ),
        );
      } else {
        // Per-item estimated saving = (original unit price - alternative unit price) x quantity
        final double itemSaving =
            (item.unitPriceInr - bestAlternative.unitPriceInr) * item.quantity;
        final double safeSaving = itemSaving > 0 ? itemSaving : 0.0;
        totalSaving += safeSaving;

        results.add(
          MedicineComparisonResult(
            originalItem: item,
            matchedCatalogEntry: billedCatalogMatch,
            verifiedAlternative: bestAlternative,
            estimatedSavingInr: safeSaving,
            statusMessage: 'Verified demo match (pharmacist/doctor approval required)',
          ),
        );
      }
    }

    // Estimated saving percentage = (total estimated saving / original total price) x 100
    final double savingPercentage =
        originalTotal > 0 ? (totalSaving / originalTotal) * 100.0 : 0.0;

    return BillSavingsSummary(
      items: results,
      originalTotalInr: originalTotal,
      totalEstimatedSavingInr: totalSaving,
      estimatedSavingPercentage: savingPercentage,
    );
  }
}
