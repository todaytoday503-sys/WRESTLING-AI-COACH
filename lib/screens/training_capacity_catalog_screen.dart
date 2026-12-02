import 'dart:convert';
import 'package:flutter/material.dart';
import '../database/app_database.dart';

class TrainingCapacityCatalogScreen extends StatefulWidget {
  const TrainingCapacityCatalogScreen({super.key});

  @override
  State<TrainingCapacityCatalogScreen> createState() => _TrainingCapacityCatalogScreenState();
}

class _TrainingCapacityCatalogScreenState extends State<TrainingCapacityCatalogScreen> {
  String _domain = 'all';
  bool _includeArchived = false;
  late Future<List<Map<String, Object?>>> _items;

  static const Map<String, String> _domains = {
    'physical': 'اللياقة البدنية',
    'skill': 'المهارات الفنية',
    'tactical': 'العناصر الخططية',
    'motor': 'القدرات الحركية',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _items = AppDatabase.instance.getTrainingCapacities(
      domain: _domain,
      includeArchived: _includeArchived,
    );
  }

  void _refresh() {
    if (mounted) setState(_load);
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _edit({Map<String, Object?>? item}) async {
    final name = TextEditingController(text: item?['name']?.toString() ?? '');
    final description = TextEditingController(text: item?['description']?.toString() ?? '');
    final method = TextEditingController(text: item?['measurement_method']?.toString() ?? '');
    final reviewer = TextEditingController(text: 'المدرب');
    final reason = TextEditingController();
    String domain = item?['domain']?.toString() ?? (_domain == 'all' ? 'physical' : _domain);
    String age = item?['age_group']?.toString() ?? 'براعم وناشئون';
    String style = item?['wrestling_style']?.toString() ?? 'كلاهما';

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: Text(item == null ? 'إضافة عنصر مستهدف' : 'تعديل العنصر'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم العنصر *')),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: domain,
                    decoration: const InputDecoration(labelText: 'المجال'),
                    items: _domains.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                    onChanged: (v) => setDialog(() => domain = v ?? domain),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: description, maxLines: 3, decoration: const InputDecoration(labelText: 'تعريف العنصر ووصفه')),
                  const SizedBox(height: 8),
                  TextField(controller: method, maxLines: 2, decoration: const InputDecoration(labelText: 'طريقة القياس أو التقييم (إن وجدت)')),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: age,
                    decoration: const InputDecoration(labelText: 'الفئة العمرية'),
                    items: const ['براعم','ناشئين','براعم وناشئون'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) => setDialog(() => age = v ?? age),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: style,
                    decoration: const InputDecoration(labelText: 'أسلوب المصارعة'),
                    items: const ['حرة','رومانية','كلاهما'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) => setDialog(() => style = v ?? style),
                  ),
                  const Divider(height: 24),
                  TextField(controller: reviewer, decoration: const InputDecoration(labelText: 'اسم من أجرى التعديل *')),
                  const SizedBox(height: 8),
                  TextField(controller: reason, maxLines: 2, decoration: const InputDecoration(labelText: 'سبب الإضافة أو التعديل *')),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isEmpty || reviewer.text.trim().isEmpty || reason.text.trim().isEmpty) return;
                Navigator.pop(dialogContext, true);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      try {
        if (item == null) {
          await AppDatabase.instance.addTrainingCapacity(
            name: name.text, domain: domain, description: description.text,
            measurementMethod: method.text, ageGroup: age, wrestlingStyle: style,
            changedBy: reviewer.text, changeReason: reason.text,
          );
          _message('أضيف العنصر إلى المكتبة القابلة للتعديل');
        } else {
          await AppDatabase.instance.updateTrainingCapacity(
            id: item['id'] as int, name: name.text, domain: domain,
            description: description.text, measurementMethod: method.text,
            ageGroup: age, wrestlingStyle: style,
            changedBy: reviewer.text, changeReason: reason.text,
          );
          _message('تم تحديث العنصر مع الاحتفاظ بمعرفه وسجل تعديلاته');
        }
        _refresh();
      } catch (e) {
        _message('تعذر حفظ العنصر: $e');
      }
    }
    name.dispose();
    description.dispose();
    method.dispose();
    reviewer.dispose();
    reason.dispose();
  }

  Future<void> _toggleArchive(Map<String, Object?> item) async {
    final active = (item['is_active'] as int? ?? 1) == 1;
    final reviewer = TextEditingController(text: 'المدرب');
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(active ? 'أرشفة العنصر' : 'إعادة تفعيل العنصر'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(active
              ? 'سيختفي العنصر من الاختيارات النشطة الجديدة، مع الاحتفاظ بسجلاته السابقة.'
              : 'سيعود العنصر إلى قائمة العناصر النشطة.'),
            TextField(controller: reviewer, decoration: const InputDecoration(labelText: 'اسم من أجرى الإجراء')),
            TextField(controller: reason, decoration: const InputDecoration(labelText: 'سبب الإجراء')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              if (reviewer.text.trim().isNotEmpty && reason.text.trim().isNotEmpty) Navigator.pop(ctx, true);
            },
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await AppDatabase.instance.setTrainingCapacityActive(
          id: item['id'] as int, active: !active,
          changedBy: reviewer.text, changeReason: reason.text,
        );
        _refresh();
      } catch (e) {
        _message('تعذر تنفيذ الإجراء: $e');
      }
    }
    reviewer.dispose();
    reason.dispose();
  }

  Future<void> _history(Map<String, Object?> item) async {
    final history = await AppDatabase.instance.getTrainingCapacityHistory(item['id'] as int);
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('سجل تعديلات: ' + (item['name']?.toString() ?? '')),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (history.isEmpty) const Text('لا توجد تعديلات مسجلة.'),
                ...history.map((entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((entry['action'] ?? '').toString() + ' • ' + (entry['created_at'] ?? '').toString(),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text('بواسطة: ' + (entry['changed_by'] ?? '').toString()),
                      Text('السبب: ' + (entry['change_reason'] ?? '').toString()),
                      if ((entry['old_data_json']?.toString() ?? '').isNotEmpty)
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: const Text('عرض البيانات السابقة والجديدة'),
                          children: [
                            SelectableText('قبل التعديل:\n' + const JsonEncoder.withIndent('  ').convert(jsonDecode(entry['old_data_json'].toString()))),
                            const SizedBox(height: 8),
                            SelectableText('بعد التعديل:\n' + const JsonEncoder.withIndent('  ').convert(jsonDecode(entry['new_data_json'].toString()))),
                          ],
                        ),
                      const Divider(),
                    ],
                  ),
                )),
              ],
            ),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق'))],
      ),
    );
  }

  String _domainName(String? value) => _domains[value] ?? 'غير محدد';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة عناصر التطوير'),
        actions: [
          IconButton(tooltip: 'إضافة عنصر', onPressed: () => _edit(), icon: const Icon(Icons.add)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('هذه مكتبة مرنة لتعريف عناصر اللياقة والمهارات والخطط والقدرات الحركية. يمكن تعديل الاسم والوصف وطريقة القياس أو أرشفة العنصر دون حذف سجلاته السابقة. العناصر الافتراضية ليست معايير علمية ولا تحدد جرعات تدريبية.'),
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _domain,
            decoration: const InputDecoration(labelText: 'تصفية حسب المجال'),
            items: [
              const DropdownMenuItem(value: 'all', child: Text('كل المجالات')),
              ..._domains.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))),
            ],
            onChanged: (v) => setState(() { _domain = v ?? 'all'; _load(); }),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('عرض العناصر المؤرشفة'),
            value: _includeArchived,
            onChanged: (v) => setState(() { _includeArchived = v; _load(); }),
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, Object?>>>(
            future: _items,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return Text('تعذر تحميل العناصر: ' + snapshot.error.toString());
              final items = snapshot.data ?? [];
              if (items.isEmpty) return const Card(child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('لا توجد عناصر في هذا العرض. استخدم زر الإضافة لإدخال عنصر جديد.'),
              ));
              return Column(
                children: items.map((item) {
                  final active = (item['is_active'] as int? ?? 1) == 1;
                  return Card(
                    child: ListTile(
                      title: Text(item['name']?.toString() ?? ''),
                      subtitle: Text(
                        _domainName(item['domain']?.toString()) +
                        ' • ' + (item['age_group']?.toString() ?? '') +
                        ' • ' + (item['wrestling_style']?.toString() ?? '') +
                        (active ? '' : ' • مؤرشف') +
                        ((item['description']?.toString() ?? '').isEmpty ? '' : '\n' + item['description'].toString()),
                      ),
                      isThreeLine: (item['description']?.toString() ?? '').isNotEmpty,
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'edit') _edit(item: item);
                          if (value == 'history') _history(item);
                          if (value == 'archive') _toggleArchive(item);
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'edit', child: Text('تعديل')),
                          const PopupMenuItem(value: 'history', child: Text('سجل التعديلات')),
                          PopupMenuItem(value: 'archive', child: Text(active ? 'أرشفة' : 'إعادة تفعيل')),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('إضافة عنصر'),
      ),
    );
  }
}
