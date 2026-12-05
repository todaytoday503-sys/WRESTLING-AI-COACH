import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf_text_shaper/pdf_text_shaper.dart';

import '../utils/arabic_pdf_text.dart';

class ProgramAssessmentPdf {
  static Future<Uint8List> build({
    required Map<String, Object?> program,
    required List<Map<String, Object?>> athletes,
    required List<Map<String, Object?>> records,
  }) async {
    final font = await ArabicPdfText.loadFont();
    try {
      final pdf = pw.Document();
      final athleteSections = <pw.Widget>[];
      for (final athlete in athletes) {
        final athleteId = athlete['id'];
        final own = records.where((r) => r['athlete_id'] == athleteId).toList();
        final grouped = <String, List<Map<String, Object?>>>{};
        for (final row in own) {
          grouped.putIfAbsent(row['test_key'].toString(), () => []).add(row);
        }
        final rows = <List<String>>[];
        for (final values in grouped.values) {
          final preRows = values.where((r) => r['measurement_stage'] == 'pre').toList();
          final postRows = values.where((r) => r['measurement_stage'] == 'post').toList();
          if (preRows.isEmpty) continue;
          final pre = preRows.first;
          final post = postRows.isEmpty ? null : postRows.first;
          final before = (pre['result_value'] as num).toDouble();
          final after = post == null ? null : (post['result_value'] as num).toDouble();
          final delta = after == null ? null : after - before;
          final direction = pre['direction']?.toString() ?? 'neutral';
          var status = 'لم يسجل بعد';
          if (after != null) {
            if (direction == 'neutral') {
              status = 'يحتاج معيارًا خارجيًا';
            } else if (delta == 0) {
              status = 'ثبات';
            } else {
              final change = delta ?? 0;
              final improved = direction == 'higher' ? change > 0 : change < 0;
              status = improved ? 'تحسن' : 'تراجع';
            }
          }
          final percent = after == null || before == 0 ? '-' : '${(delta! / before * 100).toStringAsFixed(1)}%';
          rows.add([
            pre['test_name'].toString(),
            '$before ${pre['unit']}',
            after == null ? '-' : '$after ${pre['unit']}',
            delta == null ? '-' : '${delta > 0 ? '+' : ''}$delta',
            percent,
            status,
          ]);
        }
        athleteSections.addAll([
          pw.SizedBox(height: 12),
          ArabicPdfText.text('المصارع: ${athlete['name'] ?? 'غير محدد'}', font, size: 13),
          if (rows.isEmpty)
            ArabicPdfText.text('لا توجد قياسات قبلية مسجلة لهذا المصارع في البرنامج.', font, size: 9)
          else
            ArabicPdfText.table(
              ['الاختبار', 'قبلي', 'بعدي', 'التغير', 'النسبة', 'النتيجة'],
              rows,
              font,
              fontSize: 7,
            ),
        ]);
      }
      pdf.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: const pw.EdgeInsets.all(28),
        header: (_) => pw.Center(
          child: pw.Text('WRESTLING AI COACH',
            style: pw.TextStyle(fontSize: 14, color: PdfColors.blue900)),
        ),
        footer: (ctx) => pw.Center(
          child: ArabicPdfText.text('صفحة ${ctx.pageNumber} من ${ctx.pagesCount}',
            font, size: 8, align: ShapedTextAlign.center),
        ),
        build: (_) => [
          pw.SizedBox(height: 12),
          ArabicPdfText.text('تقرير القياسات القبلية والبعدية للبرنامج', font, size: 19),
          pw.SizedBox(height: 8),
          ArabicPdfText.text('اسم البرنامج: ${program['name'] ?? '-'}', font, size: 12),
          ArabicPdfText.text('الهدف: ${program['objective'] ?? 'غير محدد'}', font, size: 9),
          ArabicPdfText.text('تاريخ التقرير: ${DateTime.now().toIso8601String().split('T').first}', font, size: 8),
          pw.SizedBox(height: 12),
          ArabicPdfText.text('عدد المصارعين المرتبطين: ${athletes.length}', font, size: 10),
          ...athleteSections,
          pw.SizedBox(height: 14),
          ArabicPdfText.text(
            'طريقة القراءة: يحسب التغير بطرح القياس القبلي من البعدي. يحدد اتجاه الاختبار ما إذا كانت الزيادة أو النقصان تحسنًا. لا تحسب النسبة عند كون القياس القبلي صفرًا، ولا يصدر حكم آلي للاختبارات ذات الاتجاه المحايد.',
            font, size: 8, color: PdfColors.grey700),
          pw.SizedBox(height: 6),
          ArabicPdfText.text(
            'هذا التقرير يعرض القياسات التي أُدخلت صراحةً لهذا البرنامج فقط، ولا يضم سجلات الاختبارات العامة أو برامج أخرى.',
            font, size: 8, color: PdfColors.grey700),
        ],
      ));
      return await pdf.save();
    } finally {
      font.dispose();
    }
  }
}
