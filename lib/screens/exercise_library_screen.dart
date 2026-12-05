import 'package:flutter/material.dart';
import '../database/app_database.dart';

class ExerciseLibraryScreen extends StatefulWidget {
  const ExerciseLibraryScreen({super.key});
  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  static const categories = ['قدرات بدنية عامة','قدرات بدنية خاصة','تدريبات وظيفية','مهارات فنية','تدريبات تكتيكية','استشفاء ووقاية'];
  String? category;
  String style = 'كلاهما';
  String ageGroup = 'كل الفئات';
  String reviewStatus = 'الكل';
  String search = '';
  late Future<List<Map<String, Object?>>> entries;

  @override
  void initState() { super.initState(); load(); }
  void load() { entries = AppDatabase.instance.getExerciseLibrary(category: category, wrestlingStyle: style, ageGroup: ageGroup, reviewStatus: reviewStatus, search: search); }
  void message(String s) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s))); }

  Future<void> addEntry() async {
    final name = TextEditingController();
    final desc = TextEditingController();
    final steps = TextEditingController();
    final targets = TextEditingController();
    final equipment = TextEditingController();
    final dosage = TextEditingController();
    final recommendedSets = TextEditingController();
    final recommendedReps = TextEditingController();
    final recommendedWork = TextEditingController();
    final recommendedRest = TextEditingController();
    String recommendedIntensity = 'اختر الشدة';
    final safety = TextEditingController();
    final situation = TextEditingController();
    final focus = TextEditingController();
    final errors = TextEditingController();
    final progression = TextEditingController();
    final regression = TextEditingController();
    final contraindications = TextEditingController();
    final source = TextEditingController();
    final author = TextEditingController();
    final year = TextEditingController();
    final page = TextEditingController();
    final url = TextEditingController();
    String cat = categories.first, ws = 'كلاهما', age = 'براعم وناشئون';
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('إضافة تدريب إلى المكتبة'),
        content: SizedBox(width: 500, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم التدريب *')),
          DropdownButtonFormField<String>(value: cat, isExpanded: true, decoration: const InputDecoration(labelText: 'التصنيف'), items: categories.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setDialog(() => cat = v ?? cat)),
          DropdownButtonFormField<String>(value: ws, decoration: const InputDecoration(labelText: 'أسلوب المصارعة'), items: const ['كلاهما','حرة','رومانية'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setDialog(() => ws = v ?? ws)),
          DropdownButtonFormField<String>(value: age, decoration: const InputDecoration(labelText: 'الفئة المستهدفة'), items: const ['براعم وناشئون','براعم','ناشئون'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setDialog(() => age = v ?? age)),
          TextField(controller: desc, maxLines: 2, decoration: const InputDecoration(labelText: 'وصف التدريب والغرض منه')),
          TextField(controller: steps, maxLines: 3, decoration: const InputDecoration(labelText: 'خطوات الأداء')),
          TextField(controller: targets, maxLines: 2, decoration: const InputDecoration(labelText: 'القدرات أو المهارات المستهدفة (اكتب اسم المهارة كما يظهر في بطاقة التقييم لربط صريح)')),
          TextField(controller: situation, maxLines: 2, decoration: const InputDecoration(labelText: 'الموقف المصارعي الذي يخدمه التدريب')),
          TextField(controller: focus, maxLines: 2, decoration: const InputDecoration(labelText: 'التركيز الفني / التكتيكي')),
          TextField(controller: errors, maxLines: 2, decoration: const InputDecoration(labelText: 'الأخطاء الشائعة أثناء الأداء')),
          TextField(controller: progression, maxLines: 2, decoration: const InputDecoration(labelText: 'التدرج / زيادة الصعوبة')),
          TextField(controller: regression, maxLines: 2, decoration: const InputDecoration(labelText: 'التبسيط / خفض الصعوبة')),
          TextField(controller: contraindications, maxLines: 2, decoration: const InputDecoration(labelText: 'موانع الاستخدام والقيود الخاصة')),
          TextField(controller: equipment, decoration: const InputDecoration(labelText: 'الأدوات المطلوبة')),
          TextField(controller: dosage, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات الجرعة / المرجع')),
          const Divider(),
          const Align(alignment: Alignment.centerRight, child: Text('الجرعة المقترحة التي ستنتقل تلقائيًا إلى الوحدات', style: TextStyle(fontWeight: FontWeight.bold))),
          TextField(controller: recommendedSets, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المجموعات المقترحة')),
          TextField(controller: recommendedReps, decoration: const InputDecoration(labelText: 'التكرارات / المسافة المقترحة')),
          Row(children: [
            Expanded(child: TextField(controller: recommendedWork, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'العمل لكل مجموعة (ث)'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: recommendedRest, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الراحة بين المجموعات (ث)'))),
          ]),
          DropdownButtonFormField<String>(
            value: recommendedIntensity,
            decoration: const InputDecoration(labelText: 'الشدة المقترحة'),
            items: const ['اختر الشدة','منخفضة','متوسطة','مرتفعة','قصوى'].map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(),
            onChanged: (v) => setDialog(() => recommendedIntensity = v ?? recommendedIntensity),
          ),
          const Text('اترك حقول الجرعة المقترحة كلها فارغة إذا لم يتوفر بروتوكول موثق؛ لا تدخل قيمًا تقديرية بلا مرجع.', style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
          TextField(controller: safety, maxLines: 2, decoration: const InputDecoration(labelText: 'احتياطات السلامة والقيود')),
          const Divider(),
          const Align(alignment: Alignment.centerRight, child: Text('بيانات المصدر العلمي', style: TextStyle(fontWeight: FontWeight.bold))),
          TextField(controller: source, decoration: const InputDecoration(labelText: 'عنوان المرجع')),
          TextField(controller: author, decoration: const InputDecoration(labelText: 'المؤلف / الجهة')),
          TextField(controller: year, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سنة النشر')),
          TextField(controller: page, decoration: const InputDecoration(labelText: 'رقم الصفحة / القسم')),
          TextField(controller: url, decoration: const InputDecoration(labelText: 'رابط المصدر')),
          const SizedBox(height: 8),
          const Text('سيحفظ التدريب كمسودة تحتاج إلى مراجعة، ولن يعتمد تلقائيًا.', style: TextStyle(color: Colors.deepOrange)),
        ]))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, name.text.trim().isNotEmpty), child: const Text('حفظ كمسودة')),
        ],
      )),
    );
    if (ok == true) {
      try {
        await AppDatabase.instance.addExerciseLibraryEntry(
          exerciseName: name.text, category: cat, description: desc.text,
          executionSteps: steps.text, targetCapacities: targets.text,
          wrestlingSituation: situation.text, technicalFocus: focus.text,
          commonErrors: errors.text, progression: progression.text,
          regression: regression.text, contraindications: contraindications.text,
          ageGroup: age, wrestlingStyle: ws, equipment: equipment.text,
          dosageNotes: dosage.text, safetyNotes: safety.text,
          recommendedSets: int.tryParse(recommendedSets.text.trim()),
          recommendedReps: recommendedReps.text.trim().isEmpty ? null : recommendedReps.text.trim(),
          recommendedWorkSeconds: int.tryParse(recommendedWork.text.trim()),
          recommendedRestSeconds: int.tryParse(recommendedRest.text.trim()),
          recommendedIntensity: recommendedIntensity == 'اختر الشدة' ? null : recommendedIntensity,
          sourceTitle: source.text, sourceAuthor: author.text,
          sourceYear: int.tryParse(year.text.trim()), sourcePage: page.text, sourceUrl: url.text,
        );
        if (mounted) setState(load);
        message('تم الحفظ كمسودة تحتاج إلى مراجعة');
      } catch (e) { message('تعذر الحفظ: ' + e.toString()); }
    }
    for (final c in [name,desc,steps,targets,equipment,dosage,recommendedSets,recommendedReps,recommendedWork,recommendedRest,safety,situation,focus,errors,progression,regression,contraindications,source,author,year,page,url]) { c.dispose(); }
  }


  Future<void> editEntry(Map<String, Object?> item) async {
    final id = item['id'] as int;
    final controllers = <String, TextEditingController>{
      'name': TextEditingController(text: item['exercise_name']?.toString() ?? ''),
      'description': TextEditingController(text: item['description']?.toString() ?? ''),
      'steps': TextEditingController(text: item['execution_steps']?.toString() ?? ''),
      'targets': TextEditingController(text: item['target_capacities']?.toString() ?? ''),
      'situation': TextEditingController(text: item['wrestling_situation']?.toString() ?? ''),
      'focus': TextEditingController(text: item['technical_focus']?.toString() ?? ''),
      'errors': TextEditingController(text: item['common_errors']?.toString() ?? ''),
      'progression': TextEditingController(text: item['progression']?.toString() ?? ''),
      'regression': TextEditingController(text: item['regression']?.toString() ?? ''),
      'contraindications': TextEditingController(text: item['contraindications']?.toString() ?? ''),
      'equipment': TextEditingController(text: item['equipment']?.toString() ?? ''),
      'dosage': TextEditingController(text: item['dosage_notes']?.toString() ?? ''),
      'recommendedSets': TextEditingController(text: item['recommended_sets']?.toString() ?? ''),
      'recommendedReps': TextEditingController(text: item['recommended_reps']?.toString() ?? ''),
      'recommendedWork': TextEditingController(text: item['recommended_work_seconds']?.toString() ?? ''),
      'recommendedRest': TextEditingController(text: item['recommended_rest_seconds']?.toString() ?? ''),
      'safety': TextEditingController(text: item['safety_notes']?.toString() ?? ''),
      'source': TextEditingController(text: item['source_title']?.toString() ?? ''),
      'author': TextEditingController(text: item['source_author']?.toString() ?? ''),
      'year': TextEditingController(text: item['source_year']?.toString() ?? ''),
      'page': TextEditingController(text: item['source_page']?.toString() ?? ''),
      'url': TextEditingController(text: item['source_url']?.toString() ?? ''),
    };
    String cat = item['category'] as String;
    String ws = item['wrestling_style'] as String? ?? 'كلاهما';
    String age = item['age_group'] as String? ?? 'براعم وناشئون';
    String recommendedIntensity = item['recommended_intensity']?.toString() ?? 'اختر الشدة';
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('تعديل بيانات التدريب'),
        content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: controllers['name'], decoration: const InputDecoration(labelText: 'اسم التدريب *')),
          DropdownButtonFormField<String>(value: cat, isExpanded: true, decoration: const InputDecoration(labelText: 'التصنيف'), items: categories.map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(), onChanged: (v) => setDialog(() => cat = v ?? cat)),
          DropdownButtonFormField<String>(value: ws, decoration: const InputDecoration(labelText: 'أسلوب المصارعة'), items: const ['كلاهما','حرة','رومانية'].map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(), onChanged: (v) => setDialog(() => ws = v ?? ws)),
          DropdownButtonFormField<String>(value: age, decoration: const InputDecoration(labelText: 'الفئة المستهدفة'), items: const ['براعم وناشئون','براعم','ناشئون'].map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(), onChanged: (v) => setDialog(() => age = v ?? age)),
          TextField(controller: controllers['description'], maxLines:2, decoration: const InputDecoration(labelText:'وصف التدريب')),
          TextField(controller: controllers['steps'], maxLines:3, decoration: const InputDecoration(labelText:'خطوات الأداء')),
          TextField(controller: controllers['targets'], maxLines:2, decoration: const InputDecoration(labelText:'القدرات / المهارات المستهدفة (اكتب اسم المهارة كما يظهر في بطاقة التقييم لربط صريح)')),
          TextField(controller: controllers['situation'], maxLines:2, decoration: const InputDecoration(labelText:'الموقف المصارعي')),
          TextField(controller: controllers['focus'], maxLines:2, decoration: const InputDecoration(labelText:'التركيز الفني / التكتيكي')),
          TextField(controller: controllers['errors'], maxLines:2, decoration: const InputDecoration(labelText:'الأخطاء الشائعة')),
          TextField(controller: controllers['progression'], maxLines:2, decoration: const InputDecoration(labelText:'التدرج')),
          TextField(controller: controllers['regression'], maxLines:2, decoration: const InputDecoration(labelText:'التبسيط')),
          TextField(controller: controllers['contraindications'], maxLines:2, decoration: const InputDecoration(labelText:'موانع الاستخدام والقيود')),
          TextField(controller: controllers['equipment'], decoration: const InputDecoration(labelText:'الأدوات')),
          TextField(controller: controllers['dosage'], maxLines:2, decoration: const InputDecoration(labelText:'ملاحظات الجرعة / المرجع')),
          const Divider(),
          const Align(alignment:Alignment.centerRight, child:Text('الجرعة المقترحة التي ستنتقل تلقائيًا إلى الوحدات', style:TextStyle(fontWeight:FontWeight.bold))),
          TextField(controller: controllers['recommendedSets'], keyboardType:TextInputType.number, decoration: const InputDecoration(labelText:'المجموعات المقترحة')),
          TextField(controller: controllers['recommendedReps'], decoration: const InputDecoration(labelText:'التكرارات / المسافة المقترحة')),
          Row(children:[
            Expanded(child:TextField(controller:controllers['recommendedWork'],keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'العمل لكل مجموعة (ث)'))),
            const SizedBox(width:8),
            Expanded(child:TextField(controller:controllers['recommendedRest'],keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'الراحة بين المجموعات (ث)'))),
          ]),
          DropdownButtonFormField<String>(
            value: recommendedIntensity,
            decoration: const InputDecoration(labelText:'الشدة المقترحة'),
            items: const ['اختر الشدة','منخفضة','متوسطة','مرتفعة','قصوى'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
            onChanged:(v)=>setDialog(()=>recommendedIntensity=v ?? recommendedIntensity),
          ),
          const Text('اترك حقول الجرعة المقترحة كلها فارغة إذا لم يتوفر بروتوكول موثق.',style:TextStyle(fontSize:12,color:Colors.blueGrey)),
          TextField(controller: controllers['safety'], maxLines:2, decoration: const InputDecoration(labelText:'احتياطات السلامة')),
          const Divider(),
          const Align(alignment:Alignment.centerRight, child:Text('بيانات المصدر العلمي', style:TextStyle(fontWeight:FontWeight.bold))),
          TextField(controller: controllers['source'], decoration: const InputDecoration(labelText:'عنوان المرجع')),
          TextField(controller: controllers['author'], decoration: const InputDecoration(labelText:'المؤلف / الجهة')),
          TextField(controller: controllers['year'], keyboardType:TextInputType.number, decoration: const InputDecoration(labelText:'سنة النشر')),
          TextField(controller: controllers['page'], decoration: const InputDecoration(labelText:'رقم الصفحة / القسم')),
          TextField(controller: controllers['url'], decoration: const InputDecoration(labelText:'رابط المصدر')),
          const Text('حفظ أي تعديل يعيد حالة التدريب إلى «يحتاج إلى مراجعة» حتى يعاد التحقق والاعتماد.', style:TextStyle(color:Colors.deepOrange)),
        ]))),
        actions: [
          TextButton(onPressed:()=>Navigator.pop(ctx,false), child:const Text('إلغاء')),
          FilledButton(onPressed:()=>Navigator.pop(ctx,controllers['name']!.text.trim().isNotEmpty), child:const Text('حفظ التعديلات')),
        ],
      )),
    );
    if (ok == true) {
      try {
        String value(String key) => controllers[key]!.text.trim();
        await AppDatabase.instance.updateExerciseLibraryEntry(id,
          exerciseName:value('name'), category:cat,
          description:value('description'), executionSteps:value('steps'),
          targetCapacities:value('targets'), wrestlingSituation:value('situation'),
          technicalFocus:value('focus'), commonErrors:value('errors'),
          progression:value('progression'), regression:value('regression'),
          contraindications:value('contraindications'), ageGroup:age, wrestlingStyle:ws,
          equipment:value('equipment'), dosageNotes:value('dosage'), safetyNotes:value('safety'),
           recommendedSets:int.tryParse(value('recommendedSets')),
           recommendedReps:value('recommendedReps').isEmpty ? null : value('recommendedReps'),
           recommendedWorkSeconds:int.tryParse(value('recommendedWork')),
           recommendedRestSeconds:int.tryParse(value('recommendedRest')),
           recommendedIntensity:recommendedIntensity == 'اختر الشدة' ? null : recommendedIntensity,
          sourceTitle:value('source'), sourceAuthor:value('author'),
          sourceYear:int.tryParse(value('year')), sourcePage:value('page'), sourceUrl:value('url'),
        );
        if (mounted) setState(load);
        message('تم تعديل التدريب وإعادته للمراجعة قبل الاعتماد');
      } catch (e) { message('تعذر تعديل التدريب: $e'); }
    }
    for (final c in controllers.values) { c.dispose(); }
  }

  Future<void> manageKnowledgeLinks(Map<String, Object?> item) async {
    final exerciseId = item['id'] as int;
    if (item['review_status'] != 'coach_approved') {
      message('اعتمد التدريب من المدرب أولاً قبل ربطه بالقواعد العلمية');
      return;
    }
    final rules = await AppDatabase.instance.getKnowledgeRules(reviewStatus: 'approved');
    if (!mounted) return;
    if (rules.isEmpty) { message('لا توجد قواعد علمية معتمدة يمكن ربطها حاليًا'); return; }
    final existing = await AppDatabase.instance.getExerciseKnowledgeLinks(exerciseId);
    if (!mounted) return;
    final linkedIds = existing.map((r) => r['rule_id'] as int).toSet();
    final selected = <int>{};
    final note = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('ربط قواعد علمية بالتدريب'),
        content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            const Text('تظهر هنا القواعد المعتمدة فقط. اختر القواعد التي تدعم هذا التدريب تحديدًا.'),
            ...rules.where((r) => !linkedIds.contains(r['id'] as int)).map((r) {
              final id = r['id'] as int;
              return CheckboxListTile(
                value: selected.contains(id),
                title: Text(r['title']?.toString() ?? ''),
                subtitle: Text(r['domain'].toString() + ' • ' + r['age_group'].toString() + ' • ' + r['wrestling_style'].toString()),
                onChanged: (v) => setDialog(() { if (v == true) { selected.add(id); } else { selected.remove(id); } }),
                controlAffinity: ListTileControlAffinity.leading,
              );
            }),
            TextField(controller: note, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظة المدرب حول الصلة بين القاعدة والتدريب')),
          ],
        ))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: selected.isEmpty ? null : () => Navigator.pop(ctx, true), child: const Text('حفظ الربط')),
        ],
      )),
    );
    if (ok == true) {
      int added = 0;
      for (final ruleId in selected) {
        await AppDatabase.instance.linkApprovedKnowledgeRuleToExercise(
          exerciseId: exerciseId, ruleId: ruleId, coachNote: note.text,
        );
        added++;
      }
      if (mounted) setState(load);
      message('تم ربط ' + added.toString() + ' قاعدة علمية بالتدريب');
    }
    note.dispose();
  }

  Widget knowledgeLinks(Map<String, Object?> item) {
    final id = item['id'] as int;
    return FutureBuilder<List<Map<String, Object?>>>(
      future: AppDatabase.instance.getExerciseKnowledgeLinks(id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
        }
        if (snapshot.hasError) return Text('تعذر تحميل الروابط العلمية: ' + snapshot.error.toString());
        final links = snapshot.data ?? [];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Divider(),
          const Text('القواعد العلمية المرتبطة', style: TextStyle(fontWeight: FontWeight.bold)),
          if (links.isEmpty)
            const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('لا توجد قواعد علمية معتمدة مرتبطة بهذا التدريب.')),
          ...links.map((rule) => Card(child: ListTile(
            dense: true,
            leading: const Icon(Icons.menu_book_outlined),
            title: Text(rule['title']?.toString() ?? ''),
            subtitle: Text(rule['domain'].toString() + ' • ' + rule['evidence_level'].toString() +
              '\nشروط التطبيق: ' + (rule['application_conditions']?.toString() ?? '') +
              '\nالتحذيرات: ' + (rule['cautions']?.toString() ?? '') +
              '\nالمصدر: ' + (rule['reference_title']?.toString() ?? 'غير مسجل') +
              ' — ' + (rule['reference_authors']?.toString() ?? '') +
              ' (' + (rule['reference_year']?.toString() ?? 'د.ت') + ')' +
              '\nالصفحة / الفصل: ' + (rule['source_page']?.toString() ?? 'غير محدد') +
              '\nملاحظة المدرب: ' + (rule['coach_note']?.toString() ?? '')),
            isThreeLine: true,
            trailing: IconButton(
              tooltip: 'إلغاء الربط',
              icon: const Icon(Icons.link_off),
              onPressed: () async {
                final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
                  title: const Text('إلغاء الربط العلمي'),
                  content: const Text('سيتم إلغاء ارتباط القاعدة بالتدريب دون حذف القاعدة أو المرجع.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إبقاء')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إلغاء الربط')),
                  ],
                ));
                if (yes == true) {
                  await AppDatabase.instance.unlinkKnowledgeRuleFromExercise(rule['link_id'] as int);
                  if (mounted) setState(load);
                }
              },
            ),
          ))),
          Align(alignment: Alignment.centerRight, child: TextButton.icon(
            onPressed: () => manageKnowledgeLinks(item),
            icon: const Icon(Icons.add_link), label: const Text('إضافة / إدارة القواعد العلمية'),
          )),
        ]);
      },
    );
  }

  String evidenceText(String? value) {
    switch (value) {
      case 'source_extracted': return 'مستخرج من بروتوكول منشور';
      case 'evidence_informed_coach_adaptation': return 'تكييف تدريبي مستند إلى مبادئ بحثية';
      case 'coach_adaptation': return 'تدريب مقترح/تكييف مدرب';
      default: return 'مستوى الدليل غير محدد';
    }
  }

  String statusText(String? s) {
    if (s == 'source_verified') return 'تم التحقق من المصدر';
    if (s == 'coach_approved') return 'اعتماد المدرب';
    return 'يحتاج إلى مراجعة';
  }

  Future<void> review(Map<String, Object?> item) async {
    String selected = item['review_status'] as String? ?? 'needs_review';
    final reviewer = TextEditingController();
    final notes = TextEditingController(text: item['coach_notes']?.toString() ?? '');
    final result = await showDialog<String>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: Text(item['exercise_name'] as String),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('لا تختر «تم التحقق من المصدر» إلا بعد مراجعة المرجع وبياناته. ويُسجل اسم المراجع وتاريخ كل انتقال في حالة الاعتماد.'),
          TextField(controller: reviewer, onChanged: (_) => setDialog(() {}), decoration: const InputDecoration(labelText: 'اسم المراجع / المدرب *')),
          DropdownButtonFormField<String>(value: selected, decoration: const InputDecoration(labelText: 'حالة المراجعة'), items: const [
            DropdownMenuItem(value: 'needs_review', child: Text('يحتاج إلى مراجعة')),
            DropdownMenuItem(value: 'source_verified', child: Text('تم التحقق من المصدر')),
            DropdownMenuItem(value: 'coach_approved', child: Text('اعتماد المدرب')),
          ], onChanged: (v) => setDialog(() => selected = v ?? selected)),
          TextField(controller: notes, maxLines: 3, decoration: const InputDecoration(labelText: 'ملاحظات المراجع')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: reviewer.text.trim().isEmpty ? null : () => Navigator.pop(ctx, selected),
            child: const Text('حفظ المراجعة'),
          ),
        ],
      )),
    );
    if (result != null) {
      try {
        await AppDatabase.instance.updateExerciseReviewStatus(
          item['id'] as int, reviewStatus: result,
          reviewerName: reviewer.text, coachNotes: notes.text,
        );
        if (mounted) setState(load);
      } catch (e) { message('تعذر تحديث حالة المراجعة: $e'); }
    }
    reviewer.dispose();
    notes.dispose();
  }

  Widget reviewHistory(Map<String, Object?> item) {
    final id = item['id'] as int;
    return FutureBuilder<List<Map<String, Object?>>>(
      future: AppDatabase.instance.getExerciseReviewHistory(id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
        }
        if (snapshot.hasError) return Text('تعذر تحميل سجل المراجعة: ${snapshot.error}');
        final rows = snapshot.data ?? [];
        return ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('سجل مراجعة واعتماد التدريب'),
          subtitle: Text('عدد عمليات المراجعة: ${rows.length}'),
          children: rows.isEmpty ? [
            const ListTile(dense: true, title: Text('لا توجد عمليات مراجعة مسجلة بعد.')),
          ] : rows.map((row) {
            final date = DateTime.tryParse(row['reviewed_at']?.toString() ?? '');
            final dateText = date == null ? (row['reviewed_at']?.toString() ?? '') : date.toLocal().toString();
            return ListTile(
              dense: true,
              leading: const Icon(Icons.history),
              title: Text('${statusText(row['previous_status']?.toString())} ← ${statusText(row['new_status']?.toString())}'),
              subtitle: Text('المراجع: ${row['reviewer_name']}\nالتاريخ: $dateText\nالمصدر وقت المراجعة: ${row['source_title'] ?? 'غير مسجل'} — ${row['source_author'] ?? ''} (${row['source_year'] ?? 'د.ت'})\nالصفحة / القسم: ${row['source_page'] ?? 'غير محدد'}\nالملاحظات: ${row['coach_notes'] ?? ''}'),
              isThreeLine: true,
            );
          }).toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('مكتبة التدريبات')),
    floatingActionButton: FloatingActionButton.extended(onPressed: addEntry, icon: const Icon(Icons.add), label: const Text('إضافة تدريب')),
    body: Column(children: [
      Padding(padding: const EdgeInsets.all(12), child: Column(children: [
        TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'بحث في المكتبة'), onChanged: (v) => setState(() { search = v; load(); })),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: DropdownButtonFormField<String?>(value: category, isExpanded: true, decoration: const InputDecoration(labelText: 'التصنيف'), items: [const DropdownMenuItem<String?>(value: null, child: Text('كل التصنيفات')), ...categories.map((v) => DropdownMenuItem<String?>(value: v, child: Text(v)))], onChanged: (v) => setState(() { category = v; load(); }))),
          const SizedBox(width: 8),
          Expanded(child: DropdownButtonFormField<String>(value: style, decoration: const InputDecoration(labelText: 'الأسلوب'), items: const ['كلاهما','حرة','رومانية'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() { style = v ?? 'كلاهما'; load(); }))),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: DropdownButtonFormField<String>(value: ageGroup, isExpanded: true, decoration: const InputDecoration(labelText: 'الفئة العمرية'), items: const ['كل الفئات','براعم وناشئون','براعم','ناشئون'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() { ageGroup = v ?? 'كل الفئات'; load(); }))),
          const SizedBox(width: 8),
          Expanded(child: DropdownButtonFormField<String>(value: reviewStatus, isExpanded: true, decoration: const InputDecoration(labelText: 'حالة الاعتماد'), items: const ['الكل','يحتاج إلى مراجعة','تم التحقق من المصدر','اعتماد المدرب'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() { reviewStatus = v ?? 'الكل'; load(); }))),
        ]),
      ])),
      const Padding(padding: EdgeInsets.symmetric(horizontal: 14, vertical: 4), child: Text('تضم المكتبة بروتوكولات مستخرجة من دراسات وتكييفات تدريبية موضحة بمستوى دليلها. الجرعة غير المنشورة لا تُنسب إلى المرجع، ويحدد المدرب ملاءمتها.', style: TextStyle(color: Colors.blueGrey))),
      Expanded(child: FutureBuilder<List<Map<String, Object?>>>(future: entries, builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('تعذر تحميل المكتبة: ' + snap.error.toString()));
        final rows = snap.data ?? [];
        if (rows.isEmpty) return const Center(child: Text('المكتبة فارغة حاليًا. ستضاف التدريبات بعد التحقق من مصادرها.'));
        return ListView.builder(padding: const EdgeInsets.fromLTRB(12,4,12,90), itemCount: rows.length, itemBuilder: (context, i) {
          final e = rows[i];
          return Card(child: ExpansionTile(
            leading: const Icon(Icons.fitness_center),
            title: Text(e['exercise_name'] as String, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text((e['category'] as String) + ' • ' + (e['wrestling_style'] as String) + ' • ' + evidenceText(e['evidence_class']?.toString()) + ' • ' + statusText(e['review_status'] as String?)),
            childrenPadding: const EdgeInsets.fromLTRB(14,0,14,12),
            children: [
              if ((e['description'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text(e['description'] as String)),
              if ((e['evidence_note'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('حدود الدليل: ' + (e['evidence_note'] as String))),
              if ((e['dosage_notes'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('الجرعة: ' + (e['dosage_notes'] as String))),
              if ((e['target_capacities'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('المستهدف: ' + (e['target_capacities'] as String))),
              if ((e['wrestling_situation'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('الموقف المصارعي: ' + (e['wrestling_situation'] as String))),
              if ((e['technical_focus'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('التركيز الفني: ' + (e['technical_focus'] as String))),
              if ((e['common_errors'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('الأخطاء الشائعة: ' + (e['common_errors'] as String))),
              if ((e['progression'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('التدرج: ' + (e['progression'] as String))),
              if ((e['regression'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('التبسيط: ' + (e['regression'] as String))),
              if ((e['contraindications'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('القيود: ' + (e['contraindications'] as String))),
              if ((e['equipment'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('الأدوات: ' + (e['equipment'] as String))),
              if ((e['safety_notes'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('السلامة: ' + (e['safety_notes'] as String))),
              if ((e['source_title'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('المصدر: ' + (e['source_title'] as String) + ' ' + (e['source_author'] ?? '').toString() + ' ' + (e['source_year'] ?? '').toString())),
              reviewHistory(e),
              knowledgeLinks(e),
              Row(children: [
                TextButton.icon(onPressed: () => editEntry(e), icon: const Icon(Icons.edit_outlined), label: const Text('تعديل')),
                TextButton.icon(onPressed: () => review(e), icon: const Icon(Icons.fact_check), label: const Text('مراجعة / اعتماد')),
                const Spacer(),
                IconButton(onPressed: () async {
                  final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('حذف التدريب'), content: const Text('هل تريد حذف هذا المدخل؟'), actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
                  ]));
                  if (yes == true) {
                    try {
                      await AppDatabase.instance.deleteExerciseLibraryEntry(e['id'] as int);
                      if (mounted) setState(load);
                      message('تم حذف التدريب');
                    } catch (err) { message(err.toString().replaceFirst('Bad state: ', '')); }
                  }
                }, icon: const Icon(Icons.delete_outline, color: Colors.red)),
              ]),
            ],
          ));
        });
      })),
    ]),
  );
}
