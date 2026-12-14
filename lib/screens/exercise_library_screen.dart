import 'dart:convert';

import 'package:flutter/material.dart';
import '../database/app_database.dart';
import 'generated_exercise_draft_review_screen.dart';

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
  String doseEvidenceFilter = 'الكل';
  String evidenceAgeFilter = 'الكل';
  String evidenceSexFilter = 'الكل';
  String evidenceStyleFilter = 'الكل';
  String evidenceLevelFilter = 'الكل';
  String search = '';
  late Future<List<Map<String, Object?>>> entries;

  @override
  void initState() { super.initState(); load(); }
  void load() { entries = AppDatabase.instance.getExerciseLibrary(category: category, wrestlingStyle: style, ageGroup: ageGroup, reviewStatus: reviewStatus, doseEvidenceClass: doseEvidenceFilter == 'الكل' ? null : doseEvidenceFilter, search: search); }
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
    final doseNote = TextEditingController();
    final doseSource = TextEditingController();
    final doseAuthor = TextEditingController();
    final doseYear = TextEditingController();
    final dosePage = TextEditingController();
    final doseUrl = TextEditingController();
    final dosePopulation = TextEditingController();
    final doseContext = TextEditingController();
    String doseEvidenceClass = 'not_established';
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
          ExpansionTile(
            initiallyExpanded: false,
            leading: const Icon(Icons.sports_martial_arts),
            title: const Text('التفاصيل الفنية والأمان'),
            subtitle: const Text('خطوات الأداء والمهارة والأخطاء والسلامة'),
            children: [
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
          ExpansionTile(
            initiallyExpanded: false,
            leading: const Icon(Icons.timer_outlined),
            title: const Text('الجرعة المقترحة ودليلها'),
            subtitle: const Text('اتركها دون تحديد إذا لم يتوفر دليل مناسب'),
            children: [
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
          const Divider(),
          const Align(alignment: Alignment.centerRight, child: Text('دليل الجرعة (منفصل عن دليل التدريب)', style: TextStyle(fontWeight: FontWeight.bold))),
          DropdownButtonFormField<String>(
            value: doseEvidenceClass,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'تصنيف دليل الجرعة'),
            items: const [
              DropdownMenuItem(value: 'not_established', child: Text('لا توجد جرعة مثبتة / غير محددة')),
              DropdownMenuItem(value: 'direct_protocol', child: Text('موثقة مباشرة ببروتوكول منشور')),
              DropdownMenuItem(value: 'evidence_inferred', child: Text('مستنبطة علميًا')),
              DropdownMenuItem(value: 'experimental_proposed', child: Text('تجريبية مقترحة')),
            ],
            onChanged: (v) => setDialog(() => doseEvidenceClass = v ?? doseEvidenceClass),
          ),
          TextField(controller: doseNote, maxLines: 2, decoration: const InputDecoration(labelText: 'أساس الجرعة وحدود الدليل * عند اختيار مستنبطة/تجريبية')),
          TextField(controller: doseSource, decoration: const InputDecoration(labelText: 'مرجع الجرعة: عنوان المصدر')),
          TextField(controller: doseAuthor, decoration: const InputDecoration(labelText: 'مؤلف مرجع الجرعة')),
          TextField(controller: doseYear, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سنة مرجع الجرعة')),
          TextField(controller: dosePage, decoration: const InputDecoration(labelText: 'صفحة / موضع بروتوكول الجرعة')),
          TextField(controller: doseUrl, decoration: const InputDecoration(labelText: 'رابط مرجع الجرعة')),
          TextField(controller: dosePopulation, decoration: const InputDecoration(labelText: 'العينة / الفئة في البروتوكول')),
          TextField(controller: doseContext, maxLines: 2, decoration: const InputDecoration(labelText: 'سياق البروتوكول: التدريب والهدف وطريقة التنفيذ')),
          const Text('لا يُقبل تصنيف «موثقة مباشرة» دون بيانات البروتوكول والعينة والصفحة. لا تُستنتج الجرعة من مجرد وجود مرجع للتدريب.', style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
          TextField(controller: safety, maxLines: 2, decoration: const InputDecoration(labelText: 'احتياطات السلامة والقيود')),
            ],
          ),
            ],
          ),
          ExpansionTile(
            initiallyExpanded: false,
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('بيانات المرجع العلمي'),
            subtitle: const Text('المصدر والباحث والسنة والصفحة أو الرابط'),
            children: [
          const Align(alignment: Alignment.centerRight, child: Text('بيانات المصدر العلمي', style: TextStyle(fontWeight: FontWeight.bold))),
          TextField(controller: source, decoration: const InputDecoration(labelText: 'عنوان المرجع')),
          TextField(controller: author, decoration: const InputDecoration(labelText: 'المؤلف / الجهة')),
          TextField(controller: year, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سنة النشر')),
          TextField(controller: page, decoration: const InputDecoration(labelText: 'رقم الصفحة / القسم')),
          TextField(controller: url, decoration: const InputDecoration(labelText: 'رابط المصدر')),
            ],
          ),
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
          doseEvidenceClass: doseEvidenceClass,
          doseEvidenceNote: doseNote.text.trim().isEmpty ? null : doseNote.text.trim(),
          doseSourceTitle: doseSource.text.trim().isEmpty ? null : doseSource.text.trim(),
          doseSourceAuthor: doseAuthor.text.trim().isEmpty ? null : doseAuthor.text.trim(),
          doseSourceYear: int.tryParse(doseYear.text.trim()),
          doseSourcePage: dosePage.text.trim().isEmpty ? null : dosePage.text.trim(),
          doseSourceUrl: doseUrl.text.trim().isEmpty ? null : doseUrl.text.trim(),
          doseProtocolPopulation: dosePopulation.text.trim().isEmpty ? null : dosePopulation.text.trim(),
          doseProtocolContext: doseContext.text.trim().isEmpty ? null : doseContext.text.trim(),
        );
        if (mounted) setState(load);
        message('تم الحفظ كمسودة تحتاج إلى مراجعة');
      } catch (e) { message('تعذر الحفظ: ' + e.toString()); }
    }
    for (final c in [name,desc,steps,targets,equipment,dosage,recommendedSets,recommendedReps,recommendedWork,recommendedRest,safety,situation,focus,errors,progression,regression,contraindications,source,author,year,page,url,doseNote,doseSource,doseAuthor,doseYear,dosePage,doseUrl,dosePopulation,doseContext]) { c.dispose(); }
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
      'doseNote': TextEditingController(text: item['dose_evidence_note']?.toString() ?? ''),
      'doseSource': TextEditingController(text: item['dose_source_title']?.toString() ?? ''),
      'doseAuthor': TextEditingController(text: item['dose_source_author']?.toString() ?? ''),
      'doseYear': TextEditingController(text: item['dose_source_year']?.toString() ?? ''),
      'dosePage': TextEditingController(text: item['dose_source_page']?.toString() ?? ''),
      'doseUrl': TextEditingController(text: item['dose_source_url']?.toString() ?? ''),
      'dosePopulation': TextEditingController(text: item['dose_protocol_population']?.toString() ?? ''),
      'doseContext': TextEditingController(text: item['dose_protocol_context']?.toString() ?? ''),
    };
    String cat = item['category'] as String;
    String ws = item['wrestling_style'] as String? ?? 'كلاهما';
    String? age = ['براعم وناشئون', 'براعم', 'ناشئون'].contains(item['age_group']) ? item['age_group'] as String : null;
    String recommendedIntensity = item['recommended_intensity']?.toString() ?? 'اختر الشدة';
    String doseEvidenceClass = item['dose_evidence_class']?.toString() ?? 'not_established';
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('تعديل بيانات التدريب'),
        content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: controllers['name'], decoration: const InputDecoration(labelText: 'اسم التدريب *')),
          DropdownButtonFormField<String>(value: cat, isExpanded: true, decoration: const InputDecoration(labelText: 'التصنيف'), items: categories.map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(), onChanged: (v) => setDialog(() => cat = v ?? cat)),
          DropdownButtonFormField<String>(value: ws, decoration: const InputDecoration(labelText: 'أسلوب المصارعة'), items: const ['كلاهما','حرة','رومانية'].map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(), onChanged: (v) => setDialog(() => ws = v ?? ws)),
          DropdownButtonFormField<String?>(value: age, decoration: const InputDecoration(labelText: 'الفئة المستهدفة'), items: const [DropdownMenuItem<String?>(value: null, child: Text('اختر الفئة العمرية')), DropdownMenuItem<String?>(value: 'براعم وناشئون', child: Text('براعم وناشئون')), DropdownMenuItem<String?>(value: 'براعم', child: Text('براعم')), DropdownMenuItem<String?>(value: 'ناشئون', child: Text('ناشئون'))], onChanged: (v) => setDialog(() => age = v)),
          if (age == null) const Text('هذا السجل يحمل تصنيفًا قديمًا أو غير معروف. اختر براعم أو ناشئين أو كليهما قبل الحفظ؛ لن نعيد تصنيفه تلقائيًا.', style: TextStyle(color: Colors.deepOrange)),
          TextField(controller: controllers['description'], maxLines:2, decoration: const InputDecoration(labelText:'وصف التدريب')),
          ExpansionTile(
            initiallyExpanded: false,
            leading: const Icon(Icons.sports_martial_arts),
            title: const Text('التفاصيل الفنية والأمان'),
            subtitle: const Text('خطوات الأداء والمهارة والأخطاء والسلامة'),
            children: [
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
          ExpansionTile(
            initiallyExpanded: false,
            leading: const Icon(Icons.timer_outlined),
            title: const Text('الجرعة المقترحة ودليلها'),
            subtitle: const Text('اتركها دون تحديد إذا لم يتوفر دليل مناسب'),
            children: [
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
          const Divider(),
          const Align(alignment:Alignment.centerRight, child:Text('دليل الجرعة (منفصل عن دليل التدريب)',style:TextStyle(fontWeight:FontWeight.bold))),
          DropdownButtonFormField<String>(
            value: doseEvidenceClass,
            isExpanded: true,
            decoration: const InputDecoration(labelText:'تصنيف دليل الجرعة'),
            items: const [
              DropdownMenuItem(value:'not_established',child:Text('لا توجد جرعة مثبتة / غير محددة')),
              DropdownMenuItem(value:'direct_protocol',child:Text('موثقة مباشرة ببروتوكول منشور')),
              DropdownMenuItem(value:'evidence_inferred',child:Text('مستنبطة علميًا')),
              DropdownMenuItem(value:'experimental_proposed',child:Text('تجريبية مقترحة')),
            ],
            onChanged:(v)=>setDialog(()=>doseEvidenceClass=v ?? doseEvidenceClass),
          ),
          TextField(controller:controllers['doseNote'],maxLines:2,decoration:const InputDecoration(labelText:'أساس الجرعة وحدود الدليل')),
          TextField(controller:controllers['doseSource'],decoration:const InputDecoration(labelText:'مرجع الجرعة: عنوان المصدر')),
          TextField(controller:controllers['doseAuthor'],decoration:const InputDecoration(labelText:'مؤلف مرجع الجرعة')),
          TextField(controller:controllers['doseYear'],keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'سنة مرجع الجرعة')),
          TextField(controller:controllers['dosePage'],decoration:const InputDecoration(labelText:'صفحة / موضع بروتوكول الجرعة')),
          TextField(controller:controllers['doseUrl'],decoration:const InputDecoration(labelText:'رابط مرجع الجرعة')),
          TextField(controller:controllers['dosePopulation'],decoration:const InputDecoration(labelText:'العينة / الفئة في البروتوكول')),
          TextField(controller:controllers['doseContext'],maxLines:2,decoration:const InputDecoration(labelText:'سياق البروتوكول: التدريب والهدف وطريقة التنفيذ')),
          const Text('لا يُقبل تصنيف «موثقة مباشرة» دون بيانات البروتوكول والعينة والصفحة.',style:TextStyle(fontSize:12,color:Colors.blueGrey)),
          TextField(controller: controllers['safety'], maxLines:2, decoration: const InputDecoration(labelText:'احتياطات السلامة')),
            ],
          ),
            ],
          ),
          ExpansionTile(
            initiallyExpanded: false,
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('بيانات المرجع العلمي'),
            subtitle: const Text('المصدر والباحث والسنة والصفحة أو الرابط'),
            children: [
          const Align(alignment:Alignment.centerRight, child:Text('بيانات المصدر العلمي', style:TextStyle(fontWeight:FontWeight.bold))),
          TextField(controller: controllers['source'], decoration: const InputDecoration(labelText:'عنوان المرجع')),
          TextField(controller: controllers['author'], decoration: const InputDecoration(labelText:'المؤلف / الجهة')),
          TextField(controller: controllers['year'], keyboardType:TextInputType.number, decoration: const InputDecoration(labelText:'سنة النشر')),
          TextField(controller: controllers['page'], decoration: const InputDecoration(labelText:'رقم الصفحة / القسم')),
          TextField(controller: controllers['url'], decoration: const InputDecoration(labelText:'رابط المصدر')),
            ],
          ),
          const Text('حفظ أي تعديل يعيد حالة التدريب إلى «يحتاج إلى مراجعة» حتى يعاد التحقق والاعتماد.', style:TextStyle(color:Colors.deepOrange)),
        ]))),
        actions: [
          TextButton(onPressed:()=>Navigator.pop(ctx,false), child:const Text('إلغاء')),
          FilledButton(onPressed:()=>Navigator.pop(ctx,controllers['name']!.text.trim().isNotEmpty && age != null), child:const Text('حفظ التعديلات')),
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
          contraindications:value('contraindications'), ageGroup:age!, wrestlingStyle:ws,
          equipment:value('equipment'), dosageNotes:value('dosage'), safetyNotes:value('safety'),
           recommendedSets:int.tryParse(value('recommendedSets')),
           recommendedReps:value('recommendedReps').isEmpty ? null : value('recommendedReps'),
           recommendedWorkSeconds:int.tryParse(value('recommendedWork')),
           recommendedRestSeconds:int.tryParse(value('recommendedRest')),
           recommendedIntensity:recommendedIntensity == 'اختر الشدة' ? null : recommendedIntensity,
          sourceTitle:value('source'), sourceAuthor:value('author'),
          sourceYear:int.tryParse(value('year')), sourcePage:value('page'), sourceUrl:value('url'),
          doseEvidenceClass:doseEvidenceClass,
          doseEvidenceNote:value('doseNote').isEmpty ? null : value('doseNote'),
          doseSourceTitle:value('doseSource').isEmpty ? null : value('doseSource'),
          doseSourceAuthor:value('doseAuthor').isEmpty ? null : value('doseAuthor'),
          doseSourceYear:int.tryParse(value('doseYear')),
          doseSourcePage:value('dosePage').isEmpty ? null : value('dosePage'),
          doseSourceUrl:value('doseUrl').isEmpty ? null : value('doseUrl'),
          doseProtocolPopulation:value('dosePopulation').isEmpty ? null : value('dosePopulation'),
          doseProtocolContext:value('doseContext').isEmpty ? null : value('doseContext'),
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

  String doseEvidenceText(String? value) {
    switch (value) {
      case 'direct_protocol': return 'موثقة مباشرة ببروتوكول منشور';
      case 'evidence_inferred':
      case 'scientifically_inferred': return 'مستنبطة علميًا وليست بروتوكولًا مباشرًا';
      case 'experimental_proposed': return 'تجريبية مقترحة وتحتاج تحققًا';
      default: return 'غير مثبتة / لا توجد جرعة موثقة';
    }
  }

  String statusText(String? s) {
    if (s == 'source_verified') return 'تم التحقق من المصدر';
    if (s == 'coach_approved') return 'راجع المدرب هذا التدريب';
    return 'المراجعة اليدوية اختيارية؛ التوليد يخضع لضوابط الفئة والسلامة';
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

  List<String> _decodeEvidenceFieldList(Object? raw) {
    if (raw == null || raw.toString().trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw.toString());
      if (decoded is List) return decoded.map((value) => value.toString()).toList();
    } catch (_) {}
    return const [];
  }

  String _evidenceFieldLabel(String field) {
    const labels = <String, String>{
      'age_min': 'الحد الأدنى للعمر', 'age_max': 'الحد الأقصى للعمر',
      'sample_size': 'حجم العينة', 'sets': 'المجموعات', 'reps': 'التكرارات',
      'work_seconds': 'زمن العمل', 'rest_between_reps_seconds': 'الراحة بين التكرارات',
      'rest_between_sets_seconds': 'الراحة بين المجموعات',
      'frequency_per_week': 'عدد المرات أسبوعيًا', 'intervention_weeks': 'مدة التدخل',
      'session_duration_seconds': 'زمن الوحدة', 'intensity_value': 'قيمة الشدة',
      'intensity_unit': 'وحدة الشدة', 'intensity_method': 'طريقة تحديد الشدة',
      'external_load': 'الحمل الخارجي', 'progression_description': 'التدرج',
      'exercise_execution_note': 'وصف التنفيذ', 'exercise_allocation_by_session': 'توزيع التدريب على الوحدات',
      'training_age_years_min': 'أقل عمر تدريبي', 'training_age_years_max': 'أكبر عمر تدريبي',
      'sex': 'الجنس', 'wrestling_style': 'أسلوب المصارعة', 'training_level': 'المستوى التدريبي',
      'sets_protocol_text': 'وصف المجموعات', 'rest_protocol_text': 'وصف الراحة',
    };
    return labels[field] ?? field.replaceAll('_', ' ');
  }

  String _formatEvidenceValue(Object? value) {
    if (value == null) return 'غير محدد';
    if (value is List) return value.map(_formatEvidenceValue).join('، ');
    if (value is Map) {
      return value.entries.map((entry) =>
        '${_evidenceFieldLabel(entry.key.toString())}: ${_formatEvidenceValue(entry.value)}'
      ).join('؛ ');
    }
    return value.toString();
  }

  String _applicabilityLabel(String key) {
    const labels = <String, String>{
      'wac_age_group_mapping': 'مطابقة الفئة العمرية',
      'sex_match': 'مطابقة الجنس',
      'style_match': 'مطابقة أسلوب المصارعة',
      'level_match': 'مطابقة المستوى',
      'coach_use': 'كيفية الاستخدام',
      'population_match': 'مطابقة العينة',
      'limitations': 'حدود الانطباق',
    };
    return labels[key] ?? _evidenceFieldLabel(key);
  }

  Widget doseEvidenceHistory(int exerciseId) {
    double? sampleAgeMin;
    double? sampleAgeMax;
    if (evidenceAgeFilter == '10–12 سنة') {
      sampleAgeMin = 10;
      sampleAgeMax = 12;
    } else if (evidenceAgeFilter == '13–17 سنة') {
      sampleAgeMin = 13;
      sampleAgeMax = 17;
    } else if (evidenceAgeFilter == '18 سنة فأكثر') {
      sampleAgeMin = 18;
      sampleAgeMax = 120;
    }
    return FutureBuilder<List<Map<String, Object?>>>(
      future: AppDatabase.instance.getExerciseDoseEvidence(
        exerciseId: exerciseId,
        sampleAgeMin: sampleAgeMin,
        sampleAgeMax: sampleAgeMax,
        sampleAgeUnspecified: evidenceAgeFilter == 'غير محدد',
        sex: evidenceSexFilter == 'الكل' ? null : evidenceSexFilter,
        wrestlingStyle: evidenceStyleFilter == 'الكل' ? null : evidenceStyleFilter,
        trainingLevel: evidenceLevelFilter == 'الكل' ? null : evidenceLevelFilter,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
        }
        if (snapshot.hasError) return Text('تعذر تحميل الأدلة البحثية: ${snapshot.error}');
        final rows = snapshot.data ?? [];
        return ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('الدليل العلمي والجرعات المنشورة لهذا التدريب'),
          subtitle: Text('عدد البروتوكولات المرتبطة: ${rows.length} — وجود بروتوكول مباشر لا يعني صلاحيته تلقائيًا لكل لاعب'),
          children: rows.isEmpty
              ? [const ListTile(dense: true, title: Text('لا يوجد حتى الآن بروتوكول جرعة مرتبط بهذا التدريب. لا يعني ذلك عدم وجود أدلة عامة عنه.'))]
              : rows.map((row) {
                  final doseClass = row['dose_class']?.toString();
                  final classLabel = doseClass == 'direct_protocol'
                      ? 'جرعة منشورة مباشرة في الدراسة'
                      : doseClass == 'scientifically_inferred'
                          ? 'جرعة مستنبطة علميًا — ليست منقولة حرفيًا من الدراسة'
                          : doseClass == 'experimental_proposed'
                              ? 'جرعة تجريبية مقترحة — تحتاج متابعة'
                              : 'الجرعة غير مثبتة في مصدر مباشر';
                  final population = <String>[
                    'العمر: ${row['age_min'] ?? 'غير محدد'}–${row['age_max'] ?? 'غير محدد'} سنة',
                    'الفئة المسجلة: ${row['age_group'] ?? 'غير محددة'}',
                    'الجنس: ${row['sex'] ?? 'غير محدد'}',
                    'الأسلوب: ${row['wrestling_style'] ?? 'غير محدد'}',
                    'المستوى: ${row['training_level'] ?? 'غير محدد'}',
                    'العينة: ${row['sample_size'] ?? 'غير محدد'}',
                  ].join(' • ');
                  final doseLines = <String>[];
                  void addDose(String label, Object? value, {String suffix = ''}) {
                    if (value == null || value.toString().trim().isEmpty) return;
                    doseLines.add('$label: ${_formatEvidenceValue(value)}$suffix');
                  }
                  addDose('المجموعات', row['sets'] ?? row['sets_protocol_text']);
                  addDose('التكرارات', row['reps']);
                  addDose('زمن العمل', row['work_seconds'], suffix: ' ثانية');
                  addDose('الراحة بين التكرارات', row['rest_between_reps_seconds'], suffix: ' ثانية');
                  addDose('الراحة بين المجموعات', row['rest_between_sets_seconds'] ?? row['rest_protocol_text'],
                    suffix: row['rest_between_sets_seconds'] == null ? '' : ' ثانية');
                  if (row['intensity_value'] != null || row['intensity_unit'] != null || row['intensity_method'] != null) {
                    final intensity = [row['intensity_value'], row['intensity_unit'], row['intensity_method']]
                      .where((value) => value != null && value.toString().isNotEmpty).join(' ');
                    addDose('الشدة', intensity);
                  }
                  addDose('التكرار الأسبوعي', row['frequency_per_week'], suffix: ' مرة');
                  addDose('مدة البرنامج', row['intervention_weeks'], suffix: ' أسبوع');
                  if (row['session_duration_seconds'] != null) {
                    final minutes = (row['session_duration_seconds'] as num) / 60;
                    addDose('مدة الوحدة', minutes, suffix: ' دقيقة');
                  }
                  final reported = _decodeEvidenceFieldList(row['reported_fields_json']);
                  final unreported = _decodeEvidenceFieldList(row['unreported_fields_json']);
                  final derived = _decodeEvidenceFieldList(row['derived_fields_json']);
                  Map<String, dynamic> applicability = {};
                  final applicabilityRaw = row['applicability_json']?.toString();
                  if (applicabilityRaw != null && applicabilityRaw.isNotEmpty) {
                    try {
                      final decoded = jsonDecode(applicabilityRaw);
                      if (decoded is Map) applicability = Map<String, dynamic>.from(decoded);
                    } catch (_) {}
                  }
                  final source = '${row['source_title'] ?? row['source_id']} — ${row['source_authors'] ?? ''} (${row['source_year'] ?? ''})';
                  final sourceLocation = [row['source_page'], row['table_figure'], row['source_section']]
                    .where((value) => value != null && value.toString().trim().isNotEmpty).join(' • ');
                  final reviewStatus = row['review_status'] == 'scientifically_reviewed'
                      ? 'تمت المراجعة العلمية'
                      : row['review_status'] == 'pending_scientific_review'
                          ? 'بانتظار المراجعة العلمية' : _formatEvidenceValue(row['review_status']);
                  final coachStatus = row['coach_approval_status'] == 'coach_approved'
                      ? 'اعتمدها المدرب'
                      : row['coach_approval_status'] == 'pending_coach_review'
                          ? 'بانتظار اعتماد المدرب' : _formatEvidenceValue(row['coach_approval_status']);
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(classLabel, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 5),
                          const Text(
                            'تنبيه: هذه بيانات الجرعة التي اختبرتها الدراسة في عينتها؛ لا تُنقل تلقائيًا إلى جرعة اللاعب أو الوحدة الحالية. يلزم فحص الانطباق واعتماد المدرب.',
                            textAlign: TextAlign.right,
                            style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                          ),
                          const SizedBox(height: 8),
                          const Align(alignment: Alignment.centerRight, child: Text('العينة التي اختُبرت عليها الجرعة', style: TextStyle(fontWeight: FontWeight.w600))),
                          Text(population, textAlign: TextAlign.right),
                          if ((row['sample_description'] as String?)?.isNotEmpty == true)
                            Text('تفاصيل العينة: ${row['sample_description']}', textAlign: TextAlign.right),
                          const SizedBox(height: 8),
                          const Align(alignment: Alignment.centerRight, child: Text('الجرعة التي ذكرتها الدراسة', style: TextStyle(fontWeight: FontWeight.w600))),
                          if (doseLines.isEmpty)
                            const Text('لم تُذكر جرعة تنفيذية رقمية لهذا التدريب في المصدر.', textAlign: TextAlign.right)
                          else
                            ...doseLines.map((line) => Align(alignment: Alignment.centerRight, child: Text('• $line', textAlign: TextAlign.right))),
                          if ((row['execution_protocol'] as String?)?.isNotEmpty == true)
                            Text('وصف البروتوكول: ${row['execution_protocol']}', textAlign: TextAlign.right),
                          if ((row['progression_description'] as String?)?.isNotEmpty == true)
                            Text('التدرج: ${row['progression_description']}', textAlign: TextAlign.right),
                          if (reported.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            const Align(alignment: Alignment.centerRight, child: Text('بيانات وردت صراحة في الدراسة', style: TextStyle(fontWeight: FontWeight.w600))),
                            Text(reported.map(_evidenceFieldLabel).join('، '), textAlign: TextAlign.right),
                          ],
                          if (unreported.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            const Align(alignment: Alignment.centerRight, child: Text('بيانات لم يذكرها المصدر', style: TextStyle(fontWeight: FontWeight.w600))),
                            Text(unreported.map(_evidenceFieldLabel).join('، '), textAlign: TextAlign.right),
                          ],
                          if (derived.isNotEmpty)
                            Text('بيانات مشتقة أو محسوبة وليست منقولة مباشرة: ${derived.map(_evidenceFieldLabel).join('، ')}', textAlign: TextAlign.right),
                          if (applicability.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            const Align(alignment: Alignment.centerRight, child: Text('مدى انطباق الدراسة على تدريبات التطبيق', style: TextStyle(fontWeight: FontWeight.w600))),
                            ...applicability.entries.map((entry) => Align(
                              alignment: Alignment.centerRight,
                              child: Text('${_applicabilityLabel(entry.key)}: ${_formatEvidenceValue(entry.value)}', textAlign: TextAlign.right),
                            )),
                          ],
                          if ((row['limitations'] as String?)?.isNotEmpty == true)
                            Text('حدود الاستفادة: ${row['limitations']}', textAlign: TextAlign.right),
                          if ((row['safety_constraints'] as String?)?.isNotEmpty == true)
                            Text('تنبيهات السلامة: ${row['safety_constraints']}', textAlign: TextAlign.right),
                          if ((row['inference_rationale'] as String?)?.isNotEmpty == true)
                            Text('سبب الاستنباط: ${row['inference_rationale']}', textAlign: TextAlign.right),
                          const Divider(height: 18),
                          Text('المرجع: $source', textAlign: TextAlign.right),
                          if (sourceLocation.isNotEmpty) Text('موضع المعلومة: $sourceLocation', textAlign: TextAlign.right),
                          Text('حالة البحث: $reviewStatus • اعتماد المدرب: $coachStatus', textAlign: TextAlign.right,
                            style: const TextStyle(color: Colors.blueGrey, fontSize: 12)),
                          if ((row['source_doi'] as String?)?.isNotEmpty == true)
                            Align(alignment: Alignment.centerLeft, child: SelectableText('DOI: ${row['source_doi']}')),
                          if ((row['source_url'] as String?)?.isNotEmpty == true)
                            Align(alignment: Alignment.centerLeft, child: SelectableText(row['source_url'].toString())),
                        ],
                      ),
                    ),
                  );
                }).toList(),
        );
      },
    );
  }

  Widget unlinkedDoseCandidates() {
    return FutureBuilder<List<Map<String, Object?>>>(
      future: AppDatabase.instance.getExerciseDoseEvidence(unlinkedOnly: true),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done || snapshot.hasError) {
          return const SizedBox.shrink();
        }
        final rows = snapshot.data ?? [];
        return ExpansionTile(
          title: const Text('مرشحات تدريبات مستخرجة من الدراسات'),
          subtitle: Text('مرشحات غير مرتبطة بتدريب موجود: ${rows.length} — تحتاج مطابقة ومراجعة قبل إضافتها'),
          children: rows.map((row) => ListTile(
            dense: true,
            title: Text(row['candidate_exercise_name']?.toString() ?? 'مرشح غير مسمى'),
            subtitle: Text(
              '${row['age_group']} • ${row['sex']} • ${row['wrestling_style']} • ${row['source_title'] ?? row['source_id']}\n'
              'التصنيف: ${row['dose_class']} • الحالة: ${row['review_status']}\n'
              'التفاصيل: ${row['execution_protocol'] ?? 'غير متاحة'}',
            ),
            isThreeLine: true,
          )).toList(),
        );
      },
    );
  }

  String sourceTypeLabel(String? type) {
    switch (type) {
      case 'cross_sectional_population_profile':
        return 'دراسة وصفية مقطعية — لا تقدم جرعة تدريبية';
      case 'female_youth_assessment_selection':
        return 'دراسة اختيار اختبارات — دليل قياس لا جرعة تدريب';
      case 'female_youth_assessment_study':
        return 'دراسة تقييم بدني لفتيات المصارعة — ليست جرعة تدريبية';
      case 'youth_wrestling_methodology_study':
        return 'دراسة منهجية لإعداد المصارعين الناشئين';
      case 'female_youth_physical_preparation_study':
        return 'دراسة إعداد بدني للفتيات — تحتاج فحص النص الكامل';
      case 'peer_reviewed_intervention_study':
        return 'دراسة تدخلية محكمة';
      default:
        return type ?? 'نوع المصدر غير محدد';
    }
  }

  Widget researchSourceRegister() {
    return FutureBuilder<List<Map<String, Object?>>>(
      future: AppDatabase.instance.getExerciseEvidenceSources(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done || snapshot.hasError) {
          return const SizedBox.shrink();
        }
        final rows = snapshot.data ?? [];
        return ExpansionTile(
          title: const Text('سجل الدراسات والمراجع حسب العينة'),
          subtitle: Text('${rows.length} مصدرًا — يشمل دراسات تدخلية ودراسات وصفية واختبارات'),
          children: rows.map((source) {
            Map<String, dynamic> metadata = {};
            final raw = source['metadata_json']?.toString();
            if (raw != null && raw.isNotEmpty) {
              try {
                final decoded = jsonDecode(raw);
                if (decoded is Map) metadata = Map<String, dynamic>.from(decoded);
              } catch (_) {}
            }
            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: ExpansionTile(
                title: Text(source['title']?.toString() ?? 'مرجع دون عنوان'),
                subtitle: Text('${source['year'] ?? 'د.ت'} • ${sourceTypeLabel(source['source_type']?.toString())}'),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                children: [
                  if ((source['authors'] as String?)?.isNotEmpty == true)
                    Align(alignment: Alignment.centerRight, child: Text('المؤلفون: ${source['authors']}')),
                  if ((source['quality_assessment'] as String?)?.isNotEmpty == true)
                    Align(alignment: Alignment.centerRight, child: Text('حالة التحقق: ${source['quality_assessment']}')),
                  ...metadata.entries.map((entry) => Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text('${entry.key}: ${entry.value is List ? (entry.value as List).join('، ') : entry.value is Map ? jsonEncode(entry.value) : entry.value}'),
                    ),
                  )),
                  if ((source['doi'] as String?)?.isNotEmpty == true)
                    Align(alignment: Alignment.centerLeft, child: SelectableText('DOI: ${source['doi']}')),
                  if ((source['url'] as String?)?.isNotEmpty == true)
                    Align(alignment: Alignment.centerLeft, child: SelectableText(source['url'].toString())),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  bool get _hasActiveFilters =>
      category != null ||
      style != 'كلاهما' ||
      ageGroup != 'كل الفئات' ||
      reviewStatus != 'الكل' ||
      doseEvidenceFilter != 'الكل' ||
      evidenceAgeFilter != 'الكل' ||
      evidenceSexFilter != 'الكل' ||
      evidenceStyleFilter != 'الكل' ||
      evidenceLevelFilter != 'الكل';

  void _clearFilters() {
    setState(() {
      category = null;
      style = 'كلاهما';
      ageGroup = 'كل الفئات';
      reviewStatus = 'الكل';
      doseEvidenceFilter = 'الكل';
      evidenceAgeFilter = 'الكل';
      evidenceSexFilter = 'الكل';
      evidenceStyleFilter = 'الكل';
      evidenceLevelFilter = 'الكل';
      search = '';
      load();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('مكتبة التدريبات'),
      actions: [
        IconButton(
          tooltip: 'مراجعة التدريبات المولّدة',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const GeneratedExerciseDraftReviewScreen(),
            ),
          ),
          icon: const Icon(Icons.fact_check_outlined),
        ),
        IconButton(
          tooltip: 'مسح البحث والتصفية',
          onPressed: _hasActiveFilters || search.isNotEmpty ? _clearFilters : null,
          icon: const Icon(Icons.filter_alt_off_outlined),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: addEntry,
      icon: const Icon(Icons.add),
      label: const Text('إضافة تدريب'),
    ),
    body: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            labelText: 'ابحث عن تدريب',
            hintText: 'اكتب اسم التدريب أو جزءًا منه',
            border: const OutlineInputBorder(),
            suffixIcon: search.isEmpty ? null : IconButton(
              tooltip: 'مسح البحث',
              icon: const Icon(Icons.close),
              onPressed: () => setState(() { search = ''; load(); }),
            ),
          ),
          onChanged: (v) => setState(() { search = v; load(); }),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          initiallyExpanded: false,
          leading: const Icon(Icons.tune),
          title: const Text('تصفية وبحث متقدم'),
          subtitle: Text(_hasActiveFilters ? 'توجد معايير تصفية مفعّلة' : 'اختياري — اعرض التدريبات حسب احتياجك'),
          children: [
            DropdownButtonFormField<String?>(
              value: category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'مجال التدريب'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('كل المجالات')),
                ...categories.map((v) => DropdownMenuItem<String?>(value: v, child: Text(v))),
              ],
              onChanged: (v) => setState(() { category = v; load(); }),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: DropdownButtonFormField<String>(
                value: style,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'أسلوب المصارعة'),
                items: const ['كلاهما','حرة','رومانية'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                onChanged: (v) => setState(() { style = v ?? 'كلاهما'; load(); }),
              )),
              const SizedBox(width: 8),
              Expanded(child: DropdownButtonFormField<String>(
                value: ageGroup,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'الفئة'),
                items: const ['كل الفئات','براعم وناشئون','براعم','ناشئون'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                onChanged: (v) => setState(() { ageGroup = v ?? 'كل الفئات'; load(); }),
              )),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: DropdownButtonFormField<String>(
                value: reviewStatus,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'حالة المراجعة'),
                items: const ['الكل','يحتاج إلى مراجعة','تم التحقق من المصدر','اعتماد المدرب'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                onChanged: (v) => setState(() { reviewStatus = v ?? 'الكل'; load(); }),
              )),
              const SizedBox(width: 8),
              Expanded(child: DropdownButtonFormField<String>(
                value: doseEvidenceFilter,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'دليل الجرعة'),
                items: const [
                  DropdownMenuItem(value: 'الكل', child: Text('كل الحالات')),
                  DropdownMenuItem(value: 'direct_protocol', child: Text('موثق مباشرة')),
                  DropdownMenuItem(value: 'evidence_inferred', child: Text('مستنبط علميًا')),
                  DropdownMenuItem(value: 'experimental_proposed', child: Text('تجريبي مقترح')),
                  DropdownMenuItem(value: 'not_established', child: Text('غير مثبت')),
                ],
                onChanged: (v) => setState(() { doseEvidenceFilter = v ?? 'الكل'; load(); }),
              )),
            ]),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('تخصيص مطابقة العينة البحثية'),
              subtitle: const Text('العمر والجنس والأسلوب والمستوى'),
              children: [
                Row(children: [
                  Expanded(child: DropdownButtonFormField<String>(
                    value: evidenceAgeFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'عمر العينة'),
                    items: const ['الكل','10–12 سنة','13–17 سنة','18 سنة فأكثر','غير محدد'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) => setState(() => evidenceAgeFilter = v ?? 'الكل'),
                  )),
                  const SizedBox(width: 8),
                  Expanded(child: DropdownButtonFormField<String>(
                    value: evidenceSexFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'الجنس'),
                    items: const ['الكل','ذكور','إناث','مختلط','غير محدد'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) => setState(() => evidenceSexFilter = v ?? 'الكل'),
                  )),
                ]),
                Row(children: [
                  Expanded(child: DropdownButtonFormField<String>(
                    value: evidenceStyleFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'أسلوب العينة'),
                    items: const ['الكل','حرة','رومانية','كلاهما','غير محدد'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) => setState(() => evidenceStyleFilter = v ?? 'الكل'),
                  )),
                  const SizedBox(width: 8),
                  Expanded(child: DropdownButtonFormField<String>(
                    value: evidenceLevelFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'مستوى العينة'),
                    items: const ['الكل','مبتدئ','متوسط','متقدم','غير محدد'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) => setState(() => evidenceLevelFilter = v ?? 'الكل'),
                  )),
                ]),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _clearFilters,
                icon: const Icon(Icons.restart_alt),
                label: const Text('إعادة ضبط جميع عوامل التصفية'),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
        child: Row(children: [
          const Icon(Icons.info_outline, size: 16, color: Colors.blueGrey),
          const SizedBox(width: 6),
          const Expanded(child: Text(
            'افتح بطاقة التدريب لعرض طريقة الأداء والجرعة والمراجع وحدود الدليل.',
            style: TextStyle(color: Colors.blueGrey, fontSize: 12),
          )),
        ]),
      ),
      researchSourceRegister(),
      unlinkedDoseCandidates(),
      Expanded(child: FutureBuilder<List<Map<String, Object?>>>(
        future: entries,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Text('تعذر تحميل المكتبة: ' + snap.error.toString()));
          final rows = snap.data ?? [];
          if (rows.isEmpty) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.search_off, size: 42, color: Colors.blueGrey),
                const SizedBox(height: 10),
                Text(search.isNotEmpty || _hasActiveFilters
                    ? 'لا توجد تدريبات تطابق البحث أو عوامل التصفية.'
                    : 'لا توجد تدريبات ظاهرة حاليًا.'),
                if (search.isNotEmpty || _hasActiveFilters)
                  TextButton.icon(onPressed: _clearFilters, icon: const Icon(Icons.clear_all), label: const Text('عرض جميع التدريبات')),
              ]),
            ));
          }
          return Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Row(children: [
                Text('التدريبات المعروضة: ${rows.length}', style: const TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                if (_hasActiveFilters || search.isNotEmpty)
                  TextButton(onPressed: _clearFilters, child: const Text('مسح التصفية')),
              ]),
            ),
            Expanded(child: ListView.builder(
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
              itemCount: rows.length,
              itemBuilder: (context, i) {
                final e = rows[i];
                return Card(child: ExpansionTile(
                  leading: const Icon(Icons.fitness_center),
                  title: Text(e['exercise_name'] as String, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    [
                      '${e['category']} • ${e['wrestling_style']} • ${evidenceText(e['evidence_class']?.toString())} • ${statusText(e['review_status'] as String?)}',
                      if ((e['target_capacities'] as String?)?.trim().isNotEmpty == true)
                        'المستهدف: ${(e['target_capacities'] as String).trim()}',
                    ].join('\n'),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  children: [
                    if ((e['description'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text(e['description'] as String)),
                    if ((e['evidence_note'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('حدود الدليل: ' + (e['evidence_note'] as String))),
                    if ((e['dosage_notes'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('ملاحظات الجرعة: ' + (e['dosage_notes'] as String))),
                    Align(alignment: Alignment.centerRight, child: Text('دليل الجرعة: ' + doseEvidenceText(e['dose_evidence_class']?.toString()))),
                    if ((e['dose_evidence_note'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('أساس الجرعة وحدودها: ' + e['dose_evidence_note'].toString())),
                    if ((e['recommended_sets'] != null || e['recommended_reps'] != null || e['recommended_work_seconds'] != null || e['recommended_rest_seconds'] != null || e['recommended_intensity'] != null))
                      Align(alignment: Alignment.centerRight, child: Text('جرعة مسجلة: مجموعات ${e['recommended_sets'] ?? '—'} • تكرارات ${e['recommended_reps'] ?? '—'} • عمل ${e['recommended_work_seconds'] ?? '—'} ث • راحة بين المجموعات ${e['recommended_rest_seconds'] ?? '—'} ث • شدة ${e['recommended_intensity'] ?? '—'}')),
                    if ((e['dose_source_title'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('مرجع الجرعة: ${e['dose_source_title']} — ${e['dose_source_author'] ?? ''} (${e['dose_source_year'] ?? 'د.ت'}) • ص/موضع: ${e['dose_source_page'] ?? 'غير محدد'}')),
                    if ((e['dose_protocol_population'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('عينة البروتوكول: ${e['dose_protocol_population']}')),
                    if ((e['dose_protocol_context'] as String?)?.isNotEmpty == true) Align(alignment: Alignment.centerRight, child: Text('سياق البروتوكول: ${e['dose_protocol_context']}')),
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
                    doseEvidenceHistory(e['id'] as int),
                    reviewHistory(e),
                    knowledgeLinks(e),
                    Wrap(alignment: WrapAlignment.end, spacing: 4, children: [
                      TextButton.icon(onPressed: () => editEntry(e), icon: const Icon(Icons.edit_outlined), label: const Text('تعديل')),
                      TextButton.icon(onPressed: () => review(e), icon: const Icon(Icons.fact_check), label: const Text('مراجعة / اعتماد')),
                      IconButton(
                        tooltip: 'حذف التدريب',
                        onPressed: () async {
                          final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
                            title: const Text('حذف التدريب'),
                            content: const Text('هل تريد حذف هذا المدخل؟'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
                            ],
                          ));
                          if (yes == true) {
                            try {
                              await AppDatabase.instance.deleteExerciseLibraryEntry(e['id'] as int);
                              if (mounted) setState(load);
                              message('تم حذف التدريب');
                            } catch (err) { message(err.toString().replaceFirst('Bad state: ', '')); }
                          }
                        },
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                      ),
                    ]),
                  ],
                ));
              },
            )),
          ]);
        },
      )),
    ]),
  );
}
