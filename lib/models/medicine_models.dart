/// Represents a single medicine line extracted from the bill via OCR
/// (editable by the user on the Review screen).
class ExtractedBillItem {
  String brandName;
  String strength;
  int quantity;
  double totalPriceInr;
  bool needsReview;

  ExtractedBillItem({
    required this.brandName,
    required this.strength,
    required this.quantity,
    required this.totalPriceInr,
    this.needsReview = false,
  });

  double get unitPriceInr =>
      quantity > 0 ? totalPriceInr / quantity : totalPriceInr;

  Map<String, dynamic> toJson() => {
        'brand_name': brandName,
        'strength': strength,
        'quantity': quantity,
        'total_price_inr': totalPriceInr,
        'unit_price_inr': unitPriceInr,
        'needs_review': needsReview,
      };
}

/// Represents a verified medicine record in your local demo JSON catalogue.
class CatalogueMedicine {
  final String brandName;
  final List<String> activeIngredients;
  final String strength;
  final String dosageForm;
  final int packQuantity;
  final double samplePriceInr;
  final String equivalenceReview;
  final String sourceNote;

  CatalogueMedicine({
    required this.brandName,
    required this.activeIngredients,
    required this.strength,
    required this.dosageForm,
    required this.packQuantity,
    required this.samplePriceInr,
    required this.equivalenceReview,
    required this.sourceNote,
  });

  double get unitPriceInr =>
      packQuantity > 0 ? samplePriceInr / packQuantity : samplePriceInr;

  factory CatalogueMedicine.fromJson(Map<String, dynamic> json) {
    return CatalogueMedicine(
      brandName: json['brand_name'] as String,
      activeIngredients: List<String>.from(json['active_ingredients'] as List),
      strength: json['strength'] as String,
      dosageForm: json['dosage_form'] as String,
      packQuantity: (json['pack_quantity'] as num).toInt(),
      samplePriceInr: (json['sample_price_inr'] as num).toDouble(),
      equivalenceReview: json['equivalence_review'] as String,
      sourceNote: json['source_note'] as String,
    );
  }
}
