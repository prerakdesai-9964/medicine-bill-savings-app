import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Represents a single extracted text line along with its vertical position,
/// which helps group medicine names and prices printed on the same bill row.
class OcrLineItem {
  final String text;
  final double top;
  final double left;

  OcrLineItem({
    required this.text,
    required this.top,
    required this.left,
  });
}

class OcrService {
  final TextRecognizer _textRecognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );

  /// Extracts clean, trimmed text lines from a sample bill image path.
  Future<List<String>> extractLinesFromImage(String imagePath) async {
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final RecognizedText recognizedText =
          await _textRecognizer.processImage(inputImage);

      final List<String> lines = [];
      for (final TextBlock block in recognizedText.blocks) {
        for (final TextLine line in block.lines) {
          final cleaned = line.text.trim();
          if (cleaned.isNotEmpty) {
            lines.add(cleaned);
          }
        }
      }
      return lines;
    } catch (e) {
      throw Exception('OCR extraction failed: $e');
    }
  }

  /// Extracts text lines with bounding-box coordinates and sorts them top-to-bottom.
  /// Useful when a pharmacy bill prints medicine names on the left and prices on the right.
  Future<List<OcrLineItem>> extractPositionedLines(String imagePath) async {
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final RecognizedText recognizedText =
          await _textRecognizer.processImage(inputImage);

      final List<OcrLineItem> items = [];
      for (final TextBlock block in recognizedText.blocks) {
        for (final TextLine line in block.lines) {
          final cleaned = line.text.trim();
          if (cleaned.isNotEmpty) {
            items.add(
              OcrLineItem(
                text: cleaned,
                top: line.boundingBox.top,
                left: line.boundingBox.left,
              ),
            );
          }
        }
      }

      // Sort top-to-bottom, then left-to-right for items on roughly the same row
      items.sort((a, b) {
        if ((a.top - b.top).abs() < 12.0) {
          return a.left.compareTo(b.left);
        }
        return a.top.compareTo(b.top);
      });

      return items;
    } catch (e) {
      throw Exception('Positioned OCR extraction failed: $e');
    }
  }

  /// Releases native ML Kit resources when done.
  void dispose() {
    _textRecognizer.close();
  }
}
