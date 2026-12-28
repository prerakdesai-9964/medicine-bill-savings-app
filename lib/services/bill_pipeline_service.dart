import '../models/medicine_models.dart';
import 'bill_parser_service.dart';
import 'catalogue_matcher_service.dart';
import 'ocr_service.dart';

class BillPipelineService {
  final OcrService _ocrService = OcrService();
  final BillParserService _parserService = BillParserService();
  final CatalogueMatcherService _matcherService = CatalogueMatcherService();

  bool _isCatalogueLoaded = false;

  Future<void> init() async {
    if (!_isCatalogueLoaded) {
      await _matcherService.loadCatalogue();
      _isCatalogueLoaded = true;
    }
  }

  /// Step 1 (Scan -> Review Screen): Extracts and parses medicine rows from a bill image.
  Future<List<ExtractedBillItem>> scanAndParseBill(String imagePath) async {
    await init();
    final positionedLines = await _ocrService.extractPositionedLines(imagePath);
    return _parserService.parsePositionedLines(positionedLines);
  }

  /// Step 2 (Review Screen -> Comparison & Savings Screen):
  /// Re-evaluates items after the user edits any OCR fields.
  Future<BillSavingsSummary> compareAndCalculateSavings(
    List<ExtractedBillItem> reviewedItems,
  ) async {
    await init();
    return _matcherService.evaluateBill(reviewedItems);
  }

  /// Backup demo dataset (includes verified matches and one 'No verified match' item).
  List<ExtractedBillItem> getBackupDemoBillItems() {
    return [
      ExtractedBillItem(
        brandName: 'Dolo 650',
        strength: '650 mg',
        quantity: 15,
        totalPriceInr: 33.0,
      ),
      ExtractedBillItem(
        brandName: 'Pan 40',
        strength: '40 mg',
        quantity: 15,
        totalPriceInr: 155.0,
      ),
      ExtractedBillItem(
        brandName: 'Vitamin C Chewable',
        strength: '500 mg',
        quantity: 10,
        totalPriceInr: 48.0,
      ),
    ];
  }

  void dispose() {
    _ocrService.dispose();
  }
}
