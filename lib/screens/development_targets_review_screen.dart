import 'dart:convert';
import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../models/athlete.dart';
import '../services/skill_assessment_analysis.dart';

class DevelopmentTargetsReviewScreen extends StatefulWidget {
  const DevelopmentTargetsReviewScreen({super.key});
  @override
  State<DevelopmentTargetsReviewScreen> createState() => _DevelopmentTargetsReviewScreenState();
}

class _DevelopmentTargetsReviewScreenState extends State<DevelopmentTargetsReviewScreen> {
  List<Athlete> athletes = [];
  Athlete? selected;
  List<Map<String, Object?>> records = [];
  List<Map<String, Object?>> reviews = [];
  bool loading = true;

  @override
  void initState() { super.initState(); _loadAthletes(); }

  Future<void> _loadAthletes() async {
    try {
      final values = await AppDatabase.instance.getAthletes();
      if (!mounted) return;
      setState(() { athletes = values; selected = values.isEmpty ? null : values.first; loading = false; });
      if (selected != null) await _loadSelected();
    } catch (_) { if (mounted) setState(() => loading = false); }
  }

  Future<void> _loadSelected() async {
    final id = selected?.id;
    if (id == null) return;
    setState(() => loading = true);
    try {
      final values = await Future.wait([
        AppDatabase.instance.getTests(id),
        AppDatabase.instance.getDevelopmentTargetReviews(id),
      ]);
      if (!mounted) return;
      setState(() { records = values[0]; reviews = values[1]; loading = false; });
    } catch (_) { if (mounted) setState(() => loading = false); }
  }

  Map<String, dynamic> _meta(Map<String, Object?> row) {
    try {
      final value = jsonDecode(row['values_json']?.toString() ?? '');
      if (value is Map<String, dynamic>) return value;
    } catch (_) {}
    return <String, dynamic>{};
  }

  List<_Suggestion> _suggestions() {
    final known = reviews.map((r) => r['target_name'].toString().toLowerCase()).toSet();
    final result = <String, _Suggestion>{};
    final skills = records.where((r) => _meta(r)['record_type'] == 'skill_assessment').toList();
    final skillScores = SkillAssessmentAnalysis.latestSkillScores(skills);
    if (skillScores.length > 1) {
      final mean = skillScores.values.reduce((a, b) => a + b) / skillScores.length;
      for (final item in skillScores.entries) {
        final name = item.key.trim();
        if (item.value < mean && !known.contains(name.toLowerCase())) {
          result[name] = _Suggestion(name,
            'متوسط تقييم هذه المهارة أقل من متوسط المهارات المسجلة للمصارع نفسه في أحدث التقييمات. هذه مقارنة وصفية داخلية وليست معياراً خارجياً أو حكماً بوجود ضعف؛ راجع سياق التقييم قبل اعتماد الهدف.');
        }
      }
    }

    final grouped = <String, List<Map<String, Object?>>>{};
    for (final row in records) {
      if (_meta(row)['record_type'] == 'skill_assessment' || row['result_value'] is! num) continue;
      final name = row['test_name']?.toString().trim() ?? '';
      if (name.isNotEmpty) grouped.putIfAbsent(name, () => []).add(row);
    }
    for (final item in grouped.entries) {
      final history = item.value..sort((a,b) => (a['recorded_at']?.toString() ?? '').compareTo(b['recorded_at']?.toString() ?? ''));
      if (history.length < 2 || known.contains(item.key.toLowerCase())) continue;
      final oldValue = (history[history.length - 2]['result_value'] as num).toDouble();
      final latest = history.last;
      final newValue = (latest['result_value'] as num).toDouble();
      final lowerBetter = _meta(latest)['lower_is_better'] == true;
      if (lowerBetter ? newValue > oldValue : newValue < oldValue) {
        result[item.key] = _Suggestion(item.key,
          'النتيجة الأحدث أقل ملاءمة من القياس السابق وفق اتجاه الاختبار المسجل. راجع ظروف القياس وتكراره قبل اعتماد العنصر.');
      }
    }
    return result.values.toList()..sort((a,b) => a.name.compareTo(b.name));
  }

  Future<void> _save(_Suggestion item) async {
    final id = selected?.id;
    if (id == null) return;
    await AppDatabase.instance.saveDevelopmentTargetReview(
      athleteId: id, targetName: item.name, source: 'تحليل وصفي لبيانات التقييم',
      rationale: item.reason, status: 'pending');
    await _loadSelected();
  }

  Future<void> _addManual() async {
    final id = selected?.id;
    if (id == null) return;
    final name = TextEditingController();
    final reason = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('إضافة عنصر تطوير'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'عنصر التطوير *')),
        TextField(controller: reason, maxLines: 3, decoration: const InputDecoration(labelText: 'سبب الاختيار')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, name.text.trim().isNotEmpty), child: const Text('حفظ للمراجعة')),
      ],
    ));
    if (ok == true) {
      await AppDatabase.instance.saveDevelopmentTargetReview(
        athleteId: id, targetName: name.text, source: 'المدرب',
        rationale: reason.text.trim(), status: 'pending');
      await _loadSelected();
    }
    name.dispose(); reason.dispose();
  }

  Future<void> _status(Map<String,Object?> row, String status) async {
    await AppDatabase.instance.saveDevelopmentTargetReview(
      athleteId: row['athlete_id'] as int,
      targetName: row['target_name'].toString(),
      source: row['source']?.toString() ?? 'المدرب',
      rationale: row['rationale']?.toString(),
      status: status,
      coachNote: row['coach_note']?.toString());
    await _loadSelected();
  }

  Future<void> _edit(Map<String,Object?> row) async {
    final targetName = TextEditingController(text: row['target_name']?.toString() ?? '');
    final note = TextEditingController(text: row['coach_note']?.toString() ?? '');
    final reason = TextEditingController(text: row['rationale']?.toString() ?? '');
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('مراجعة: ' + row['target_name'].toString()),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: targetName, decoration: const InputDecoration(labelText: 'اسم عنصر التطوير')),
        TextField(controller: reason, maxLines: 3, decoration: const InputDecoration(labelText: 'مبرر / سبب الاختيار')),
        TextField(controller: note, maxLines: 3, decoration: const InputDecoration(labelText: 'ملاحظة المدرب')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
      ],
    ));
    if (ok == true) {
      try {
        await AppDatabase.instance.updateDevelopmentTargetReview(
          id: row['id'] as int,
          targetName: targetName.text,
          rationale: reason.text,
          coachNote: note.text,
        );
        await _loadSelected();
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تعديل العنصر: $error')),
        );
      }
    }
    targetName.dispose(); note.dispose(); reason.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = _suggestions();
    return Scaffold(
      appBar: AppBar(title: const Text('مراجعة عناصر التطوير')),
      floatingActionButton: selected == null ? null : FloatingActionButton.extended(
        onPressed: _addManual, icon: const Icon(Icons.add), label: const Text('إضافة عنصر')),
      body: loading ? const Center(child: CircularProgressIndicator()) :
        athletes.isEmpty ? const Center(child: Text('أضف مصارعاً أولاً')) :
        RefreshIndicator(onRefresh: _loadSelected, child: ListView(padding: const EdgeInsets.fromLTRB(16,12,16,90), children: [
          DropdownButtonFormField<Athlete>(
            value: selected, isExpanded: true,
            decoration: const InputDecoration(labelText: 'المصارع', border: OutlineInputBorder()),
            items: athletes.map((a) => DropdownMenuItem(value: a, child: Text(a.name))).toList(),
            onChanged: (v) async { setState(() => selected = v); await _loadSelected(); }),
          const SizedBox(height: 12),
          const Card(child: Padding(padding: EdgeInsets.all(12), child: Text(
            'المؤشرات التالية وصفية وتعتمد على البيانات المسجلة. لا يصنف النظام المصارع إلى ضعيف أو قوي، ولا يعتمد أي عنصر تلقائياً. القرار النهائي للمدرب.'))),
          Text('مؤشرات مقترحة للمراجعة (' + suggestions.length.toString() + ')',
            style: Theme.of(context).textTheme.titleMedium),
          if (suggestions.isEmpty) const Text('لا توجد مؤشرات جديدة كافية حالياً. يمكنك إضافة عنصر يدوياً.'),
          ...suggestions.map((s) => Card(child: ListTile(
            title: Text(s.name), subtitle: Text(s.reason),
            trailing: IconButton(icon: const Icon(Icons.add_circle_outline, color: Colors.teal),
              tooltip: 'إضافة للمراجعة', onPressed: () => _save(s))))),
          const Divider(height: 28),
          Text('قائمة العناصر وقرارات المدرب', style: Theme.of(context).textTheme.titleMedium),
          if (reviews.isEmpty) const Text('لا توجد عناصر محفوظة لهذا المصارع.'),
          ...reviews.map((r) {
            final status = r['status']?.toString() ?? 'pending';
            final label = status == 'approved' ? 'معتمد من المدرب' : status == 'rejected' ? 'مرفوض' : 'بانتظار مراجعة المدرب';
            final color = status == 'approved' ? Colors.green : status == 'rejected' ? Colors.grey : Colors.orange;
            return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: Text(r['target_name'].toString(), style: const TextStyle(fontWeight: FontWeight.bold))),
                  Chip(label: Text(label, style: TextStyle(color: color)))]),
                if ((r['rationale']?.toString() ?? '').isNotEmpty) Text(r['rationale'].toString()),
                if ((r['coach_note']?.toString() ?? '').isNotEmpty) Text('ملاحظة المدرب: ' + r['coach_note'].toString()),
                Wrap(spacing: 4, children: [
                  TextButton.icon(onPressed: () => _edit(r), icon: const Icon(Icons.edit_note), label: const Text('تعديل الملاحظات')),
                  if (status != 'approved') TextButton.icon(onPressed: () => _status(r,'approved'), icon: const Icon(Icons.check_circle_outline), label: const Text('اعتماد')),
                  if (status != 'rejected') TextButton.icon(onPressed: () => _status(r,'rejected'), icon: const Icon(Icons.cancel_outlined), label: const Text('رفض')),
                  if (status != 'pending') TextButton(onPressed: () => _status(r,'pending'), child: const Text('إعادة للمراجعة')),
                ]),
              ])));
          }),
          const SizedBox(height: 12),
          const Text('العناصر المعتمدة محفوظة منفصلة عن المقترحات المعلقة والمرفوضة. سيجري ربطها بأهداف البرنامج في خطوة التخطيط، ولا تدخل إليه قبل اعتماد المدرب.',
            style: TextStyle(color: Colors.blueGrey, fontSize: 12)),
        ])),
    );
  }
}

class _Suggestion {
  final String name;
  final String reason;
  const _Suggestion(this.name, this.reason);
}
