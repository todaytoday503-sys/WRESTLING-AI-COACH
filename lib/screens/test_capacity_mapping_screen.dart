import 'package:flutter/material.dart';
import '../database/app_database.dart';

class TestCapacityMappingScreen extends StatefulWidget {
  const TestCapacityMappingScreen({super.key});
  @override
  State<TestCapacityMappingScreen> createState() => _TestCapacityMappingScreenState();
}

class _TestCapacityMappingScreenState extends State<TestCapacityMappingScreen> {
  List<Map<String, Object?>> _mappings = [];
  List<Map<String, Object?>> _capacities = [];
  List<Map<String, Object?>> _references = [];
  bool _loading = true;
  bool _approvedOnly = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final db = AppDatabase.instance;
      final mappings = await db.getTestCapacityMappings(approvedOnly: _approvedOnly);
      final capacities = await db.getTrainingCapacities(includeArchived: false);
      final references = await db.getScientificReferences(reviewStatus: 'approved');
      if (!mounted) return;
      setState(() { _mappings = mappings; _capacities = capacities; _references = references; _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _message('تعذر تحميل روابط الاختبارات: $e');
    }
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _add() async {
    if (_capacities.isEmpty) { _message('أضف عناصر التطوير أولاً.'); return; }
    final test = TextEditingController();
    final unit = TextEditingController();
    final rationale = TextEditingController();
    final page = TextEditingController();
    final note = TextEditingController();
    int capacityId = _capacities.first['id'] as int;
    int? referenceId = _references.isEmpty ? null : _references.first['id'] as int;
    String age = 'براعم وناشئون';
    String style = 'كلاهما';
    String method = 'descriptive';
    bool lower = false;
    final saved = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
        title: const Text('ربط اختبار بعنصر تطوير'),
        content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: test, decoration: const InputDecoration(labelText: 'اسم الاختبار كما يظهر في سجل النتائج *')),
          TextField(controller: unit, decoration: const InputDecoration(labelText: 'وحدة القياس *')),
          DropdownButtonFormField<int>(value: capacityId, isExpanded: true, decoration: const InputDecoration(labelText: 'عنصر التطوير'), items: _capacities.map((item) => DropdownMenuItem(value: item['id'] as int, child: Text(item['name'].toString()))).toList(), onChanged: (v) => refresh(() => capacityId = v ?? capacityId)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('الأقل أفضل (مثل الزمن)'), value: lower, onChanged: (v) => refresh(() => lower = v)),
          DropdownButtonFormField<String>(value: age, decoration: const InputDecoration(labelText: 'الفئة العمرية'), items: const ['براعم','ناشئين','براعم وناشئون'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => refresh(() => age = v ?? age)),
          DropdownButtonFormField<String>(value: style, decoration: const InputDecoration(labelText: 'أسلوب المصارعة'), items: const ['حرة','رومانية','كلاهما'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => refresh(() => style = v ?? style)),
          DropdownButtonFormField<String>(value: method, decoration: const InputDecoration(labelText: 'طريقة تفسير النتائج'), items: const [
            DropdownMenuItem(value: 'descriptive', child: Text('وصفي فقط - لا ينتج ترشيح ضعف')),
            DropdownMenuItem(value: 'within_athlete', child: Text('اتجاه اللاعب عبر قياسات متكررة')),
            DropdownMenuItem(value: 'normative', child: Text('مقارنة بمعايير مرجعية موثقة')),
          ], onChanged: (v) => refresh(() => method = v ?? method)),
          TextField(controller: rationale, maxLines: 3, decoration: const InputDecoration(labelText: 'مبرر الصلة بين الاختبار والعنصر *')),
          const Divider(),
          if (_references.isEmpty)
            const Text('لا توجد مراجع معتمدة متاحة. يمكن حفظ الربط كمسودة، لكن لا يمكن اعتماده.', style: TextStyle(color: Colors.deepOrange))
          else
            DropdownButtonFormField<int>(value: referenceId, isExpanded: true, decoration: const InputDecoration(labelText: 'المرجع العلمي المعتمد'), items: _references.map((ref) => DropdownMenuItem(value: ref['id'] as int, child: Text('${ref['title']} (${ref['publication_year'] ?? 'د.ت'})', maxLines: 2, overflow: TextOverflow.ellipsis))).toList(), onChanged: (v) => refresh(() => referenceId = v)),
          TextField(controller: page, decoration: const InputDecoration(labelText: 'رقم الصفحة أو القسم المحدد')),
          TextField(controller: note, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظة الدليل والتحذيرات')),
        ]))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () {
            if (test.text.trim().isEmpty || unit.text.trim().isEmpty || rationale.text.trim().isEmpty) return;
            Navigator.pop(ctx, true);
          }, child: const Text('حفظ كمسودة')),
        ],
      )));
    if (saved == true) {
      try {
        await AppDatabase.instance.addTestCapacityMapping(
          testName: test.text, capacityId: capacityId, measurementUnit: unit.text,
          lowerIsBetter: lower, ageGroup: age, wrestlingStyle: style,
          interpretationMethod: method, mappingRationale: rationale.text,
          sourceReferenceId: referenceId, sourcePage: page.text, evidenceNote: note.text,
        );
        _message('حُفظ الربط كمسودة؛ لن يستخدم في الترشيحات قبل المراجعة والاعتماد.');
        await _load();
      } catch (e) { _message('تعذر الحفظ: $e'); }
    }
    test.dispose(); unit.dispose(); rationale.dispose(); page.dispose(); note.dispose();
  }

  Future<void> _review(Map<String, Object?> row) async {
    final reviewer = TextEditingController();
    final note = TextEditingController(text: row['evidence_note']?.toString() ?? '');
    String status = row['review_status']?.toString() ?? 'draft';
    final saved = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
        title: const Text('مراجعة ربط الاختبار'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('الاختبار: ${row['test_name']}'),
          Text('الصفحة المرجعية: ${row['source_page'] ?? 'غير محددة'}'),
          TextField(controller: reviewer, decoration: const InputDecoration(labelText: 'اسم المراجع *')),
          TextField(controller: note, maxLines: 3, decoration: const InputDecoration(labelText: 'ملاحظات المراجعة')),
          DropdownButtonFormField<String>(value: status, decoration: const InputDecoration(labelText: 'حالة الربط'), items: const [
            DropdownMenuItem(value: 'draft', child: Text('مسودة')),
            DropdownMenuItem(value: 'pending_review', child: Text('قيد المراجعة')),
            DropdownMenuItem(value: 'approved', child: Text('معتمد')),
            DropdownMenuItem(value: 'rejected', child: Text('مرفوض')),
          ], onChanged: (v) => refresh(() => status = v ?? status)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () { if (reviewer.text.trim().isNotEmpty) Navigator.pop(ctx, true); }, child: const Text('حفظ المراجعة')),
        ],
      )));
    if (saved == true) {
      try {
        await AppDatabase.instance.reviewTestCapacityMapping(
          id: row['id'] as int, reviewerName: reviewer.text,
          reviewStatus: status, evidenceNote: note.text,
        );
        _message(status == 'approved' ? 'اعتمد الربط بعد التحقق من المرجع والصفحة.' : 'حُدثت حالة المراجعة.');
        await _load();
      } catch (e) { _message('تعذر اعتماد الربط: $e'); }
    }
    reviewer.dispose(); note.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('ربط الاختبارات بعناصر التطوير'), actions: [
      IconButton(tooltip: 'إضافة ربط', onPressed: _add, icon: const Icon(Icons.add)),
    ]),
    body: _loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(16), children: [
      const Card(child: Padding(padding: EdgeInsets.all(12), child: Text('تحدد هذه المكتبة الصلة الموثقة بين الاختبارات وعناصر التطوير. لا يستنتج التطبيق وجود ضعف من الدرجة الخام. الربط لا يصبح مؤهلًا للاستخدام في الترشيحات إلا بعد اعتماد المرجع والصفحة ومراجعة المبرر.'))),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('عرض الروابط المعتمدة فقط'), value: _approvedOnly, onChanged: (v) { setState(() => _approvedOnly = v); _load(); }),
      if (_mappings.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('لا توجد روابط اختبار بعناصر تطوير بعد.', textAlign: TextAlign.center)),
      ..._mappings.map((row) {
        final capacityMatches = _capacities.where((item) => item['id'] == row['capacity_id']);
        final capacityName = capacityMatches.isEmpty ? 'عنصر مؤرشف/غير متاح' : capacityMatches.first['name'].toString();
        final status = row['review_status']?.toString() ?? 'draft';
        return Card(child: ListTile(
          title: Text('${row['test_name']} ← $capacityName'),
          subtitle: Text('الوحدة: ${row['measurement_unit']} • الطريقة: ${row['interpretation_method']} • الحالة: $status\nالمرجع/الصفحة: ${row['source_reference_id'] ?? 'غير محدد'} / ${row['source_page'] ?? 'غير محددة'}'),
          isThreeLine: true,
          trailing: IconButton(tooltip: 'مراجعة الربط', icon: const Icon(Icons.fact_check_outlined), onPressed: () => _review(row)),
        ));
      }),
    ]),
  );
}
