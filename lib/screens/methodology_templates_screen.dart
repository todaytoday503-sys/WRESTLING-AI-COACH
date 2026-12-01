import 'dart:convert';
import 'package:flutter/material.dart';
import '../database/app_database.dart';

class MethodologyTemplatesScreen extends StatefulWidget {
  const MethodologyTemplatesScreen({super.key});
  @override
  State<MethodologyTemplatesScreen> createState() => _MethodologyTemplatesScreenState();
}

class _MethodologyTemplatesScreenState extends State<MethodologyTemplatesScreen> {
  List<Map<String, Object?>> items = <Map<String, Object?>>[];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final rows = await AppDatabase.instance.getMethodologyTemplates(includeArchived: true);
      if (!mounted) return;
      setState(() { items = rows; loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = e.toString(); loading = false; });
    }
  }

  String typeLabel(String value) {
    switch (value) {
      case 'program': return 'نموذج البرنامج ومراحله';
      case 'unit': return 'نموذج الوحدة التدريبية';
      case 'time_distribution': return 'نموذج التوزيع الزمني';
      default: return value;
    }
  }

  String statusLabel(String value) {
    switch (value) {
      case 'approved': return 'معتمد';
      case 'archived': return 'مؤرشف';
      default: return 'مسودة / قيد المراجعة';
    }
  }

  String? validateTemplate(String type, String raw) {
    dynamic decoded;
    try { decoded = jsonDecode(raw); } catch (e) { return 'صيغة JSON غير صحيحة: $e'; }
    if (decoded is! Map && decoded is! List) return 'المحتوى يجب أن يكون كائن JSON أو قائمة.';
    if (type == 'program') {
      if (decoded is! Map || decoded['phases'] is! List) return 'نموذج البرنامج يجب أن يحتوي phases.';
      final phases = (decoded['phases'] as List).whereType<Map>().toList();
      if (phases.isEmpty || phases.length != (decoded['phases'] as List).length) return 'أدخل مراحل صحيحة.';
      final weeklyFocus = decoded['weekly_focus'];
      if (weeklyFocus != null &&
          (weeklyFocus is! List || weeklyFocus.isEmpty ||
           weeklyFocus.any((item) => item is! String || item.trim().isEmpty))) {
        return 'weekly_focus يجب أن تكون قائمة غير فارغة من تركيزات أسبوعية نصية.';
      }
      var total = 0.0;
      for (final phase in phases) {
        final name = phase['name']?.toString().trim() ?? '';
        final value = double.tryParse('${phase['duration_percent']}');
        if (name.isEmpty || value == null || value <= 0) return 'كل مرحلة تحتاج اسمًا ونسبة موجبة.';
        total += value;
      }
      if ((total - 100).abs() > 0.5) return 'مجموع نسب المراحل يجب أن يساوي 100%.';
    }
    if (type == 'unit') {
      if (decoded is! Map) return 'نموذج الوحدة يجب أن يكون كائن JSON.';
      final data = Map<String, dynamic>.from(decoded);
      final textKeys = ['warmup_content','main_content','cooldown_content','warmup','main','cooldown'];
      final hasText = textKeys.any((key) => data[key] is String && data[key].toString().trim().isNotEmpty);
      final objectives = data['objectives'] ?? data['session_objectives'];
      final hasObjectives = objectives is List && objectives.isNotEmpty &&
          objectives.every((item) => item is String && item.trim().isNotEmpty);
      final blocks = data['main_blocks'];
      const allowedCategories = {'قدرات بدنية عامة','قدرات بدنية خاصة','تدريبات وظيفية','مهارات فنية','تدريبات تكتيكية','استشفاء ووقاية'};
      final validBlocks = blocks is List && blocks.isNotEmpty &&
          blocks.every((item) => item is Map &&
            allowedCategories.contains(item['category']) &&
            (item['purpose'] == null ||
              (item['purpose'] is String && item['purpose'].toString().trim().isNotEmpty)));
      if (!hasText && !hasObjectives && !validBlocks) {
        return 'أضف محتوى للإحماء أو الجزء الرئيسي أو التهدئة، أو أهدافًا للوحدات، أو main_blocks بتصنيفات صحيحة.';
      }
      if (blocks != null && !validBlocks) return 'تحقق من main_blocks: يجب أن يحتوي كل جزء على category من التصنيفات المعتمدة، وpurpose اختياري.';
      if (objectives != null && !hasObjectives) return 'قائمة objectives يجب أن تحتوي أهدافًا نصية غير فارغة.';
    }
    if (type == 'time_distribution') {
      if (decoded is! Map) return 'التوزيع الزمني يجب أن يكون كائن JSON.';
      final d = Map<String, dynamic>.from(decoded);
      final duration = int.tryParse('${d['duration_minutes']}');
      final w = int.tryParse('${d['warmup_minutes']}');
      final m = int.tryParse('${d['main_minutes']}');
      final c = int.tryParse('${d['cooldown_minutes']}');
      final exact = duration != null && duration > 0 && w != null && m != null && c != null && w > 0 && m > 0 && c > 0 && w + m + c == duration;
      final wp = double.tryParse('${d['warmup_percent']}');
      final mp = double.tryParse('${d['main_percent']}');
      final cp = double.tryParse('${d['cooldown_percent']}');
      final percentages = wp != null && mp != null && cp != null && wp > 0 && mp > 0 && cp > 0 && (wp + mp + cp - 100).abs() <= 0.5;
      if (!exact && !percentages) return 'أدخل أزمنة صحيحة مجموعها يساوي زمن الوحدة أو نسبًا مجموعها 100%.';
    }
    return null;
  }

  Future<void> addTemplate() async {
    final title = TextEditingController();
    final json = TextEditingController();
    final source = TextEditingController();
    String type = 'program';
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('إضافة نموذج منهجية تدريبية'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'نوع النموذج'),
                  items: const [
                    DropdownMenuItem(value: 'program', child: Text('برنامج ومراحل الإعداد')),
                    DropdownMenuItem(value: 'unit', child: Text('وحدة تدريبية')),
                    DropdownMenuItem(value: 'time_distribution', child: Text('توزيع زمن الوحدة')),
                  ],
                  onChanged: (v) => setDialog(() => type = v ?? type),
                ),
                TextField(controller: title, decoration: const InputDecoration(labelText: 'عنوان النموذج *')),
                TextField(
                  controller: json,
                  minLines: 6,
                  maxLines: 12,
                  decoration: const InputDecoration(
                    labelText: 'محتوى النموذج بصيغة JSON *',
                    hintText: '{"phases":[{"name":"اسم المرحلة","duration_percent":...}]}',
                    helperText: 'لن تُستخدم البيانات في التوليد إلا بعد مراجعة النموذج واعتماده.',
                  ),
                ),
                TextField(controller: source, maxLines: 2, decoration: const InputDecoration(labelText: 'المصدر والصفحات وملاحظات التوثيق')),
                const SizedBox(height: 8),
                const Text('نموذج البرنامج: phases تحتوي name و duration_percent ومجموع النسب 100. يمكن إضافة weekly_focus كقائمة نصية لتركيزات الأسابيع بالترتيب. نموذج التوزيع الزمني: warmup_percent و main_percent و cooldown_percent ومجموعها 100، أو أزمنة دقيقة مرتبطة بزمن وحدة محدد.', style: TextStyle(fontSize: 12)),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                try {
                  final validation = validateTemplate(type, json.text);
                  if (title.text.trim().isEmpty || validation != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(validation ?? 'اكتب عنوان النموذج.')),
                    );
                    return;
                  }
                  Navigator.pop(ctx, true);
                } catch (_) {}
              },
              child: const Text('حفظ للمراجعة'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      try {
        await AppDatabase.instance.addMethodologyTemplate(
          templateType: type,
          title: title.text.trim(),
          contentJson: json.text.trim(),
          sourceNotes: source.text.trim(),
        );
        await load();
        message('تم حفظ النموذج كمسودة؛ راجع بياناته ومصدره قبل الاعتماد.');
      } catch (e) {
        message('تعذر حفظ النموذج: $e');
      }
    }
    title.dispose();
    json.dispose();
    source.dispose();
  }

  Future<void> changeStatus(Map<String, Object?> item, String next) async {
    if (next == 'approved') {
      final type = item['template_type']?.toString() ?? '';
      final issue = validateTemplate(type, item['content_json']?.toString() ?? '');
      if (issue != null) {
        message('لا يمكن اعتماد النموذج: $issue');
        return;
      }
    }
    final reviewer = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(next == 'approved' ? 'اعتماد النموذج' : 'أرشفة النموذج'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(item['title']?.toString() ?? ''),
          if (next == 'approved')
            const Text('تأكد من مطابقة المحتوى للنموذج الأصلي ومراجعة المصدر والصفحات قبل الاعتماد.'),
          if (next == 'approved')
            TextField(controller: reviewer, decoration: const InputDecoration(labelText: 'اسم المدرب / المراجع *')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, next != 'approved' || reviewer.text.trim().isNotEmpty),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await AppDatabase.instance.updateMethodologyTemplateStatus(
          item['id'] as int,
          status: next,
          approvedBy: reviewer.text.trim(),
        );
        await load();
        message(next == 'approved' ? 'تم اعتماد النموذج' : 'تمت أرشفة النموذج');
      } catch (e) {
        message('تعذر تحديث النموذج: $e');
      }
    }
    reviewer.dispose();
  }

  void message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> showDetails(Map<String, Object?> item) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item['title']?.toString() ?? ''),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(typeLabel(item['template_type']?.toString() ?? '')),
              Text('الحالة: ${statusLabel(item['status']?.toString() ?? '')}'),
              if ((item['source_notes']?.toString() ?? '').isNotEmpty) Text('المصدر: ${item['source_notes']}'),
              const Divider(),
              SelectableText(item['content_json']?.toString() ?? ''),
            ]),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('نماذج المنهجية التدريبية')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: addTemplate,
      icon: const Icon(Icons.add),
      label: const Text('إضافة نموذج'),
    ),
    body: loading
      ? const Center(child: CircularProgressIndicator())
      : error != null
        ? Center(child: Text('تعذر تحميل النماذج: $error'))
        : items.isEmpty
          ? const Center(child: Text('لا توجد نماذج مسجلة. أضف نموذج البرنامج أو الوحدة أو التوزيع الزمني.'))
          : RefreshIndicator(
              onRefresh: load,
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
                itemCount: items.length,
                itemBuilder: (ctx, index) {
                  final item = items[index];
                  final status = item['status']?.toString() ?? 'draft';
                  return Card(
                    child: ListTile(
                      title: Text(item['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${typeLabel(item['template_type']?.toString() ?? '')} • ${statusLabel(status)}'),
                      onTap: () => showDetails(item),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) => changeStatus(item, value),
                        itemBuilder: (_) => [
                          if (status != 'approved') const PopupMenuItem(value: 'approved', child: Text('مراجعة واعتماد')),
                          if (status != 'archived') const PopupMenuItem(value: 'archived', child: Text('أرشفة')),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
  );
}
