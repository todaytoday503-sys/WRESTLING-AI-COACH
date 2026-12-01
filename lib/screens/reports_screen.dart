import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:pdf_text_shaper/pdf_text_shaper.dart';

import '../database/app_database.dart';
import '../models/athlete.dart';
import '../utils/arabic_pdf_text.dart';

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

  Map<String, double> _latestSkillCriterionProfile(
    Iterable<Map<String, Object?>> skillRows,
  ) {
    final latestBySkill = <String, Map<String, Object?>>{};
    for (final row in skillRows) {
      Map<String, dynamic> metadata = <String, dynamic>{};
      try {
        final decoded = jsonDecode(row['values_json']?.toString() ?? '');
        if (decoded is Map) metadata = Map<String, dynamic>.from(decoded);
      } catch (_) {}
      final skill = metadata['skill']?.toString().trim() ?? '';
      if (skill.isEmpty) continue;
      final previous = latestBySkill[skill];
      if (previous == null ||
          (row['recorded_at']?.toString() ?? '')
                  .compareTo(previous['recorded_at']?.toString() ?? '') >
              0) {
        latestBySkill[skill] = row;
      }
    }
    final totals = <String, double>{};
    final counts = <String, int>{};
    for (final row in latestBySkill.values) {
      Map<String, dynamic> metadata = <String, dynamic>{};
      try {
        final decoded = jsonDecode(row['values_json']?.toString() ?? '');
        if (decoded is Map) metadata = Map<String, dynamic>.from(decoded);
      } catch (_) {}
      final ratings = metadata['ratings'];
      if (ratings is! Map) continue;
      for (final entry in ratings.entries) {
        if (entry.value is! num) continue;
        final key = entry.key.toString();
        totals[key] = (totals[key] ?? 0) + (entry.value as num).toDouble();
        counts[key] = (counts[key] ?? 0) + 1;
      }
    }
    return {
      for (final entry in totals.entries)
        entry.key: entry.value / counts[entry.key]!,
    };
  }

  String _number(num? value) =>
      value == null ? '-' : value.toStringAsFixed(value == value.roundToDouble() ? 0 : 2);

  Future<bool> _isDemoAthlete(int athleteId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'demo_seed_registry',
      columns: ['entity_id'],
      where: 'seed_key = ? AND entity_type = ? AND entity_id = ?',
      whereArgs: ['wac_demo_roster_v1', 'athlete', athleteId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  String _trendSvg(List<double> values) {
    const width = 640.0, height = 180.0, left = 18.0, right = 18.0, top = 14.0, bottom = 14.0;
    if (values.length < 2) return '';
    final minValue = values.reduce((a, b) => a < b ? a : b);
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    final range = maxValue - minValue;
    final effectiveRange = range == 0 ? 1.0 : range;
    final points = <String>[];
    for (var i = 0; i < values.length; i++) {
      final x = left + (width - left - right) * i / (values.length - 1);
      final normalized = (values[i] - minValue) / effectiveRange;
      final y = top + (height - top - bottom) * (1 - normalized);
      points.add('${x.toStringAsFixed(1)},${y.toStringAsFixed(1)}');
    }
    return '<svg xmlns="http://www.w3.org/2000/svg" width="640" height="180" viewBox="0 0 640 180">'
        '<path d="M 18 14 H 622 M 18 90 H 622 M 18 166 H 622" fill="none" stroke="#cbd5e1" stroke-width="1"/>'
        '<polyline points="${points.join(' ')}" fill="none" stroke="#1565c0" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>'
        '${points.map((point) { final p = point.split(','); return '<circle cx="${p[0]}" cy="${p[1]}" r="5" fill="#1565c0"/>'; }).join()}'
        '</svg>';
  }

  Future<Uint8List> _buildPdf(Athlete athlete) async {
    final font = await ArabicPdfText.loadFont();
    try {
      final weights = await AppDatabase.instance.getWeights(athlete.id!);
      final tests = await AppDatabase.instance.getTests(athlete.id!);
      final physicalTests = <Map<String, Object?>>[];
      final skillAssessments = <Map<String, Object?>>[];
      for (final row in tests) {
        var isSkillAssessment = false;
        try {
          final decoded = jsonDecode(row['values_json'] as String);
          isSkillAssessment = decoded is Map && decoded['record_type'] == 'skill_assessment';
        } catch (_) {}
        (isSkillAssessment ? skillAssessments : physicalTests).add(row);
      }

      final trendGroups = <String, List<Map<String, Object?>>>{};
      for (final row in tests) {
        final name = row['test_name']?.toString() ?? 'اختبار غير معروف';
        trendGroups.putIfAbsent(name, () => []).add(row);
      }
      final trendEntries = trendGroups.entries.where((entry) => entry.value.length >= 2).toList()
        ..sort((a, b) => a.key.compareTo(b.key));
      final isDemo = await _isDemoAthlete(athlete.id!);
      final skillProfile = _latestSkillCriterionProfile(skillAssessments);
      final trendSummaryRows = <List<String>>[];
      for (final entry in trendEntries) {
        final ordered = [...entry.value]
          ..sort((a, b) => (a['recorded_at']?.toString() ?? '')
              .compareTo(b['recorded_at']?.toString() ?? ''));
        final latest = ordered.last;
        final previous = ordered[ordered.length - 2];
        final currentValue = latest['result_value'] as num?;
        final previousValue = previous['result_value'] as num?;
        if (currentValue == null || previousValue == null) continue;
        Map<String, dynamic> metadata = <String, dynamic>{};
        try {
          final decoded = jsonDecode(latest['values_json']?.toString() ?? '');
          if (decoded is Map) metadata = Map<String, dynamic>.from(decoded);
        } catch (_) {}
        final isSkill = metadata['record_type'] == 'skill_assessment';
        final delta = currentValue - previousValue;
        final lowerIsBetter = metadata['lower_is_better'];
        final status = delta == 0
            ? 'ثبات'
            : isSkill
                ? (delta > 0 ? 'ارتفاع في التقييم الوصفي' : 'انخفاض في التقييم الوصفي')
                : lowerIsBetter is bool
                    ? ((lowerIsBetter ? delta < 0 : delta > 0)
                        ? 'تحسن وفق اتجاه الاختبار'
                        : 'انخفاض وفق اتجاه الاختبار')
                    : 'تغير مسجل؛ اتجاه الأفضلية غير محدد';
        trendSummaryRows.add([
          entry.key,
          _number(previousValue),
          _number(currentValue),
          '${delta > 0 ? '+' : ''}${_number(delta)}',
          status,
        ]);
      }

      final pdf = pw.Document();
      pdf.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: const pw.EdgeInsets.all(32),
        header: (_) => pw.Center(
          child: pw.Text('WRESTLING AI COACH',
              style: pw.TextStyle(fontSize: 16, color: PdfColors.blue900)),
        ),
        footer: (context) => pw.Center(
          child: ArabicPdfText.text(
            'صفحة ${context.pageNumber} من ${context.pagesCount}', font,
            size: 9, color: PdfColors.grey700, align: ShapedTextAlign.center,
          ),
        ),
        build: (_) => [
          ArabicPdfText.text('تقرير ملف المصارع', font, size: 20),
          if (isDemo) ...[
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: PdfColors.orange50,
                border: pw.Border.all(color: PdfColors.orange300),
              ),
              child: ArabicPdfText.text(
                'تنبيه: هذا المصارع ضمن النموذج التجريبي؛ جميع بياناته ونتائجه افتراضية وليست بيانات رياضي حقيقي أو معايير علمية.',
                font, size: 9, color: PdfColors.deepOrange900,
              ),
            ),
            pw.SizedBox(height: 10),
          ],
          pw.SizedBox(height: 16),
          _sectionTitle('البيانات الأساسية', font),
          _line('اسم المصارع', athlete.name, font),
          _line('نوع المصارعة', athlete.wrestlingStyle, font),
          _line('الفريق', athlete.teamName ?? 'بدون فريق', font),
          _line('تاريخ الميلاد', _date(athlete.birthDate), font),
          _line('الطول', athlete.heightCm == null ? 'غير مسجل' : '${athlete.heightCm} سم', font),
          _line('العمر التدريبي', athlete.trainingExperienceYears == null ? 'غير مسجل' : '${athlete.trainingExperienceYears} سنة', font),
          _line('النضج البيولوجي', athlete.biologicalMaturity ?? 'غير مسجل', font),
          _line('ملاحظات', athlete.notes ?? 'لا توجد', font),
          pw.SizedBox(height: 16),
          _sectionTitle('السجل التاريخي للوزن', font),
          if (weights.isEmpty)
            ArabicPdfText.text('لا توجد قياسات وزن مسجلة', font)
          else
            ArabicPdfText.table(
              ['التاريخ', 'الوزن (كجم)', 'ملاحظات'],
              weights.map((r) => [
                _date(r['measured_at'] as String?),
                (r['weight_kg'] as num).toString(),
                (r['notes'] as String?) ?? '-',
              ]).toList(),
              font,
              fontSize: 9,
            ),
          pw.SizedBox(height: 16),
          _sectionTitle('سجل الاختبارات البدنية', font),
          if (physicalTests.isEmpty)
            ArabicPdfText.text('لا توجد اختبارات بدنية مسجلة', font)
          else
            ArabicPdfText.table(
              ['التاريخ', 'الاختبار', 'النتيجة', 'المحاولات'],
              physicalTests.map((r) {
                var attempts = '-';
                try {
                  final decoded = jsonDecode(r['values_json'] as String) as Map<String, dynamic>;
                  final values = decoded['attempts'] as List?;
                  if (values != null) attempts = values.join('، ');
                } catch (_) {}
                final result = r['result_value'] == null ? '-' : '${r['result_value']} ${(r['unit'] as String?) ?? ''}';
                return [
                  _date(r['recorded_at'] as String?),
                  r['test_name'] as String,
                  result,
                  attempts,
                ];
              }).toList(),
              font,
              fontSize: 8,
            ),
          pw.SizedBox(height: 16),
          _sectionTitle('سجل تقييم المهارات الفنية', font),
          if (skillAssessments.isEmpty)
            ArabicPdfText.text('لا توجد تقييمات مهارية مسجلة', font)
          else ...[
            ArabicPdfText.text(
              'الدرجات من 1 إلى 5 هي تقديرات وصفية للمدرب وليست مستويات معيارية مقننة.',
              font, size: 8, color: PdfColors.grey700,
            ),
            pw.SizedBox(height: 6),
            ArabicPdfText.table(
              ['التاريخ', 'المجال', 'المهارة', 'الصحة الفنية', 'السرعة', 'الفاعلية', 'الثبات', 'المتوسط'],
              skillAssessments.map((r) {
                Map<String, dynamic> details = <String, dynamic>{};
                try {
                  final decoded = jsonDecode(r['values_json'] as String);
                  if (decoded is Map) details = Map<String, dynamic>.from(decoded);
                } catch (_) {}
                final rawRatings = details['ratings'];
                final ratings = rawRatings is Map ? Map<String, dynamic>.from(rawRatings) : <String, dynamic>{};
                return [
                  _date(r['recorded_at'] as String?),
                  details['category']?.toString() ?? '-',
                  details['skill']?.toString() ?? (r['test_name']?.toString() ?? '-'),
                  ratings['الصحة الفنية']?.toString() ?? '-',
                  ratings['سرعة التنفيذ']?.toString() ?? '-',
                  ratings['الفاعلية']?.toString() ?? '-',
                  ratings['الثبات والتكرارية']?.toString() ?? '-',
                  r['result_value'] == null ? '-' : '${r['result_value']} / 5',
                ];
              }).toList(),
              font,
              fontSize: 6.5,
            ),
          ],
          pw.SizedBox(height: 16),
          _sectionTitle('ملخص المؤشرات والمتابعة', font),
          ArabicPdfText.text(
            'المؤشرات التالية وصفية ومبنية على السجلات المتاحة للمصارع. لا تمثل تصنيفاً معيارياً ولا تثبت سبباً أو علاقة إحصائية.',
            font, size: 8, color: PdfColors.grey700,
          ),
          if (skillProfile.isNotEmpty) ...[
            pw.SizedBox(height: 7),
            ArabicPdfText.text('متوسط محكات التقييم المهاري الأحدث لكل مهارة (من 5):', font, size: 9),
            ArabicPdfText.table(
              ['محك التقييم', 'المتوسط الوصفي'],
              skillProfile.entries.map((e) => [e.key, _number(e.value)]).toList(),
              font, fontSize: 8,
            ),
            pw.SizedBox(height: 6),
            ArabicPdfText.text(
              'يمكن اعتبار الدرجات 4–5/5 جوانب مرتفعة نسبياً، و1–2/5 جوانب تستحق المتابعة داخل مقياس المدرب فقط؛ وليست حدوداً معيارية مقننة.',
              font, size: 8, color: PdfColors.grey700,
            ),
          ] else
            ArabicPdfText.text('لا تتوافر تقييمات مهارية كافية لاستخراج ملخص المحكات.', font, size: 8),
          if (trendSummaryRows.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            ArabicPdfText.text('مقارنة آخر قياسين لكل اختبار أو مهارة:', font, size: 9),
            ArabicPdfText.table(
              ['المؤشر', 'السابق', 'الأحدث', 'التغير', 'الوصف'],
              trendSummaryRows,
              font, fontSize: 7,
            ),
          ] else
            ArabicPdfText.text('لا تتوافر قياسات متكررة كافية للمقارنة الزمنية.', font, size: 8),
          if (weights.length >= 2 || trendEntries.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            _sectionTitle('منحنيات التطور التاريخي', font),
            ArabicPdfText.text(
              'تعرض الرسوم القيم المسجلة بترتيب زمني، وهي للمقارنة داخل سجل المصارع نفسه وليست مستويات معيارية.',
              font, size: 8, color: PdfColors.grey700,
            ),
            if (weights.length >= 2) ...[
              pw.SizedBox(height: 8),
              ArabicPdfText.text('تغير الوزن (كجم)', font, size: 10),
              pw.SvgImage(
                svg: _trendSvg(weights.reversed.map((row) => (row['weight_kg'] as num).toDouble()).toList()),
                width: 500, height: 110,
              ),
            ],
            ...trendEntries.take(10).map((entry) {
              final ordered = [...entry.value]
                ..sort((a, b) => (a['recorded_at']?.toString() ?? '').compareTo(b['recorded_at']?.toString() ?? ''));
              final values = ordered.map((row) => (row['result_value'] as num?)?.toDouble()).whereType<double>().toList();
              if (values.length < 2) return pw.SizedBox();
              final isSkill = (() {
                try {
                  final decoded = jsonDecode(ordered.last['values_json'] as String);
                  return decoded is Map && decoded['record_type'] == 'skill_assessment';
                } catch (_) { return false; }
              })();
              return pw.Padding(
                padding: const pw.EdgeInsets.only(top: 8),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    ArabicPdfText.text('${isSkill ? 'مهارة' : 'اختبار'}: ${entry.key}', font, size: 9),
                    pw.SvgImage(svg: _trendSvg(values), width: 500, height: 90),
                  ],
                ),
              );
            }),
            if (trendEntries.length > 10)
              ArabicPdfText.text('تم عرض أول 10 منحنيات فقط لتسهيل قراءة التقرير.', font, size: 8, color: PdfColors.grey700),
          ],
          ArabicPdfText.text('تاريخ إنشاء التقرير: ${_date(DateTime.now().toIso8601String())}', font, size: 9, color: PdfColors.grey700),
        ],
      ));
      return await pdf.save();
    } finally {
      font.dispose();
    }
  }

  pw.Widget _sectionTitle(String title, ShapedFont font) => pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 9),
    margin: const pw.EdgeInsets.only(bottom: 8),
    color: PdfColors.blue100,
    child: ArabicPdfText.text(title, font, size: 13, color: PdfColors.blue900),
  );

  pw.Widget _line(String label, String value, ShapedFont font) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      children: [
        pw.Expanded(child: ArabicPdfText.text(value, font, size: 11)),
        pw.SizedBox(width: 10),
        ArabicPdfText.text('$label:', font, size: 11),
      ],
    ),
  );

  Future<void> _shareReport() async {
    final athlete = _selected;
    if (athlete == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await _buildPdf(athlete);
      await Printing.sharePdf(bytes: bytes, filename: 'athlete_report_${athlete.id}.pdf');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إنشاء التقرير: $error')));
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
          if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text('تعذر تحميل المصارعين: ${snapshot.error}'));
          final athletes = snapshot.data ?? [];
          if (athletes.isEmpty) return const Center(child: Text('أضف مصارعاً أولاً لإنشاء تقريره'));
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Icon(Icons.picture_as_pdf, size: 56, color: Color(0xFF123B5D)),
              const SizedBox(height: 12),
              const Text('إنشاء تقرير شامل للمصارع', textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('يتضمن البيانات الأساسية، سجل الوزن، الاختبارات البدنية، وتقييمات المهارات الفنية.',
                  textAlign: TextAlign.center),
              const SizedBox(height: 22),
              DropdownButtonFormField<Athlete>(
                value: _selected,
                decoration: const InputDecoration(labelText: 'اختر المصارع'),
                items: athletes.map((a) => DropdownMenuItem(value: a, child: Text(a.name))).toList(),
                onChanged: _busy ? null : (value) => setState(() => _selected = value),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _selected == null || _busy ? null : _shareReport,
                icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.ios_share),
                label: Text(_busy ? 'جارٍ إعداد التقرير...' : 'إنشاء ومشاركة تقرير PDF'),
              ),
            ],
          );
        },
      ),
    );
  }
}
