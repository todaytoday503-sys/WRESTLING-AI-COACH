import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../database/app_database.dart';
import '../models/athlete.dart';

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
    final allAthletes = await AppDatabase.instance.getAthletes();
    final athletes = allAthletes.where((a) => a.teamId == team['id']).toList();
    final regular = await PdfGoogleFonts.cairoRegular();
    final bold = await PdfGoogleFonts.cairoBold();
    final rows = <List<String>>[];
    var totalTests = 0;
    var totalSkills = 0;
    for (final athlete in athletes) {
      final tests = await AppDatabase.instance.getTests(athlete.id!);
      final weights = await AppDatabase.instance.getWeights(athlete.id!);
      var skills = 0;
      for (final test in tests) {
        try {
          final raw = test['values_json']?.toString() ?? '';
          if (raw.contains('"record_type":"skill_assessment"') ||
              raw.contains('"record_type": "skill_assessment"')) {
            skills++;
          }
        } catch (_) {}
      }
      totalTests += tests.length - skills;
      totalSkills += skills;
      final latestWeight = weights.isEmpty ? '-' : '${weights.first['weight_kg']}';
      final latestDate = weights.isEmpty ? '-' : (weights.first['measured_at']?.toString().split('T').first ?? '-');
      rows.add([
        athlete.name,
        athlete.wrestlingStyle,
        tests.length.toString(),
        skills.toString(),
        latestWeight,
        latestDate,
      ]);
    }

    final pdf = pw.Document();
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: pw.TextDirection.rtl,
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      margin: const pw.EdgeInsets.all(28),
      header: (_) => pw.Center(child: pw.Text('WRESTLING AI COACH', style: pw.TextStyle(font: bold, fontSize: 15, color: PdfColors.blue900))),
      footer: (ctx) => pw.Center(child: pw.Text('صفحة ${ctx.pageNumber} من ${ctx.pagesCount}', style: pw.TextStyle(font: regular, fontSize: 8))),
      build: (_) => [
        pw.SizedBox(height: 14),
        pw.Text('تقرير الفريق', style: pw.TextStyle(font: bold, fontSize: 21)),
        pw.SizedBox(height: 8),
        pw.Text('الفريق: ${team['name']}', style: pw.TextStyle(font: bold, fontSize: 14)),
        pw.Text('الموسم: ${team['season'] ?? 'غير محدد'}', style: pw.TextStyle(font: regular, fontSize: 10)),
        pw.Text('تاريخ التقرير: ${DateTime.now().toIso8601String().split('T').first}', style: pw.TextStyle(font: regular, fontSize: 9)),
        pw.SizedBox(height: 14),
        pw.Wrap(spacing: 8, runSpacing: 8, children: [
          _metric('عدد المصارعين', athletes.length.toString(), bold),
          _metric('الاختبارات البدنية المسجلة', totalTests.toString(), bold),
          _metric('تقييمات المهارات', totalSkills.toString(), bold),
        ]),
        pw.SizedBox(height: 16),
        pw.Text('ملخص المصارعين', style: pw.TextStyle(font: bold, fontSize: 14)),
        pw.SizedBox(height: 8),
        if (athletes.isEmpty)
          pw.Text('لا يوجد مصارع مرتبط بهذا الفريق.', style: pw.TextStyle(font: regular))
        else
          pw.TableHelper.fromTextArray(
            headers: ['المصارع', 'الأسلوب', 'إجمالي السجلات', 'المهارات', 'آخر وزن (كجم)', 'تاريخ القياس'],
            data: rows,
            headerStyle: pw.TextStyle(font: bold, fontSize: 8, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue900),
            cellStyle: pw.TextStyle(font: regular, fontSize: 8),
            cellAlignment: pw.Alignment.center,
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          ),
        pw.SizedBox(height: 12),
        pw.Text('ملاحظة: يعرض التقرير السجلات المدخلة في التطبيق فقط، ولا يصدر أحكاماً معيارية على مستوى الفريق أو المصارعين.', style: pw.TextStyle(font: regular, fontSize: 8, color: PdfColors.grey700)),
      ],
    ));
    return pdf.save();
  }

  pw.Widget _metric(String label, String value, pw.Font font) => pw.Container(
    width: 155,
    padding: const pw.EdgeInsets.all(10),
    decoration: pw.BoxDecoration(color: PdfColors.blue50, border: pw.Border.all(color: PdfColors.blue100)),
    child: pw.Column(children: [
      pw.Text(value, style: pw.TextStyle(font: font, fontSize: 18, color: PdfColors.blue900)),
      pw.SizedBox(height: 4),
      pw.Text(label, textAlign: pw.TextAlign.center, style: pw.TextStyle(font: font, fontSize: 8)),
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
