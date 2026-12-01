import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf_text_shaper/pdf_text_shaper.dart';

class ArabicPdfText {
  static Future<ShapedFont> loadFont() async {
    final data = await rootBundle.load('assets/fonts/NotoSansArabic.ttf');
    final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    return ShapedFont.fromBytes(bytes, name: 'Noto Sans Arabic');
  }

  static pw.Widget text(
    String value,
    ShapedFont font, {
    double size = 10,
    PdfColor color = PdfColors.black,
    ShapedTextAlign align = ShapedTextAlign.start,
  }) {
    return ShapedText(
      value,
      style: ShapedTextStyle(
        font: font,
        fontSize: size,
        color: color,
        align: align,
        direction: ShapedTextDirection.auto,
        preserveUnicodeText: true,
      ),
    );
  }

  static pw.Widget table(
    List<String> headers,
    List<List<String>> rows,
    ShapedFont font, {
    double fontSize = 8,
  }) {
    pw.Widget cell(String value, {bool header = false}) {
      return pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.all(5),
        color: header ? PdfColors.blue900 : null,
        child: text(
          value,
          font,
          size: header ? fontSize : fontSize,
          color: header ? PdfColors.white : PdfColors.black,
          align: ShapedTextAlign.center,
        ),
      );
    }

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
      children: [
        pw.TableRow(
          children: headers.map((value) => cell(value, header: true)).toList(),
        ),
        ...rows.map(
          (row) => pw.TableRow(
            children: List.generate(
              headers.length,
              (index) => cell(index < row.length ? row[index] : ''),
            ),
          ),
        ),
      ],
    );
  }
}
