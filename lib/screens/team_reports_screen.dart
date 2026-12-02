import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf_text_shaper/pdf_text_shaper.dart';
import 'package:printing/printing.dart';

import '../database/app_database.dart';
import '../utils/arabic_pdf_text.dart';

class TeamReportsScreen extends StatefulWidget {
  const TeamReportsScreen({super.key});
  @override
  State<TeamReportsScreen> createState() => _TeamReportsScreenState();
}

class _TeamReportsScreenState extends State<TeamReportsScreen> {
  late Future<List<Map<String, Object?>>> _teams;
  int? _teamId;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _teams = AppDatabase.instance.getTeams();
  }

  Future<Uint8List> _buildReport(Map<String, Object?> team) async {
    final font = await ArabicPdfText.loadFont();
    try {
      final allAthletes = await AppDatabase.instance.getAthletes();
      final athletes = allAthletes.where((a) => a.teamId == team['id']).toList();
      final rows = <List<String>>[];
      var totalTests = 0;
      var totalSkills = 0;
      var athletesWithTests = 0;
      var athletesWithoutTests = 0;
      for (final athlete in athletes) {
        final tests = await AppDatabase.instance.getTests(athlete.id!);
        final weights = await AppDatabase.instance.getWeights(athlete.id!);
        var skills = 0;
        for (final test in tests) {
          try {
            final decoded = jsonDecode(test['values_json']?.toString() ?? '');
            if (decoded is Map && decoded['record_type'] == 'skill_assessment') skills++;
          } catch (_) {}
        }
        final physicalCount = tests.length - skills;
        totalTests += physicalCount;
        totalSkills += skills;
        if (physicalCount > 0) { athletesWithTests++; } else { athletesWithoutTests++; }
        final latestWeight = weights.isEmpty ? '-' : '${weights.first['weight_kg']}';
        final latestDate = weights.isEmpty ? '-' : (weights.first['measured_at']?.toString().split('T').first ?? '-');
        rows.add([
          athlete.name,
          athlete.wrestlingStyle,
          physicalCount.toString(),
          skills.toString(),
          latestWeight,
          latestDate,
        ]);
      }

      final pdf = pw.Document();
      pdf.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: const pw.EdgeInsets.all(28),
        header: (_) => pw.Center(
          child: pw.Text('WRESTLING AI COACH', style: pw.TextStyle(fontSize: 15, color: PdfColors.blue900)),
        ),
        footer: (ctx) => pw.Center(
          child: ArabicPdfText.text('صفحة ${ctx.pageNumber} من ${ctx.pagesCount}', font,
              size: 8, align: ShapedTextAlign.center),
        ),
        build: (_) => [
          pw.SizedBox(height: 14),
          ArabicPdfText.text('تقرير الفريق', font, size: 21),
          pw.SizedBox(height: 8),
          ArabicPdfText.text('الفريق: ${team['name']}', font, size: 14),
          ArabicPdfText.text('الموسم: ${team['season'] ?? 'غير محدد'}', font, size: 10),
          ArabicPdfText.text('تاريخ التقرير: ${DateTime.now().toIso8601String().split('T').first}', font, size: 9),
          pw.SizedBox(height: 14),
          pw.Wrap(spacing: 8, runSpacing: 8, children: [
            _metric('عدد المصارعين', athletes.length.toString(), font),
            _metric('الاختبارات البدنية المسجلة', totalTests.toString(), font),
            _metric('تقييمات المهارات', totalSkills.toString(), font),
            _metric('مصارعون لديهم اختبارات مسجلة', athletesWithTests.toString(), font),
            _metric('مصارعون دون اختبارات مسجلة', athletesWithoutTests.toString(), font),
          ]),
          pw.SizedBox(height: 16),
          ArabicPdfText.text('ملخص المصارعين', font, size: 14),
          pw.SizedBox(height: 8),
          if (athletes.isEmpty)
            ArabicPdfText.text('لا يوجد مصارع مرتبط بهذا الفريق.', font)
          else
            ArabicPdfText.table(
              ['المصارع', 'الأسلوب', 'الاختبارات البدنية', 'تقييمات المهارات', 'آخر وزن (كجم)', 'تاريخ القياس'],
              rows,
              font,
              fontSize: 7,
            ),
          pw.SizedBox(height: 12),
          ArabicPdfText.text(
            'ملاحظة: يعرض التقرير أعداد السجلات وتغطيتها فقط. لا تمثل كثرة الاختبارات أو التقييمات تحسنًا في الأداء، ولا يصدر التقرير أحكامًا معيارية أو مقارنات تطورية جماعية.',
            font, size: 8, color: PdfColors.grey700,
          ),
        ],
      ));
      return await pdf.save();
    } finally {
      font.dispose();
    }
  }

  pw.Widget _metric(String label, String value, ShapedFont font) => pw.Container(
    width: 155,
    padding: const pw.EdgeInsets.all(10),
    decoration: pw.BoxDecoration(color: PdfColors.blue50, border: pw.Border.all(color: PdfColors.blue100)),
    child: pw.Column(children: [
      ArabicPdfText.text(value, font, size: 18, color: PdfColors.blue900, align: ShapedTextAlign.center),
      pw.SizedBox(height: 4),
      ArabicPdfText.text(label, font, size: 8, align: ShapedTextAlign.center),
    ]),
  );

  Future<void> _share() async {
    final id = _teamId;
    if (id == null) return;
    setState(() => _busy = true);
    try {
      final teams = await _teams;
      final team = teams.firstWhere((t) => t['id'] == id);
      final bytes = await _buildReport(team);
      await Printing.sharePdf(bytes: bytes, filename: 'team_report_$id.pdf');
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إنشاء تقرير الفريق: $error')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('تقارير الفرق PDF')),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: _teams,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('تعذر تحميل الفرق: ${snapshot.error}'));
        final teams = snapshot.data ?? [];
        if (teams.isEmpty) return const Center(child: Text('أضف فريقاً أولاً لإنشاء تقريره'));
        return ListView(padding: const EdgeInsets.all(18), children: [
          const Icon(Icons.groups, size: 56, color: Color(0xFF123B5D)),
          const SizedBox(height: 12),
          const Text('إنشاء تقرير إجمالي للفريق', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('يتضمن عدد المصارعين، سجلات الاختبارات والمهارات، وآخر قياس وزن لكل مصارع.', textAlign: TextAlign.center),
          const SizedBox(height: 22),
          DropdownButtonFormField<int>(
            value: _teamId,
            decoration: const InputDecoration(labelText: 'اختر الفريق'),
            items: teams.map((t) => DropdownMenuItem<int>(value: t['id'] as int, child: Text(t['name'] as String))).toList(),
            onChanged: _busy ? null : (v) => setState(() => _teamId = v),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _teamId == null || _busy ? null : _share,
            icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.picture_as_pdf),
            label: Text(_busy ? 'جارٍ إعداد التقرير...' : 'إنشاء ومشاركة تقرير الفريق'),
          ),
        ]);
      },
    ),
  );
}
