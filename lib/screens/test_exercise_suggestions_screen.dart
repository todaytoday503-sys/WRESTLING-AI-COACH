import 'package:flutter/material.dart';
import '../database/app_database.dart';

class TestExerciseSuggestionsScreen extends StatefulWidget {
  const TestExerciseSuggestionsScreen({super.key});

  @override
  State<TestExerciseSuggestionsScreen> createState() => _TestExerciseSuggestionsScreenState();
}

class _TestExerciseSuggestionsScreenState extends State<TestExerciseSuggestionsScreen> {
  List<Map<String, Object?>> _rows = [];
  bool _loading = true;
  String _age = 'الكل';
  String _status = 'الكل';
  String _style = 'الكل';
  String _testName = 'الكل';

  static const List<String> _testNames = [
    'الكل',
    'الوثب العريض من الثبات', 'الوثب العمودي', 'رمي الكرة الطبية من الجلوس',
    'قوة القبضة - اليد اليمنى', 'قوة القبضة - اليد اليسرى', 'اختبار الضغط',
    'الثبات الأمامي Plank', 'الثبات الجانبي - يمين', 'الثبات الجانبي - يسار',
    'عدو 10 أمتار', 'عدو 20 مترًا', 'عدو 30 مترًا',
    'الجري الترددي 4 × 10 أمتار', 'الوقوف على قدم واحدة', 'سرعة الاختراق',
    'تكرار الاختراق الصحيح', 'التحرك في وضع المصارعة - مسار محدد',
    'رمي الدمية خلال 30 ثانية',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = await AppDatabase.instance.getTestExerciseSuggestions(
        sourceTestName: _testName == 'الكل' ? null : _testName,
        ageGroup: _age == 'الكل' ? null : _age,
        reviewStatus: _statusCode(_status),
      );
      if (!mounted) return;
      setState(() {
        _rows = rows.where((r) => _style == 'الكل' || r['wrestling_style'] == _style).toList();
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _message('تعذر تحميل الاقتراحات: $e');
    }
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  String? _statusCode(String value) => switch (value) {
    'مسودة' => 'draft',
    'قيد المراجعة' => 'pending_review',
    'معتمد الارتباط' => 'approved',
    'مرفوض' => 'rejected',
    _ => null,
  };

  String _statusLabel(String value) => switch (value) {
    'draft' => 'مسودة',
    'pending_review' => 'قيد المراجعة',
    'approved' => 'معتمد الارتباط',
    'rejected' => 'مرفوض',
    _ => value,
  };

  Color _statusColor(String value) => switch (value) {
    'approved' => const Color(0xFF147D59),
    'rejected' => const Color(0xFFB42318),
    'pending_review' => const Color(0xFFB76E00),
    _ => const Color(0xFF64748B),
  };

  String _conversionLabel(String value) => switch (value) {
    'movement_pattern' => 'تحويل نمط حركي',
    'capacity_target' => 'استهداف قدرة',
    'specialized_wrestling' => 'تدريب مصارعة متخصص',
    'measurement_only' => 'قياس فقط',
    _ => value,
  };

  Future<void> _review(Map<String, Object?> row) async {
    final reviewer = TextEditingController(text: row['reviewer_name']?.toString() ?? '');
    String next = row['review_status']?.toString() ?? 'draft';
    final selected = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: const Text('مراجعة ارتباط الاختبار بالتدريب'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('الاختبار: ${row['source_test_name']}'),
            const SizedBox(height: 6),
            Text('التدريب المرشح: ${row['candidate_exercise_name']}'),
            const SizedBox(height: 12),
            TextField(controller: reviewer, decoration: const InputDecoration(labelText: 'اسم المراجع *')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: next,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'حالة ارتباط الاختبار بالتدريب'),
              items: const [
                DropdownMenuItem(value: 'draft', child: Text('مسودة - دون مراجعة')),
                DropdownMenuItem(value: 'pending_review', child: Text('قيد المراجعة')),
                DropdownMenuItem(value: 'approved', child: Text('معتمد الارتباط')),
                DropdownMenuItem(value: 'rejected', child: Text('مرفوض')),
              ],
              onChanged: (v) => refresh(() => next = v ?? next),
            ),
            const SizedBox(height: 10),
            const Text('هذا الإجراء يراجع صلة الاختبار بالتدريب فقط. لا يعتمد التدريب نفسه ولا جرعته ولا يجعله متاحًا للتوليد الآلي.', style: TextStyle(color: Color(0xFF9A5B00), fontSize: 12, height: 1.5)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: reviewer.text.trim().isEmpty ? null : () => Navigator.pop(ctx, next),
              child: const Text('حفظ المراجعة'),
            ),
          ],
        ),
      ),
    );
    if (selected != null) {
      try {
        await AppDatabase.instance.reviewTestExerciseSuggestion(
          id: row['id'] as int,
          reviewStatus: selected,
          reviewerName: reviewer.text.trim(),
        );
        _message('تم تحديث حالة ارتباط الاختبار فقط.');
        await _load();
      } catch (e) {
        _message('تعذر حفظ المراجعة: $e');
      }
    }
    reviewer.dispose();
  }

  Widget _filter<T>(String label, T value, List<T> options, ValueChanged<T?> onChanged) =>
    DropdownButtonFormField<T>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, isDense: true, border: const OutlineInputBorder()),
      items: options.map((v) => DropdownMenuItem<T>(value: v, child: Text(v.toString(), overflow: TextOverflow.ellipsis))).toList(),
      onChanged: onChanged,
    );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('اقتراحات التدريبات المرتبطة بالاختبارات'),
      actions: [IconButton(tooltip: 'تحديث', onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    backgroundColor: const Color(0xFFF4F7FB),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFDCE5EF))),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('مراجعة علمية قبل الاستخدام', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF10233F))),
                SizedBox(height: 6),
                Text('هذه الاقتراحات مسودات تربط الاختبارات بأنماط أو تدريبات مرشحة. لا تنقل زمن الاختبار أو تكراراته إلى جرعة التدريب، ولا تستنتج ضعفًا من الدرجة الخام وحدها.', style: TextStyle(height: 1.55, color: Color(0xFF526174))),
                SizedBox(height: 8),
                Text('اعتماد الارتباط لا يعني اعتماد التدريب أو جرعته.', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF9A5B00))),
              ]),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(builder: (context, constraints) {
              final wide = constraints.maxWidth > 850;
              final children = [
                _filter<String>('الاختبار المصدر', _testName, _testNames, (v) { if (v != null) setState(() => _testName = v); _load(); }),
                _filter<String>('الفئة العمرية', _age, const ['الكل','براعم','ناشئون','براعم وناشئون'], (v) { if (v != null) setState(() => _age = v); _load(); }),
                _filter<String>('أسلوب المصارعة', _style, const ['الكل','حرة','رومانية','كلاهما'], (v) { if (v != null) setState(() => _style = v); _load(); }),
                _filter<String>('حالة المراجعة', _status, const ['الكل','مسودة','قيد المراجعة','معتمد الارتباط','مرفوض'], (v) { if (v != null) setState(() => _status = v); _load(); }),
              ];
              if (wide) {
                return Row(children: children.map((child) => Expanded(
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: child),
                )).toList());
              }
              return Column(children: children.map((child) => Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: child,
              )).toList());
            }),
            const SizedBox(height: 4),
            Text('عدد الاقتراحات المعروضة: ${_rows.length}', style: const TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w700)),
            if (_rows.isEmpty)
              const Padding(padding: EdgeInsets.all(28), child: Text('لا توجد اقتراحات تطابق عوامل التصفية.', textAlign: TextAlign.center))
            else
              ..._rows.map((row) {
                final state = row['review_status']?.toString() ?? 'draft';
                final evidence = row['dose_evidence_class']?.toString() ?? 'not_established';
                return Card(
                  color: Colors.white,
                  elevation: 0,
                  margin: const EdgeInsets.only(top: 9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE1E8F0))),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: Text(row['source_test_name'].toString(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Color(0xFF10233F)))),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: _statusColor(state).withValues(alpha: .10), borderRadius: BorderRadius.circular(20)), child: Text(_statusLabel(state), style: TextStyle(color: _statusColor(state), fontSize: 11, fontWeight: FontWeight.w800))),
                      ]),
                      const SizedBox(height: 8),
                      Text(row['candidate_exercise_name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1769AA), fontSize: 14)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 7, runSpacing: 6, children: [
                        Chip(label: Text(_conversionLabel(row['conversion_class'].toString()))),
                        Chip(label: Text(row['age_group'].toString())),
                        Chip(label: Text(row['wrestling_style'].toString())),
                      ]),
                      if ((row['target_capacity'] ?? '').toString().isNotEmpty)
                        Text('القدرة المستهدفة: ${row['target_capacity']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 7),
                      Text(row['conversion_rationale'].toString(), style: const TextStyle(height: 1.5, color: Color(0xFF526174))),
                      if ((row['safety_controls'] ?? '').toString().isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Text('ضوابط السلامة: ${row['safety_controls']}', style: const TextStyle(fontSize: 12, color: Color(0xFF526174), height: 1.45)),
                      ],
                      const Divider(height: 20),
                      Text('دليل الجرعة: ${evidence == 'not_established' ? 'غير مثبت؛ لا توجد جرعة معتمدة' : evidence}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF8A5A12))),
                      if ((row['reviewer_name'] ?? '').toString().isNotEmpty)
                        Text('آخر مراجع: ${row['reviewer_name']} • ${row['reviewed_at'] ?? ''}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                      Align(alignment: AlignmentDirectional.centerEnd, child: OutlinedButton.icon(
                        onPressed: () => _review(row),
                        icon: const Icon(Icons.fact_check_outlined, size: 18),
                        label: const Text('مراجعة الارتباط'),
                      )),
                    ]),
                  ),
                );
              }),
          ],
        ),
  );
}
