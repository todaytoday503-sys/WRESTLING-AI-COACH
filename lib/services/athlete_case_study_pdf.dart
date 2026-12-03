import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../utils/arabic_pdf_text.dart';

/// Exports the full single-athlete case-study and the separate load-guidance PDF.
class AthleteCaseStudyPdf {
  static String _v(Object? value) =>
      value == null || value.toString().trim().isEmpty
          ? 'غير مسجل'
          : value.toString();

  static pw.Widget _heading(String title, font) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 12, bottom: 6),
    child: ArabicPdfText.text(title, font, size: 13, color: PdfColors.blue900),
  );

  static pw.Widget _line(String label, Object? value, font) =>
      ArabicPdfText.text('$label: ${_v(value)}', font, size: 9);

  static List<pw.Widget> _rows(
    List<Map<String, Object?>> rows,
    List<String> fields,
    font,
  ) => rows.map((row) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: ArabicPdfText.text(
      fields.map((field) => '${field}: ${_v(row[field])}').join('  |  '),
      font,
      size: 8,
    ),
  )).toList();

  static Future<Uint8List> buildFullReport(
      Map<String, Object?> report) async {
    final font = await ArabicPdfText.loadFont();
    final athlete = Map<String, Object?>.from(
        report['athlete'] as Map? ?? const {});
    final testsBefore = (report['baseline_tests'] as List? ?? const [])
        .whereType<Map>().map((e) => Map<String, Object?>.from(e)).toList();
    final testsAfter = (report['post_tests'] as List? ?? const [])
        .whereType<Map>().map((e) => Map<String, Object?>.from(e)).toList();
    final comparisons = (report['test_comparisons'] as List? ?? const [])
        .whereType<Map>().map((e) => Map<String, Object?>.from(e)).toList();
    final sessions = (report['completed_sessions'] as List? ?? const [])
        .whereType<Map>().map((e) => Map<String, Object?>.from(e)).toList();
    final loads = (report['actual_loads'] as List? ?? const [])
        .whereType<Map>().map((e) => Map<String, Object?>.from(e)).toList();
    final guidance = (report['load_guidance'] as List? ?? const [])
        .whereType<Map>().map((e) => Map<String, Object?>.from(e)).toList();
    final program = Map<String, Object?>.from(
        report['program'] as Map? ?? const {});
    final goals = (report['approved_goals'] as List? ?? const [])
        .map((e) => e.toString()).toList();
    final initial = Map<String, Object?>.from(
        report['initial_measurements'] as Map? ?? const {});
    final finalMeasures = Map<String, Object?>.from(
        report['final_measurements'] as Map? ?? const {});
    final measurementChanges =
        (report['measurement_comparisons'] as List? ?? const [])
            .whereType<Map>().map((e) => Map<String, Object?>.from(e)).toList();

    final pdf = pw.Document();
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: pw.TextDirection.rtl,
      margin: const pw.EdgeInsets.all(28),
      header: (_) => pw.Align(
        alignment: pw.Alignment.center,
        child: ArabicPdfText.text('WRESTLING AI COACH', font, size: 11),
      ),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.center,
        child: ArabicPdfText.text(
          'صفحة ${context.pageNumber} من ${context.pagesCount}',
          font, size: 8),
      ),
      build: (_) => [
        ArabicPdfText.text('ملف الإنجاز التدريبي الشامل للاعب', font, size: 19),
        pw.SizedBox(height: 6),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(8),
          color: PdfColors.orange50,
          child: ArabicPdfText.text(
            report['demo_only'] == true
              ? 'نموذج تجريبي ببيانات افتراضية — لا يمثل نتائج لاعب حقيقي.'
              : 'تقرير مبني على السجلات المدخلة في التطبيق؛ راجع اكتمال البيانات.',
            font, size: 9, color: PdfColors.deepOrange900),
        ),
        _heading('1. البيانات الأساسية للاعب', font),
        _line('الاسم', athlete['name'], font),
        _line('تاريخ الميلاد', athlete['birth_date'], font),
        _line('نوع المصارعة', athlete['wrestling_style'], font),
        _line('الخبرة التدريبية', athlete['training_experience_years'], font),
        _heading('2. القياسات الجسمية الأولية', font),
        ..._rows(initial.entries.map((e) => {'measurement': e.key, 'value': e.value}).toList(),
          ['measurement', 'value'], font),
        _heading('3. الاختبارات البدنية والمهارية القبلية', font),
        ..._rows(testsBefore, ['test_name','result_value','unit','recorded_at'], font),
        _heading('4. الأهداف المعتمدة', font),
        ...goals.map((g) => ArabicPdfText.text('• $g', font, size: 9)),
        _heading('5. البرنامج التدريبي', font),
        _line('اسم البرنامج', program['name'], font),
        _line('الهدف العام', program['objective'], font),
        _line('المدة', program['duration'], font),
        ..._rows((program['phases'] as List? ?? const [])
          .whereType<Map>().map((e) => Map<String,Object?>.from(e)).toList(),
          ['phase','duration','objective'], font),
        _heading('6. الوحدات والتدريبات المنفذة', font),
        ..._rows(sessions, ['session_date','phase','objective','approved_exercises','completed'], font),
        _heading('7. توجيه وتقنين الأحمال', font),
        ..._rows(guidance, ['phase','session','intensity','volume','rest','rationale'], font),
        _heading('8. الأحمال الفعلية المسجلة', font),
        ..._rows(loads, ['session_date','rpe','actual_duration_minutes','session_load'], font),
        _heading('9. القياسات الجسمية البعدية', font),
        ..._rows(finalMeasures.entries.map((e) => {'measurement':e.key,'value':e.value}).toList(),
          ['measurement','value'], font),
        _heading('10. الاختبارات البعدية', font),
        ..._rows(testsAfter, ['test_name','result_value','unit','recorded_at'], font),
        _heading('11. الفروق والتغيرات القبلية والبعدية', font),
        ..._rows(comparisons,
          ['test_name','baseline','follow_up','difference','unit','improvement_percent'], font),
        ..._rows(measurementChanges,
          ['measurement','baseline','follow_up','difference','percent_change'], font),
        _heading('12. الاستنتاجات والتوصيات', font),
        ...((report['conclusions'] as List? ?? const [])
          .map((e) => ArabicPdfText.text('• ${e}', font, size: 9))),
        ...((report['recommendations'] as List? ?? const [])
          .map((e) => ArabicPdfText.text('• ${e}', font, size: 9))),
        ArabicPdfText.text(_v(report['analysis_note']), font, size: 8,
          color: PdfColors.grey700),
      ],
    ));
    return pdf.save();
  }

  static Future<Uint8List> buildLoadGuidance(
      Map<String, Object?> report) async {
    final font = await ArabicPdfText.loadFont();
    final athlete = Map<String, Object?>.from(
        report['athlete'] as Map? ?? const {});
    final guidance = (report['load_guidance'] as List? ?? const [])
        .whereType<Map>().map((e) => Map<String, Object?>.from(e)).toList();
    final pdf = pw.Document();
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: pw.TextDirection.rtl,
      margin: const pw.EdgeInsets.all(30),
      build: (_) => [
        ArabicPdfText.text('توجيه وتقنين الأحمال التدريبية للاعب', font, size: 18),
        _line('اسم اللاعب', athlete['name'], font),
        _line('الوزن', athlete['weight_kg'], font),
        ..._rows(guidance,
          ['phase','session','intensity','volume','rest','rationale','adjustment_rule'], font),
        ArabicPdfText.text(
          'هذه التوجيهات مقترحات للمراجعة والاعتماد من المدرب، ولا تُطبق تلقائيًا دون مراجعة حالة اللاعب.',
          font, size: 9, color: PdfColors.grey700),
      ],
    ));
    return pdf.save();
  }
}
