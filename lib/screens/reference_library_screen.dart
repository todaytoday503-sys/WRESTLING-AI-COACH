import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'knowledge_base_screen.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:read_pdf_text/read_pdf_text.dart';
import '../database/app_database.dart';

class ReferenceLibraryScreen extends StatefulWidget {
  const ReferenceLibraryScreen({super.key});
  @override
  State<ReferenceLibraryScreen> createState() => _ReferenceLibraryScreenState();
}

class _ReferenceLibraryScreenState extends State<ReferenceLibraryScreen> {
  final search = TextEditingController();
  String status = 'الكل';
  bool showReferenceList = false;
  bool showEvidenceRegistry = false;
  bool importing = false;
  late Future<List<Map<String, Object?>>> references;
  late Future<List<Map<String, Object?>>> evidenceSources;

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
    evidenceSources = AppDatabase.instance.getExerciseEvidenceSources();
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


  Future<void> addReferenceFromPhone() async {
    if (importing) return;
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom, allowedExtensions: ['pdf'], withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final selected = picked.files.single;
    if (selected.size > 100 * 1024 * 1024) {
      message('حجم الملف أكبر من الحد المسموح (100 ميجابايت)');
      return;
    }
    final bytes = selected.bytes;
    if (bytes == null || bytes.isEmpty) {
      message('تعذر قراءة ملف PDF من الهاتف');
      return;
    }
    final title = TextEditingController(text: path.basenameWithoutExtension(selected.name));
    final authors = TextEditingController();
    final topic = TextEditingController();
    final year = TextEditingController();
    String type = 'كتاب';
    const types = ['كتاب','بحث محكم','رسالة علمية','دليل/معيار رسمي','تقرير علمي','مصدر إلكتروني'];
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('بيانات المرجع المضاف'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: title, decoration: const InputDecoration(labelText: 'عنوان المرجع *')),
            TextField(controller: authors, decoration: const InputDecoration(labelText: 'المؤلفون / الجهة *')),
            TextField(controller: topic, decoration: const InputDecoration(labelText: 'الموضوع العلمي *')),
            TextField(controller: year, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سنة النشر')),
            DropdownButtonFormField<String>(
              value: type, decoration: const InputDecoration(labelText: 'نوع المرجع'),
              items: types.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: (v) => setDialog(() => type = v ?? type),
            ),
            const SizedBox(height: 8),
            Text('الملف: ${selected.name}', maxLines: 2, overflow: TextOverflow.ellipsis),
            const Text('سيُستخرج النص صفحةً صفحة للبحث داخله. الملفات المصورة التي لا تحتوي نصًا ستظهر كـ«تحتاج OCR».', style: TextStyle(fontSize: 12)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx,
              title.text.trim().isNotEmpty && authors.text.trim().isNotEmpty && topic.text.trim().isNotEmpty),
              child: const Text('إضافة وفهرسة')),
          ],
        ),
      ),
    );
    if (accepted != true) {
      title.dispose(); authors.dispose(); topic.dispose(); year.dispose();
      return;
    }
    setState(() => importing = true);
    String? savedPath;
    try {
      final directory = Directory(path.join(await getDatabasesPath(), 'reference_files'));
      await directory.create(recursive: true);
      final safeName = '${DateTime.now().microsecondsSinceEpoch}_${path.basename(selected.name).replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')}';
      savedPath = path.join(directory.path, safeName);
      await File(savedPath).writeAsBytes(bytes, flush: true);
      final referenceId = await AppDatabase.instance.addScientificReference(
        title: title.text.trim(), authors: authors.text.trim(),
        publicationYear: int.tryParse(year.text.trim()), referenceType: type,
        topic: topic.text.trim(), pageRange: 'ملف PDF مرفق',
        qualityNotes: 'تم استيراد الملف من الهاتف؛ يلزم التحقق من بيانات النشر والمحتوى قبل اعتماد المرجع.',
      );
      try {
        final pages = await ReadPdfText.getPDFtextPaginated(savedPath);
        await AppDatabase.instance.attachScientificReferencePdf(
          referenceId: referenceId, filePath: savedPath, fileName: selected.name,
          fileSize: selected.size, pageTexts: pages,
        );
        final extracted = pages.fold<int>(0, (sum, page) => sum + page.trim().length);
        message(extracted == 0
          ? 'أضيف المرجع، لكن لم يُستخرج نص قابل للبحث. قد يكون PDF مصورًا ويحتاج OCR.'
          : 'تمت إضافة المرجع وفهرسة ${pages.length} صفحة للبحث. ما زال قيد المراجعة العلمية.');
      } catch (e) {
        await AppDatabase.instance.attachScientificReferencePdf(
          referenceId: referenceId, filePath: savedPath, fileName: selected.name,
          fileSize: selected.size, pageTexts: const [],
        );
        message('تم حفظ المرجع والملف، لكن تعذر استخراج النص: $e');
      }
      if (mounted) setState(() { load(); showReferenceList = true; });
    } catch (e) {
      if (savedPath != null) { try { await File(savedPath).delete(); } catch (_) {} }
      message('تعذرت إضافة المرجع: $e');
    } finally {
      title.dispose(); authors.dispose(); topic.dispose(); year.dispose();
      if (mounted) setState(() => importing = false);
    }
  }

  Future<void> showReferenceContent(Map<String, Object?> item) async {
    final id = item['id'] as int;
    final query = TextEditingController();
    List<Map<String, Object?>> pages = [];
    bool loading = true;
    bool initialLoadStarted = false;
    String? error;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) {
          Future<void> loadPages() async {
            setDialog(() { loading = true; error = null; });
            try {
              final term = query.text.trim();
              final result = term.isEmpty
                  ? await AppDatabase.instance.getScientificReferencePages(id)
                  : await AppDatabase.instance.getReferencePageMatches(id, term);
              setDialog(() { pages = result; loading = false; });
            } catch (e) {
              setDialog(() { error = e.toString(); loading = false; });
            }
          }
          if (!initialLoadStarted && loading && pages.isEmpty && error == null) {
            // Schedule the initial page load only once, even if the dialog rebuilds.
            initialLoadStarted = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (dialogContext.mounted) loadPages();
            });
          }
          return AlertDialog(
            title: Text(item['title']?.toString() ?? 'محتوى المرجع'),
            content: SizedBox(
              width: 560,
              height: MediaQuery.of(dialogContext).size.height * 0.66,
              child: Column(children: [
                TextField(
                  controller: query,
                  decoration: InputDecoration(
                    labelText: 'بحث داخل صفحات المرجع',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () { query.clear(); loadPages(); },
                    ),
                  ),
                  onSubmitted: (_) => loadPages(),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : error != null
                      ? Center(child: Text('تعذر تحميل الصفحات: $error'))
                      : pages.isEmpty
                        ? const Center(child: Text('لا توجد صفحات نصية قابلة للعرض أو لا توجد نتائج مطابقة. قد يحتاج الملف المصور إلى OCR.'))
                        : Scrollbar(
                            thumbVisibility: true,
                            child: ListView.builder(
                            primary: false,
                            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                            itemCount: pages.length,
                            itemBuilder: (_, index) {
                              final page = pages[index];
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(child: Text('صفحة ${page['page_number']}', style: const TextStyle(fontWeight: FontWeight.bold))),
                                          if ((item['review_status']?.toString() ?? '') == 'approved')
                                            TextButton.icon(
                                              icon: const Icon(Icons.post_add, size: 18),
                                              label: const Text('إنشاء قاعدة من الصفحة'),
                                              onPressed: () {
                                                final excerpt = (page['page_text']?.toString() ?? '');
                                                Navigator.pop(dialogContext);
                                                Navigator.of(context).push(MaterialPageRoute(
                                                  builder: (_) => KnowledgeBaseScreen(
                                                    initialReferenceId: id,
                                                    initialSourcePage: page['page_number'].toString(),
                                                    initialEvidenceExcerpt: excerpt.length > 1200
                                                        ? excerpt.substring(0, 1200)
                                                        : excerpt,
                                                  ),
                                                ));
                                              },
                                            )
                                          else
                                            const Text('اعتمد المرجع أولاً', style: TextStyle(fontSize: 11, color: Colors.deepOrange)),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      SelectableText(page['page_text']?.toString() ?? ''),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          ),
                ),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق')),
              TextButton(onPressed: loadPages, child: const Text('عرض كل الصفحات')),
            ],
          );
        },
      ),
    );
    query.dispose();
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

  Widget evidenceSourceCard(Map<String, Object?> item) {
    Map<String, dynamic> metadata = {};
    try {
      final raw = item['metadata_json']?.toString();
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) metadata = decoded;
      }
    } catch (_) {
      metadata = {'ملاحظة': 'تعذر تحليل البيانات الوصفية لهذا المصدر.'};
    }
    String displayValue(Object? value) {
      if (value == null) return 'غير مذكور';
      if (value is List || value is Map) return const JsonEncoder.withIndent('  ').convert(value);
      return value.toString();
    }
    return Card(
      child: ExpansionTile(
        title: Text(item['title']?.toString() ?? 'مصدر دون عنوان',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            '${item['authors'] ?? 'المؤلف غير محدد'} • ${item['year'] ?? 'سنة غير محددة'}'
            '\n${item['journal'] ?? 'المجلة غير محددة'}'
            '\nسجلات الجرعات المرتبطة: ${item['dose_record_count'] ?? 0}',
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        children: [
          if ((item['quality_assessment'] ?? '').toString().isNotEmpty)
            Align(alignment: Alignment.centerRight,
              child: Text('تقييم اكتمال الدليل: ${item['quality_assessment']}')),
          if (metadata.isNotEmpty) ...metadata.entries.map((entry) => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: SelectableText('${entry.key}: ${displayValue(entry.value)}'),
            ),
          )),
          if ((item['doi'] ?? '').toString().isNotEmpty)
            Align(alignment: Alignment.centerRight,
              child: SelectableText('DOI: ${item['doi']}')),
          if ((item['url'] ?? '').toString().isNotEmpty)
            Align(alignment: Alignment.centerRight,
              child: SelectableText('الرابط: ${item['url']}')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('المراجع العلمية')),
    body: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: Row(children: [
          Expanded(child: OutlinedButton.icon(
            onPressed: () => setState(() {
              showReferenceList = !showReferenceList;
              if (showReferenceList) showEvidenceRegistry = false;
            }),
            icon: const Icon(Icons.menu_book),
            label: Text(showReferenceList ? 'إخفاء قائمة المراجع' : 'عرض المراجع'),
          )),
          const SizedBox(width: 8),
          Expanded(child: FilledButton.icon(
            onPressed: importing ? null : addReferenceFromPhone,
            icon: importing ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.upload_file),
            label: Text(importing ? 'جارٍ الاستيراد...' : 'إضافة مرجع من الهاتف'),
          )),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => setState(() {
              showEvidenceRegistry = !showEvidenceRegistry;
              if (showEvidenceRegistry) showReferenceList = false;
            }),
            icon: const Icon(Icons.science_outlined),
            label: Text(showEvidenceRegistry
                ? 'إخفاء سجل دراسات الجرعات'
                : 'عرض سجل دراسات الجرعات والأدلة'),
          ),
        ),
      ),
      if (showEvidenceRegistry) Expanded(
        child: FutureBuilder<List<Map<String, Object?>>>(
          future: evidenceSources,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('تعذر تحميل سجل الأدلة: ${snapshot.error}'));
            }
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return const Center(child: Text('لا توجد مصادر مسجلة.'));
            return ListView.builder(
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 90),
              itemCount: rows.length,
              itemBuilder: (_, index) => evidenceSourceCard(rows[index]),
            );
          },
        ),
      ),
      if (showReferenceList) Padding(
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
      if (showReferenceList) Expanded(
        child: FutureBuilder<List<Map<String, Object?>>>(
          future: references,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return Center(child: Text('تعذر تحميل المراجع: ${snapshot.error}'));
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return const Center(child: Text('لا توجد مراجع مسجلة بعد. أضف المراجع التي تريد مراجعتها.'));
            return ListView.builder(
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
                      if ((item['file_name'] ?? '').toString().isNotEmpty) Text('ملف: ${item['file_name']}'),
                      if ((item['processing_status'] ?? '').toString() == 'indexed') Text('مفهرس للبحث • ${item['extracted_character_count'] ?? 0} حرف'),
                      if ((item['processing_status'] ?? '').toString() == 'needs_ocr') const Text('الملف يحتاج OCR لاستخراج النص'),
                    ]),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.menu_book_outlined),
                          tooltip: 'عرض صفحات المرجع',
                          onPressed: () => showReferenceContent(item),
                        ),
                        IconButton(
                          icon: const Icon(Icons.fact_check_outlined),
                          tooltip: 'مراجعة المرجع',
                          onPressed: () => review(item),
                        ),
                      ],
                    ),
                    onTap: () => showReferenceContent(item),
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
