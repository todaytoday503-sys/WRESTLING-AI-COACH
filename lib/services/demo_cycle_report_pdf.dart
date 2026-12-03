import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../utils/arabic_pdf_text.dart';

/// Creates a printable PDF for the isolated, fictional demo cycle only.
class DemoCycleReportPdf {
  static String _value(Object? value) =>
      value == null || value.toString().trim().isEmpty
          ? 'غير مسجل'
          : value.toString();

  static pw.Widget _line(String label, Object? value, font) =>
      ArabicPdfText.text('$label: ${_value(value)}', font, size: 10);

  static pw.Widget _heading(String value, font) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 12, bottom: 6),
        child: ArabicPdfText.text(
          value,
          font,
          size: 13,
          color: PdfColors.blue900,
        ),
      );

  static Future<Uint8List> build(Map<String, Object?> report) async {
    final font = await ArabicPdfText.loadFont();
    final tests = (report['latest_tests'] as List? ?? const [])
        .whereType<Map>()
        .map((row) => Map<String, Object?>.from(row))
        .toList();
    final goals = (report['selected_goals'] as List? ?? const [])
        .map((item) => item.toString())
        .toList();
    final drills = (report['example_drills'] as List? ?? const [])
        .map((item) => item.toString())
        .toList();
    final limitations = (report['limitations'] as List? ?? const [])
        .map((item) => item.toString())
        .toList();
    final comparison = report['comparison'] is Map
        ? Map<String, Object?>.from(report['comparison'] as Map)
        : null;

    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: const pw.EdgeInsets.all(30),
        header: (_) => pw.Align(
          alignment: pw.Alignment.center,
          child: ArabicPdfText.text(
            'WRESTLING AI COACH',
            font,
            size: 12,
            color: PdfColors.blue900,
          ),
        ),
        footer: (context) => pw.Align(
          alignment: pw.Alignment.center,
          child: ArabicPdfText.text(
            'صفحة ${context.pageNumber} من ${context.pagesCount} • تقرير تجريبي',
            font,
            size: 8,
            color: PdfColors.grey700,
          ),
        ),
        build: (_) => [
          ArabicPdfText.text('التقرير التحليلي التجريبي الموحد', font, size: 19),
          pw.SizedBox(height: 8),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(9),
            decoration: pw.BoxDecoration(
              color: PdfColors.orange50,
              border: pw.Border.all(color: PdfColors.orange300),
            ),
            child: ArabicPdfText.text(
              'بيانات افتراضية — هذا التقرير للتعلم والعرض، ولا يمثل تقييمًا علميًا نهائيًا أو توصية آلية.',
              font,
              size: 10,
              color: PdfColors.deepOrange900,
            ),
          ),
          _heading('1. ملف المصارع', font),
          _line('الاسم', report['athlete_name'], font),
          _line('أسلوب المصارعة', report['wrestling_style'], font),
          _line('الخبرة التدريبية (سنوات)', report['experience_years'], font),
          _heading('2. الاختبارات والقياسات المسجلة', font),
          if (tests.isEmpty)
            ArabicPdfText.text('لا توجد نتائج اختبار رقمية متاحة.', font)
          else
            ArabicPdfText.table(
              ['الاختبار', 'النتيجة', 'الوحدة', 'التاريخ'],
              tests
                  .map((row) => [
                        _value(row['test_name']),
                        _value(row['result_value']),
                        _value(row['unit']),
                        _value(row['recorded_at']),
                      ])
                  .toList(),
              font,
              fontSize: 8,
            ),
          pw.SizedBox(height: 4),
          ArabicPdfText.text(
            'تعرض القيم كما سُجلت، دون تصنيف معياري أو استنتاج تشخيصي.',
            font,
            size: 8,
            color: PdfColors.grey700,
          ),
          _heading('3. أهداف التطوير المختارة', font),
          if (goals.isEmpty)
            ArabicPdfText.text('لم يتم اختيار أهداف.', font)
          else
            ...goals.map((goal) => ArabicPdfText.text('• $goal', font)),
          _heading('4. البرنامج التدريبي والتدريبات النموذجية', font),
          _line('النموذج التدريبي', report['training_model'], font),
          _line('الهدف العام', report['model_objective'], font),
          if (drills.isEmpty)
            ArabicPdfText.text('لا توجد تدريبات نموذجية مسجلة.', font)
          else
            ...drills.map((drill) => ArabicPdfText.text('• $drill', font)),
          ArabicPdfText.text(
            'الربط توضيحي من النموذج المختار، وليس توليدًا آليًا موثقًا أو اعتمادًا للجرعات.',
            font,
            size: 8,
            color: PdfColors.grey700,
          ),
          _heading('5. متابعة الحمل الحسابي', font),
          _line('RPE', '${_value(report['rpe'])} / 10', font),
          _line('المدة الفعلية (دقيقة)', report['actual_duration_minutes'], font),
          _line(
            'الحمل الوصفي (AU)',
            '${_value(report['session_load_au'])} = RPE × المدة',
            font,
          ),
          ArabicPdfText.text(
            'قيمة وصفية للمثال فقط؛ لا تمثل حدًا آمنًا أو قرارًا بزيادة/خفض الحمل.',
            font,
            size: 8,
            color: PdfColors.grey700,
          ),
          _heading('6. إعادة القياس والمقارنة', font),
          if (comparison == null)
            ArabicPdfText.text('لم تُدخل مقارنة لاحقة لهذا السيناريو.', font)
          else ...[
            _line('الاختبار', comparison['test_name'], font),
            _line('القياس السابق', comparison['baseline'], font),
            _line('القياس اللاحق', comparison['follow_up'], font),
            _line(
              'الفرق الرقمي',
              '${_value(comparison['difference'])} ${_value(comparison['unit'])}',
              font,
            ),
            _line(
              'التغير النسبي',
              comparison['percent_change'] == null
                  ? 'غير متاح عندما تكون القيمة الأساسية صفرًا'
                  : '${(comparison['percent_change'] as num).toStringAsFixed(2)}%',
              font,
            ),
            _line(
              'اتجاه القيمة',
              comparison['numeric_direction'] ?? comparison['direction'],
              font,
            ),
            _line('ملاحظة التفسير', comparison['interpretation'], font),
          ],
          _heading('7. منهج التحليل وحدوده', font),
          ArabicPdfText.text(_value(report['analysis_type']), font, size: 9),
          ...limitations.map(
            (item) => ArabicPdfText.text('• $item', font, size: 9),
          ),
          pw.SizedBox(height: 10),
          ArabicPdfText.text(
            'قرار تقنين الأحمال واعتماد البرنامج والتطبيق الفعلي مسؤولية المدرب، وفق بيانات اللاعب وسلامته والأدلة المتاحة.',
            font,
            size: 9,
            color: PdfColors.grey800,
          ),
        ],
      ),
    );
    return pdf.save();
  }
}
