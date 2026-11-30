import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../database/app_database.dart';
import '../models/athlete.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late Future<List<Athlete>> _athletesFuture;
  Athlete? _selected;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _athletesFuture = AppDatabase.instance.getAthletes();
  }

  String _date(String? value) {
    if (value == null || value.isEmpty) return 'غير مسجل';
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value;
    return '${parsed.day.toString().padLeft(2, '0')}/${parsed.month.toString().padLeft(2, '0')}/${parsed.year}';
  }

  Future<Uint8List> _buildPdf(Athlete athlete) async {
    final weights = await AppDatabase.instance.getWeights(athlete.id!);
    final tests = await AppDatabase.instance.getTests(athlete.id!);
    final physicalTests = <Map<String, Object?>>[];
    final skillAssessments = <Map<String, Object?>>[];
    for (final row in tests) {
      var isSkillAssessment = false;
      try {
        final decoded = jsonDecode(row['values_json'] as String);
        isSkillAssessment = decoded is Map &&
            decoded['record_type'] == 'skill_assessment';
      } catch (_) {}
      (isSkillAssessment ? skillAssessments : physicalTests).add(row);
    }
    final regular = await PdfGoogleFonts.cairoRegular();
    final bold = await PdfGoogleFonts.cairoBold();

    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: regular, bold: bold),
        textDirection: pw.TextDirection.rtl,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => pw.Container(
          alignment: pw.Alignment.center,
          padding: const pw.EdgeInsets.only(bottom: 12),
          child: pw.Text(
            'WRESTLING AI COACH',
            style: pw.TextStyle(font: bold, fontSize: 16, color: PdfColors.blue900),
          ),
        ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.center,
          margin: const pw.EdgeInsets.only(top: 12),
          child: pw.Text(
            'صفحة ${context.pageNumber} من ${context.pagesCount}',
            style: pw.TextStyle(font: regular, fontSize: 9, color: PdfColors.grey700),
          ),
        ),
        build: (context) => [
          pw.Text('تقرير ملف المصارع', style: pw.TextStyle(font: bold, fontSize: 20)),
          pw.SizedBox(height: 16),
          _sectionTitle('البيانات الأساسية', bold),
          _line('اسم المصارع', athlete.name, regular),
          _line('نوع المصارعة', athlete.wrestlingStyle, regular),
          _line('الفريق', athlete.teamName ?? 'بدون فريق', regular),
          _line('تاريخ الميلاد', _date(athlete.birthDate), regular),
          _line('الطول', athlete.heightCm == null ? 'غير مسجل' : '${athlete.heightCm} سم', regular),
          _line('النضج البيولوجي', athlete.biologicalMaturity ?? 'غير مسجل', regular),
          _line('ملاحظات', athlete.notes ?? 'لا توجد', regular),
          pw.SizedBox(height: 16),
          _sectionTitle('السجل التاريخي للوزن', bold),
          if (weights.isEmpty)
            pw.Text('لا توجد قياسات وزن مسجلة', style: pw.TextStyle(font: regular))
          else
            pw.TableHelper.fromTextArray(
              headers: ['التاريخ', 'الوزن (كجم)', 'ملاحظات'],
              data: weights.map((r) => [
                _date(r['measured_at'] as String?),
                (r['weight_kg'] as num).toString(),
                (r['notes'] as String?) ?? '-',
              ]).toList(),
              headerStyle: pw.TextStyle(font: bold, color: PdfColors.white, fontSize: 10),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blue900),
              cellStyle: pw.TextStyle(font: regular, fontSize: 9),
              cellAlignment: pw.Alignment.center,
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            ),
          pw.SizedBox(height: 16),
          _sectionTitle('سجل الاختبارات البدنية', bold),
          if (physicalTests.isEmpty)
            pw.Text('لا توجد اختبارات بدنية مسجلة', style: pw.TextStyle(font: regular))
          else
            pw.TableHelper.fromTextArray(
              headers: ['التاريخ', 'الاختبار', 'النتيجة', 'المحاولات'],
              data: physicalTests.map((r) {
                var attempts = '-';
                try {
                  final decoded = jsonDecode(r['values_json'] as String) as Map<String, dynamic>;
                  final values = decoded['attempts'] as List?;
                  if (values != null) attempts = values.join('، ');
                } catch (_) {}
                final result = r['result_value'] == null
                    ? '-'
                    : '${r['result_value']} ${(r['unit'] as String?) ?? ''}';
                return [
                  _date(r['recorded_at'] as String?),
                  r['test_name'] as String,
                  result,
                  attempts,
                ];
              }).toList(),
              headerStyle: pw.TextStyle(font: bold, color: PdfColors.white, fontSize: 9),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blue900),
              cellStyle: pw.TextStyle(font: regular, fontSize: 8),
              cellAlignment: pw.Alignment.center,
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            ),
          pw.SizedBox(height: 16),
          _sectionTitle('سجل تقييم المهارات الفنية', bold),
          if (skillAssessments.isEmpty)
            pw.Text('لا توجد تقييمات مهارية مسجلة', style: pw.TextStyle(font: regular))
          else
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Text(
                  'الدرجات من 1 إلى 5 هي تقديرات وصفية للمدرب وليست مستويات معيارية مقننة.',
                  style: pw.TextStyle(font: regular, fontSize: 8, color: PdfColors.grey700),
                ),
                pw.SizedBox(height: 6),
                pw.TableHelper.fromTextArray(
                  headers: ['التاريخ', 'المجال', 'المهارة', 'الصحة الفنية', 'السرعة', 'الفاعلية', 'الثبات', 'المتوسط'],
                  data: skillAssessments.map((r) {
                    Map<String, dynamic> details = <String, dynamic>{};
                    try {
                      final decoded = jsonDecode(r['values_json'] as String);
                      if (decoded is Map) {
                        details = Map<String, dynamic>.from(decoded);
                      }
                    } catch (_) {}
                    final rawRatings = details['ratings'];
                    final ratings = rawRatings is Map
                        ? Map<String, dynamic>.from(rawRatings)
                        : <String, dynamic>{};
                    return [
                      _date(r['recorded_at'] as String?),
                      details['category']?.toString() ?? '-',
                      details['skill']?.toString() ?? (r['test_name']?.toString() ?? '-'),
                      ratings['الصحة الفنية']?.toString() ?? '-',
                      ratings['سرعة التنفيذ']?.toString() ?? '-',
                      ratings['الفاعلية']?.toString() ?? '-',
                      ratings['الثبات والتكرارية']?.toString() ?? '-',
                      r['result_value'] == null ? '-' : '\${r['result_value']} / 5',
                    ];
                  }).toList(),
                  headerStyle: pw.TextStyle(font: bold, color: PdfColors.white, fontSize: 7),
                  headerDecoration: const pw.BoxDecoration(color: PdfColors.blue900),
                  cellStyle: pw.TextStyle(font: regular, fontSize: 7),
                  cellAlignment: pw.Alignment.center,
                  border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                ),
              ],
            ),
          pw.SizedBox(height: 18),
          pw.Text('تاريخ إنشاء التقرير: ${_date(DateTime.now().toIso8601String())}',
              style: pw.TextStyle(font: regular, fontSize: 9, color: PdfColors.grey700)),
        ],
      ),
    );
    return pdf.save();
  }

  pw.Widget _sectionTitle(String title, pw.Font font) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 9),
        margin: const pw.EdgeInsets.only(bottom: 8),
        color: PdfColors.blue100,
        child: pw.Text(title, style: pw.TextStyle(font: font, fontSize: 13, color: PdfColors.blue900)),
      );

  pw.Widget _line(String label, String value, pw.Font font) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Row(
          children: [
            pw.Expanded(child: pw.Text(value, style: pw.TextStyle(font: font, fontSize: 11))),
            pw.SizedBox(width: 10),
            pw.Text('$label:', style: pw.TextStyle(font: font, fontSize: 11)),
          ],
        ),
      );

  Future<void> _shareReport() async {
    final athlete = _selected;
    if (athlete == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await _buildPdf(athlete);
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'athlete_report_${athlete.id}.pdf',
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر إنشاء التقرير: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تقارير PDF')),
      body: FutureBuilder<List<Athlete>>(
        future: _athletesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) return Center(child: Text('تعذر تحميل المصارعين: ${snapshot.error}'));
          final athletes = snapshot.data ?? [];
          if (athletes.isEmpty) {
            return const Center(child: Text('أضف مصارعاً أولاً لإنشاء تقريره'));
          }
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Icon(Icons.picture_as_pdf, size: 56, color: Color(0xFF123B5D)),
              const SizedBox(height: 12),
              const Text('إنشاء تقرير شامل للمصارع',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text(
                'يتضمن البيانات الأساسية، سجل الوزن، الاختبارات البدنية، وتقييمات المهارات الفنية.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 22),
              DropdownButtonFormField<Athlete>(
                value: _selected,
                decoration: const InputDecoration(labelText: 'اختر المصارع'),
                items: athletes.map((a) => DropdownMenuItem(
                  value: a,
                  child: Text(a.name),
                )).toList(),
                onChanged: _busy ? null : (value) => setState(() => _selected = value),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _selected == null || _busy ? null : _shareReport,
                icon: _busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.ios_share),
                label: Text(_busy ? 'جارٍ إعداد التقرير...' : 'إنشاء ومشاركة تقرير PDF'),
              ),
            ],
          );
        },
      ),
    );
  }
}
