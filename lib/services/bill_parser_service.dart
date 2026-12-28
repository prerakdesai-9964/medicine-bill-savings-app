import '../models/medicine_models.dart';
import 'ocr_service.dart';

class BillParserService {
  // Common non-medicine header/footer words on pharmacy receipts
  static final RegExp _ignoreLineRegex = RegExp(
    r'\b(total|gst|cgst|sgst|discount|tax|invoice|bill\s*no|date|doctor|dr\.|patient|pharmacy|chemist|address|phone|mob|qty|rate|amount|mrp|batch|exp)\b',
    caseSensitive: false,
  );

  // Matches strengths like "500 mg", "650mg", "5 ml", "40 mg", "1 g"
  static final RegExp _strengthRegex = RegExp(
    r'(\d+(?:\.\d+)?)\s*(mg|ml|mcg|g|iu)\b',
    caseSensitive: false,
  );

  // Matches currency/decimal prices like "120.00", "₹ 85.50", "Rs. 45"
  static final RegExp _priceRegex = RegExp(
    r'(?:₹|rs\.?|inr)?\s*(\d+(?:\.\d{1,2}))\b',
    caseSensitive: false,
  );

  // Matches standalone integer quantities (1 to 99)
  static final RegExp _qtyRegex = RegExp(r'\b([1-9]\d?)\b');

  /// Groups positioned OCR items into horizontal bill rows and parses medicine details.
  List<ExtractedBillItem> parsePositionedLines(List<OcrLineItem> items) {
    if (items.isEmpty) return [];

    // 1. Group items that share roughly the same Y-coordinate (same printed row)
    final List<List<OcrLineItem>> rows = [];
    for (final item in items) {
      if (rows.isEmpty || (item.top - rows.last.first.top).abs() > 14.0) {
        rows.add([item]);
      } else {
        rows.last.add(item);
      }
    }

    final List<ExtractedBillItem> extractedItems = [];

    for (final row in rows) {
      row.sort((a, b) => a.left.compareTo(b.left));
      final fullRowText = row.map((e) => e.text).join(' ').trim();

      // Skip headers, store info, and tax/total rows
      if (fullRowText.length < 4 || _ignoreLineRegex.hasMatch(fullRowText)) {
        continue;
      }

      // 2. Extract strength (e.g., "650 mg")
      final strengthMatch = _strengthRegex.firstMatch(fullRowText);
      final String strength = strengthMatch != null
          ? '${strengthMatch.group(1)} ${strengthMatch.group(2)!.toLowerCase()}'
          : '';

      // 3. Extract price (usually the rightmost number on a pharmacy bill row)
      final priceMatches = _priceRegex.allMatches(fullRowText).toList();
      if (priceMatches.isEmpty) continue; // Not a priced line item

      final double? totalPrice = double.tryParse(priceMatches.last.group(1)!);
      if (totalPrice == null || totalPrice <= 0) continue;

      // 4. Clean out strength and trailing price to isolate medicine name & quantity
      String remaining = fullRowText;
      if (strengthMatch != null) {
        remaining = remaining.replaceFirst(strengthMatch.group(0)!, ' ');
      }
      remaining = remaining.replaceFirst(priceMatches.last.group(0)!, ' ').trim();

      // 5. Look for a standalone integer quantity (defaults to 1 if uncertain)
      int quantity = 1;
      bool uncertainQty = true;
      final qtyMatch = _qtyRegex.firstMatch(remaining);
      if (qtyMatch != null) {
        final parsedQty = int.tryParse(qtyMatch.group(1)!);
        if (parsedQty != null && parsedQty > 0 && parsedQty <= 50) {
          quantity = parsedQty;
          uncertainQty = false;
          remaining = remaining.replaceFirst(qtyMatch.group(0)!, ' ');
        }
      }

      // 6. Clean leftover punctuation/serial numbers to get the medicine brand name
      final brandName = remaining
          .replaceAll(RegExp(r'^[\d\.\-\)\s]+'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      if (brandName.length < 2) continue;

      extractedItems.add(
        ExtractedBillItem(
          brandName: brandName,
          strength: strength,
          quantity: quantity,
          totalPriceInr: totalPrice,
          needsReview: strength.isEmpty || uncertainQty,
        ),
      );
    }

    return extractedItems;
  }
}
