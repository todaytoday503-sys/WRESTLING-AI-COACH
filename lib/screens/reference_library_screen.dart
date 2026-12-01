import 'package:flutter/material.dart';
import '../database/app_database.dart';

class ReferenceLibraryScreen extends StatefulWidget {
  const ReferenceLibraryScreen({super.key});
  @override
  State<ReferenceLibraryScreen> createState() => _ReferenceLibraryScreenState();
}

class _ReferenceLibraryScreenState extends State<ReferenceLibraryScreen> {
  final search = TextEditingController();
  String status = 'الكل';
  late Future<List<Map<String, Object?>>> references;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void load() {
    references = AppDatabase.instance.getScientificReferences(
      search: search.text,
      reviewStatus: status == 'الكل' ? null : status,
    );
  }

  void message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  String statusLabel(String value) {
    switch (value) {
      case 'source_verified': return 'تم التحقق من المصدر';
      case 'approved': return 'معتمد';
      case 'rejected': return 'مرفوض';
      default: return 'قيد المراجعة';
    }
  }

  Color statusColor(String value) {
    switch (value) {
      case 'approved': return Colors.green;
      case 'rejected': return Colors.red;
      case 'source_verified': return Colors.blue;
      default: return Colors.orange;
    }
  }

  Future<void> addReference() async {
    final fields = <String, TextEditingController>{
      'title': TextEditingController(),
      'authors': TextEditingController(),
      'year': TextEditingController(),
      'publisher': TextEditingController(),
      'topic': TextEditingController(),
      'age': TextEditingController(),
      'relevance': TextEditingController(),
      'pages': TextEditingController(),
      'doi': TextEditingController(),
      'url': TextEditingController(),
      'notes': TextEditingController(),
    };
    String type = 'كتاب';
    const types = ['كتاب','بحث محكم','رسالة علمية','دليل/معيار رسمي','تقرير علمي','مصدر إلكتروني'];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('إضافة مرجع علمي'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: fields['title'], decoration: const InputDecoration(labelText: 'عنوان المرجع *')),
                TextField(controller: fields['authors'], decoration: const InputDecoration(labelText: 'المؤلفون / الجهة *')),
                TextField(controller: fields['year'], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سنة النشر')),
                TextField(controller: fields['publisher'], decoration: const InputDecoration(labelText: 'الناشر / المجلة / الجامعة')),
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'نوع المرجع'),
                  items: types.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                  onChanged: (v) => setDialog(() => type = v ?? type),
                ),
                TextField(controller: fields['topic'], decoration: const InputDecoration(labelText: 'الموضوع العلمي *')),
                TextField(controller: fields['age'], decoration: const InputDecoration(labelText: 'الفئة العمرية التي يتناولها')),
                TextField(controller: fields['relevance'], maxLines: 2, decoration: const InputDecoration(labelText: 'مدى صلته بالمصارعة')),
                TextField(controller: fields['pages'], decoration: const InputDecoration(labelText: 'الصفحات / الفصل')),
                TextField(controller: fields['doi'], decoration: const InputDecoration(labelText: 'DOI')),
                TextField(controller: fields['url'], decoration: const InputDecoration(labelText: 'رابط المصدر')),
                TextField(controller: fields['notes'], maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات التقييم العلمي')),
                const SizedBox(height: 8),
                const Text('يحفظ المرجع أولاً قيد المراجعة، ولا يصبح مصدرًا معتمدًا لمحتوى التطبيق تلقائيًا.', style: TextStyle(color: Colors.deepOrange)),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, fields['title']!.text.trim().isNotEmpty && fields['authors']!.text.trim().isNotEmpty && fields['topic']!.text.trim().isNotEmpty), child: const Text('حفظ المرجع')),
          ],
        ),
      ),
    );
    if (ok == true) {
      try {
        String value(String key) => fields[key]!.text.trim();
        await AppDatabase.instance.addScientificReference(
          title: value('title'),
          authors: value('authors'),
          publicationYear: int.tryParse(value('year')),
          publisher: value('publisher'),
          referenceType: type,
          topic: value('topic'),
          ageScope: value('age'),
          wrestlingRelevance: value('relevance'),
          pageRange: value('pages'),
          doi: value('doi'),
          sourceUrl: value('url'),
          qualityNotes: value('notes'),
        );
        if (mounted) setState(load);
        message('تم حفظ المرجع في قائمة المراجعة');
      } catch (e) {
        message('تعذر حفظ المرجع: $e');
      }
    }
    for (final field in fields.values) {
      field.dispose();
    }
  }

  Future<void> review(Map<String, Object?> item) async {
    String selected = item['review_status'] as String? ?? 'pending_review';
    final notes = TextEditingController(text: item['quality_notes']?.toString() ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('مراجعة المرجع'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(item['title']?.toString() ?? ''),
            const SizedBox(height: 8),
            const Text('تحقق من بيانات النشر والمصدر ومدى صلته بتدريب المصارعة قبل تغيير الحالة.'),
            DropdownButtonFormField<String>(
              value: selected,
              decoration: const InputDecoration(labelText: 'حالة المرجع'),
              items: const [
                DropdownMenuItem(value: 'pending_review', child: Text('قيد المراجعة')),
                DropdownMenuItem(value: 'source_verified', child: Text('تم التحقق من المصدر')),
                DropdownMenuItem(value: 'approved', child: Text('اعتماد المرجع')),
                DropdownMenuItem(value: 'rejected', child: Text('رفض المرجع')),
              ],
              onChanged: (v) => setDialog(() => selected = v ?? selected),
            ),
            TextField(controller: notes, maxLines: 3, decoration: const InputDecoration(labelText: 'ملاحظات التقييم')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, selected), child: const Text('حفظ الحالة')),
          ],
        ),
      ),
    );
    if (result != null) {
      try {
        await AppDatabase.instance.updateScientificReferenceStatus(
          item['id'] as int,
          reviewStatus: result,
          qualityNotes: notes.text.trim(),
        );
        if (mounted) setState(load);
        message('تم تحديث حالة المرجع');
      } catch (e) {
        message('لم يتم اعتماد المرجع: $e');
      }
    }
    notes.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('المراجع العلمية')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: addReference,
      icon: const Icon(Icons.add),
      label: const Text('إضافة مرجع'),
    ),
    body: Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          TextField(
            controller: search,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'بحث بالعنوان أو المؤلف أو الموضوع'),
            onChanged: (_) => setState(load),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: status,
            decoration: const InputDecoration(labelText: 'حالة المراجعة'),
            items: const ['الكل','pending_review','source_verified','approved','rejected'].map((v) =>
              DropdownMenuItem(value: v, child: Text(v == 'الكل' ? 'كل المراجع' : statusLabelStatic(v))),
            ).toList(),
            onChanged: (v) => setState(() { status = v ?? 'الكل'; load(); }),
          ),
        ]),
      ),
      Expanded(
        child: FutureBuilder<List<Map<String, Object?>>>(
          future: references,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return Center(child: Text('تعذر تحميل المراجع: ${snapshot.error}'));
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return const Center(child: Text('لا توجد مراجع مسجلة بعد. أضف المراجع التي تريد مراجعتها.'));
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 90),
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final item = rows[index];
                final current = item['review_status']?.toString() ?? 'pending_review';
                return Card(
                  child: ListTile(
                    title: Text(item['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${item['authors'] ?? ''} • ${item['publication_year'] ?? 'سنة غير محددة'}'),
                      Text('${item['reference_type'] ?? ''} • ${item['topic'] ?? ''}'),
                      if ((item['page_range'] ?? '').toString().isNotEmpty) Text('الصفحات: ${item['page_range']}'),
                      if ((item['source_url'] ?? '').toString().isNotEmpty) Text('الرابط: ${item['source_url']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 5),
                      Text(statusLabel(current), style: TextStyle(color: statusColor(current), fontWeight: FontWeight.bold)),
                    ]),
                    isThreeLine: true,
                    trailing: IconButton(icon: const Icon(Icons.fact_check_outlined), tooltip: 'مراجعة المرجع', onPressed: () => review(item)),
                    onTap: () => review(item),
                  ),
                );
              },
            );
          },
        ),
      ),
    ]),
  );
}

String statusLabelStatic(String value) {
  switch (value) {
    case 'source_verified': return 'تم التحقق من المصدر';
    case 'approved': return 'معتمد';
    case 'rejected': return 'مرفوض';
    default: return 'قيد المراجعة';
  }
}
