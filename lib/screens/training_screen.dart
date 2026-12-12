import 'dart:convert';
import '../services/exercise_population_adaptation_engine.dart';

import 'package:flutter/material.dart';
import '../services/generated_exercise_draft_repository.dart';
import '../models/athlete.dart';
import '../services/individual_exercise_dose_planner.dart';
import '../database/app_database.dart';
import 'training_plan_builder_screen.dart';
import '../widgets/training_compatibility_panel.dart';
import 'program_objective_coverage_screen.dart';
import 'demo_training_models_screen.dart';
import 'program_assessment_screen.dart';
import 'athlete_response_screen.dart';

class TrainingScreen extends StatefulWidget {
  const TrainingScreen({super.key});
  @override
  State<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends State<TrainingScreen> {
  late Future<List<Map<String, Object?>>> programs;
  @override
  void initState() { super.initState(); _load(); }
  void _load() => programs = AppDatabase.instance.getTrainingPrograms();
  String _canonicalIntensity(String? value) {
    switch ((value ?? '').trim()) {
      case 'منخفضة': return 'خفيف';
      case 'متوسطة': return 'متوسط';
      case 'مرتفعة': case 'عالي': return 'أقل من الأقصى';
      case 'قصوى': return 'أقصى';
      case 'منخفض': return 'خفيف';
      case 'متوسط': case 'أقل من الأقصى': case 'أقصى': case 'خفيف': case 'راحة إيجابية': return value!.trim();
      default: return 'متوسط';
    }
  }
  String _date(DateTime d) => d.day.toString().padLeft(2,'0') + '/' + d.month.toString().padLeft(2,'0') + '/' + d.year.toString();
  void _message(String m) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m))); }

  Future<void> _addProgram() async {
    final name = TextEditingController();
    final season = TextEditingController();
    final objective = TextEditingController();
    DateTime start = DateTime.now();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        title: const Text('إنشاء برنامج تدريبي'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم البرنامج *')),
          TextField(controller: season, decoration: const InputDecoration(labelText: 'الموسم / السنة')),
          TextField(controller: objective, maxLines: 2, decoration: const InputDecoration(labelText: 'الهدف العام')),
          ListTile(title: const Text('تاريخ البداية'), subtitle: Text(_date(start)), trailing: IconButton(icon: const Icon(Icons.calendar_month), onPressed: () async {
            final x = await showDatePicker(context: ctx, initialDate: start, firstDate: DateTime(2000), lastDate: DateTime(2100));
            if (x != null) setDialog(() => start = x);
          })),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, name.text.trim().isNotEmpty), child: const Text('حفظ')),
        ],
      ),
    ));
    if (ok == true) {
      try {
        await AppDatabase.instance.addTrainingProgram(name: name.text, season: season.text.trim().isEmpty ? null : season.text.trim(), startDate: start.toIso8601String(), objective: objective.text.trim().isEmpty ? null : objective.text.trim());
        if (mounted) setState(_load);
      } catch (e) { _message('تعذر حفظ البرنامج: $e'); }
    }
    name.dispose(); season.dispose(); objective.dispose();
  }

  Future<void> _editProgram(Map<String,Object?> program) async {
    final name = TextEditingController(text: program['name']?.toString() ?? '');
    final season = TextEditingController(text: program['season']?.toString() ?? '');
    final objective = TextEditingController(text: program['objective']?.toString() ?? '');
    DateTime start = DateTime.tryParse(program['start_date']?.toString() ?? '') ?? DateTime.now();
    DateTime? end = DateTime.tryParse(program['end_date']?.toString() ?? '');
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        title: const Text('تعديل بيانات البرنامج'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم البرنامج *')),
          TextField(controller: season, decoration: const InputDecoration(labelText: 'الموسم / السنة')),
          TextField(controller: objective, maxLines: 2, decoration: const InputDecoration(labelText: 'الهدف العام *')),
          ListTile(title: const Text('تاريخ البداية'), subtitle: Text(_date(start)), trailing: IconButton(icon: const Icon(Icons.calendar_month), onPressed: () async {
            final x = await showDatePicker(context: ctx, initialDate: start, firstDate: DateTime(2000), lastDate: DateTime(2100));
            if (x != null) setDialog(() => start = x);
          })),
          ListTile(title: const Text('تاريخ النهاية'), subtitle: Text(end == null ? 'لم يحدد' : _date(end!)), trailing: Wrap(children: [
            if (end != null) IconButton(icon: const Icon(Icons.clear), onPressed: () => setDialog(() => end = null)),
            IconButton(icon: const Icon(Icons.event_available), onPressed: () async {
              final x = await showDatePicker(context: ctx, initialDate: end ?? start, firstDate: start, lastDate: DateTime(2100));
              if (x != null) setDialog(() => end = x);
            }),
          ])),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, name.text.trim().isNotEmpty && objective.text.trim().isNotEmpty && (end == null || !end!.isBefore(start))), child: const Text('حفظ التعديلات')),
        ],
      ),
    ));
    if (ok == true) {
      try {
        await AppDatabase.instance.updateTrainingProgram(
          program['id'] as int, name: name.text, season: season.text,
          startDate: start.toIso8601String(), endDate: end?.toIso8601String(),
          objective: objective.text,
        );
        if (mounted) setState(_load);
        _message('تم تحديث بيانات البرنامج.');
      } catch (e) { _message('تعذر تعديل البرنامج: $e'); }
    }
    name.dispose(); season.dispose(); objective.dispose();
  }

  Future<void> _addSession(Map<String,Object?> p) async {
    final objective = TextEditingController();
    final minutes = TextEditingController(text: '90');
    final warmup = TextEditingController(text: 'إحماء عام وخاص');
    final main = TextEditingController();
    final cooldown = TextEditingController(text: 'تهدئة واستشفاء');
    final notes = TextEditingController();
    final warmupMinutes = TextEditingController();
    final mainMinutes = TextEditingController();
    final cooldownMinutes = TextEditingController();
    final targetRpe = TextEditingController();
    DateTime date = DateTime.now();
    String phase = 'الإعداد العام', intensity = 'متوسط';
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        title: const Text('إضافة وحدة تدريبية'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('البرنامج: ' + (p['name'] as String), style: const TextStyle(fontWeight: FontWeight.bold)),
          ListTile(title: const Text('تاريخ الوحدة'), subtitle: Text(_date(date)), trailing: IconButton(icon: const Icon(Icons.calendar_month), onPressed: () async {
            final x = await showDatePicker(context: ctx, initialDate: date, firstDate: DateTime(2000), lastDate: DateTime(2100));
            if (x != null) setDialog(() => date = x);
          })),
          DropdownButtonFormField<String>(value: phase, decoration: const InputDecoration(labelText: 'مرحلة الإعداد'), items: const ['الإعداد العام','الإعداد الخاص','ما قبل المنافسات','المنافسات','المرحلة الانتقالية'].map((x) => DropdownMenuItem(value:x, child:Text(x))).toList(), onChanged:(x)=>setDialog(() { phase=x ?? phase; if (phase != 'المرحلة الانتقالية' && intensity == 'منخفض') intensity = 'متوسط'; })),
          TextField(controller: objective, decoration: const InputDecoration(labelText: 'الهدف الرئيسي *')),
          TextField(controller: minutes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الزمن الكلي بالدقائق')),
          const Divider(),
          const Text('التوزيع الزمني لأجزاء الوحدة (اختياري — يحدده المدرب)', style: TextStyle(fontWeight: FontWeight.bold)),
          TextField(controller: warmupMinutes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'زمن الإحماء بالدقائق')),
          TextField(controller: mainMinutes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'زمن الجزء الرئيسي بالدقائق')),
          TextField(controller: cooldownMinutes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'زمن التهدئة بالدقائق')),
          const Text('مجموع الأجزاء الثلاثة يجب أن يساوي الزمن الكلي. لا توجد نسب مفروضة مسبقًا.', style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
          DropdownButtonFormField<String>(value: intensity, decoration: const InputDecoration(labelText: 'الشدة المخططة'), items: ['راحة إيجابية','خفيف','متوسط','أقل من الأقصى','أقصى'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(), onChanged:(x)=>setDialog(()=>intensity=x ?? intensity)),
          TextField(controller: targetRpe, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'RPE المستهدف للوحدة (اختياري، 0–10)', helperText: 'يحدده المدرب؛ يستخدم لمقارنة الجهد الفعلي وتقديم توصية للوحدة التالية.')),
          TextField(controller:warmup,maxLines:2,decoration:const InputDecoration(labelText:'الإحماء')),
          TextField(controller:main,maxLines:4,decoration:const InputDecoration(labelText:'الجزء الرئيسي ومحتوياته *')),
          TextField(controller:cooldown,maxLines:2,decoration:const InputDecoration(labelText:'التهدئة')),
          TextField(controller:notes,maxLines:2,decoration:const InputDecoration(labelText:'ملاحظات المدرب')),
        ])),
        actions: [
          TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
          FilledButton(onPressed:()=>Navigator.pop(ctx,objective.text.trim().isNotEmpty && main.text.trim().isNotEmpty && (int.tryParse(minutes.text.trim()) ?? 0)>0 &&
            ((warmupMinutes.text.trim().isEmpty && mainMinutes.text.trim().isEmpty && cooldownMinutes.text.trim().isEmpty) ||
              (int.tryParse(warmupMinutes.text.trim()) != null && int.tryParse(warmupMinutes.text.trim())! > 0 &&
               int.tryParse(mainMinutes.text.trim()) != null && int.tryParse(mainMinutes.text.trim())! > 0 &&
               int.tryParse(cooldownMinutes.text.trim()) != null && int.tryParse(cooldownMinutes.text.trim())! > 0 &&
               int.tryParse(warmupMinutes.text.trim())! + int.tryParse(mainMinutes.text.trim())! + int.tryParse(cooldownMinutes.text.trim())! == int.tryParse(minutes.text.trim())))),child:const Text('حفظ الوحدة')),
        ],
      ),
    ));
    if (ok == true) {
      final target = targetRpe.text.trim().isEmpty ? null : double.tryParse(targetRpe.text.trim());
      if (targetRpe.text.trim().isNotEmpty && (target == null || target < 0 || target > 10)) {
        _message('RPE المستهدف يجب أن يكون رقمًا من 0 إلى 10.');
      } else {
      await AppDatabase.instance.addTrainingSession(programId:p['id'] as int, sessionDate:date.toIso8601String(), phase:phase, objective:objective.text, durationMinutes:int.parse(minutes.text.trim()), intensity:intensity, warmup:warmup.text.trim(), mainContent:main.text, cooldown:cooldown.text.trim(), notes:notes.text.trim(), warmupMinutes:int.tryParse(warmupMinutes.text.trim()), mainMinutes:int.tryParse(mainMinutes.text.trim()), cooldownMinutes:int.tryParse(cooldownMinutes.text.trim()), targetRpe:target);
      if (mounted) setState(_load);
      }
    }
    objective.dispose(); minutes.dispose(); warmup.dispose(); main.dispose(); cooldown.dispose(); notes.dispose();
    warmupMinutes.dispose(); mainMinutes.dispose(); cooldownMinutes.dispose(); targetRpe.dispose();
  }

  Future<void> _editSession(Map<String,Object?> unit) async {
    final objective = TextEditingController(text: unit['objective']?.toString() ?? '');
    final minutes = TextEditingController(text: unit['duration_minutes']?.toString() ?? '90');
    final warmup = TextEditingController(text: unit['warmup']?.toString() ?? '');
    final main = TextEditingController(text: unit['main_content']?.toString() ?? '');
    final cooldown = TextEditingController(text: unit['cooldown']?.toString() ?? '');
    final notes = TextEditingController(text: unit['notes']?.toString() ?? '');
    final warmupMinutes = TextEditingController(text: unit['warmup_minutes']?.toString() ?? '');
    final mainMinutes = TextEditingController(text: unit['main_minutes']?.toString() ?? '');
    final cooldownMinutes = TextEditingController(text: unit['cooldown_minutes']?.toString() ?? '');
    final targetRpe = TextEditingController(text: unit['target_rpe']?.toString() ?? '');
    DateTime date = DateTime.tryParse(unit['session_date']?.toString() ?? '') ?? DateTime.now();
    String phase = unit['phase']?.toString() ?? 'الإعداد العام';
    String intensity = _canonicalIntensity(unit['intensity']?.toString());
    const phases = ['الإعداد العام','الإعداد الخاص','ما قبل المنافسات','المنافسات','المرحلة الانتقالية'];
    final intensities = ['راحة إيجابية','خفيف','متوسط','أقل من الأقصى','أقصى'];
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('تعديل بيانات الوحدة التدريبية'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: const Text('تاريخ الوحدة'), subtitle: Text(_date(date)),
            trailing: IconButton(icon: const Icon(Icons.calendar_month), onPressed: () async {
              final x = await showDatePicker(context: ctx, initialDate: date, firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (x != null) setDialog(() => date = x);
            })),
          DropdownButtonFormField<String>(value: phases.contains(phase) ? phase : phases.first,
            decoration: const InputDecoration(labelText: 'مرحلة الإعداد'),
            items: phases.map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(),
            onChanged: (x) => setDialog(() { phase = x ?? phase; if (phase != 'المرحلة الانتقالية' && intensity == 'منخفض') intensity = 'متوسط'; })),
          TextField(controller: objective, decoration: const InputDecoration(labelText: 'الهدف الرئيسي *')),
          TextField(controller: minutes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الزمن الكلي للوحدة بالدقائق *')),
          const Divider(),
          const Text('التوزيع الزمني لأجزاء الوحدة (اختياري — يحدده المدرب)', style: TextStyle(fontWeight: FontWeight.bold)),
          TextField(controller: warmupMinutes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'زمن الإحماء بالدقائق')),
          TextField(controller: mainMinutes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'زمن الجزء الرئيسي بالدقائق')),
          TextField(controller: cooldownMinutes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'زمن التهدئة بالدقائق')),
          const Text('عند إدخال توزيع زمني، يجب إدخال الأجزاء الثلاثة ويجب أن يساوي مجموعها الزمن الكلي للوحدة. لا يفرض التطبيق نسبًا جاهزة.', style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
          DropdownButtonFormField<String>(value: intensities.contains(intensity) ? intensity : intensities[1],
            decoration: const InputDecoration(labelText: 'الشدة المخططة'),
            items: intensities.map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(),
            onChanged: (x) => setDialog(() => intensity = x ?? intensity)),
          TextField(controller: targetRpe, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'RPE المستهدف للوحدة (اختياري، 0–10)')),
          TextField(controller: warmup, maxLines: 2, decoration: const InputDecoration(labelText: 'الإحماء')),
          TextField(controller: main, maxLines: 4, decoration: const InputDecoration(labelText: 'الجزء الرئيسي ومحتوياته *')),
          TextField(controller: cooldown, maxLines: 2, decoration: const InputDecoration(labelText: 'التهدئة')),
          TextField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات المدرب')),
          const Text('حفظ التعديل يعيد الوحدة إلى غير مكتملة حتى يُعاد تنفيذها وتسجيل استجابتها. المدرب مسؤول عن ملاءمة التعديلات قبل التطبيق.',
            style: TextStyle(fontSize: 12, color: Colors.deepOrange)),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx,
            objective.text.trim().isNotEmpty && main.text.trim().isNotEmpty &&
            (int.tryParse(minutes.text.trim()) ?? 0) > 0 &&
            ((warmupMinutes.text.trim().isEmpty && mainMinutes.text.trim().isEmpty && cooldownMinutes.text.trim().isEmpty) ||
              (int.tryParse(warmupMinutes.text.trim()) != null && int.tryParse(warmupMinutes.text.trim())! > 0 &&
               int.tryParse(mainMinutes.text.trim()) != null && int.tryParse(mainMinutes.text.trim())! > 0 &&
               int.tryParse(cooldownMinutes.text.trim()) != null && int.tryParse(cooldownMinutes.text.trim())! > 0 &&
               int.tryParse(warmupMinutes.text.trim())! + int.tryParse(mainMinutes.text.trim())! + int.tryParse(cooldownMinutes.text.trim())! == int.tryParse(minutes.text.trim()))) &&
            (targetRpe.text.trim().isEmpty || ((double.tryParse(targetRpe.text.trim()) ?? -1) >= 0 && (double.tryParse(targetRpe.text.trim()) ?? 11) <= 10))),
            child: const Text('حفظ التعديلات')),
        ],
      )));
    if (ok == true) {
      try {
        await AppDatabase.instance.updateTrainingSession(
          id: unit['id'] as int,
          sessionDate: date.toIso8601String(),
          phase: phase,
          objective: objective.text,
          durationMinutes: int.parse(minutes.text.trim()),
          intensity: intensity,
          warmup: warmup.text,
          mainContent: main.text,
          cooldown: cooldown.text,
          notes: notes.text,
          warmupMinutes: int.tryParse(warmupMinutes.text.trim()),
          mainMinutes: int.tryParse(mainMinutes.text.trim()),
          cooldownMinutes: int.tryParse(cooldownMinutes.text.trim()),
          targetRpe: targetRpe.text.trim().isEmpty ? null : double.tryParse(targetRpe.text.trim()),
        );
        if (mounted) setState(_load);
        _message('تم تعديل بيانات الوحدة.');
      } catch (e) { _message('تعذر تعديل الوحدة: $e'); }
    }
    objective.dispose(); minutes.dispose(); warmup.dispose(); main.dispose(); cooldown.dispose(); notes.dispose();
    warmupMinutes.dispose(); mainMinutes.dispose(); cooldownMinutes.dispose(); targetRpe.dispose();
  }


  Future<void> _addGeneratedDraftToSession(Map<String, Object?> unit) async {
    final drafts = await GeneratedExerciseDraftRepository.instance.getApprovedDrafts();
    if (drafts.isEmpty) {
      _message('لا توجد مسودات اجتازت مراجعة ملاءمة المهمة واعتماد المدرب معًا. راجع المسودات أولًا من شاشة بناء البرنامج.');
      return;
    }
    int? selected = drafts.first['id'] as int?;
    String section = 'الجزء الرئيسي';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: const Text('إضافة تدريب مولّد ومراجع إلى الوحدة'),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  value: selected,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'التدريب المولّد'),
                  items: drafts.map((draft) => DropdownMenuItem<int>(
                    value: draft['id'] as int,
                    child: Text(draft['name']?.toString() ?? 'تدريب مولّد', overflow: TextOverflow.ellipsis),
                  )).toList(),
                  onChanged: (v) => refresh(() => selected = v),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: section,
                  decoration: const InputDecoration(labelText: 'جزء الوحدة'),
                  items: const ['الإحماء','الجزء الرئيسي','التهدئة']
                    .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                  onChanged: (v) => refresh(() => section = v ?? section),
                ),
                const SizedBox(height: 8),
                const Text(
                  'لا يُسمح بالربط إلا بعد مراجعة المهمة/السلامة واعتماد المدرب. هذا الربط لا يعني اعتماد الجرعة؛ الجرعة تظل غير محددة حتى تقنينها بصورة مستقلة.',
                  style: TextStyle(fontSize: 12, color: Colors.deepOrange),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: selected == null ? null : () => Navigator.pop(ctx, true),
              child: const Text('ربط بالوحدة'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && selected != null) {
      try {
        await GeneratedExerciseDraftRepository.instance.attachApprovedDraft(
          draftId: selected!,
          sessionId: unit['id'] as int,
          section: section,
        );
        if (mounted) setState(_load);
        _message('تم ربط التدريب المولّد بالوحدة. راجع جرعته غير المقننة قبل التنفيذ.');
      } catch (error) {
        _message('تعذر ربط التدريب: $error');
      }
    }
  }

  Future<void> _addExerciseToSession(Map<String,Object?> unit) async {
    final available = await AppDatabase.instance.getExerciseLibrary(approvedOnly: false);
    if (available.isEmpty) {
      _message('لا توجد تدريبات في المكتبة بعد. أضف تدريبات موثقة أولاً.');
      return;
    }
    int? selected = available.first['id'] as int;
    final objective = TextEditingController();
    final initialExercise = available.first;
    final sets = TextEditingController(text: initialExercise['recommended_sets']?.toString() ?? '');
    final reps = TextEditingController(text: initialExercise['recommended_reps']?.toString() ?? '');
    final work = TextEditingController(text: initialExercise['recommended_work_seconds']?.toString() ?? '');
    final rest = TextEditingController(text: initialExercise['recommended_rest_seconds']?.toString() ?? '');
    final notes = TextEditingController();
    String intensity = initialExercise['recommended_intensity'] == null ? 'اختر الشدة' : _canonicalIntensity(initialExercise['recommended_intensity']?.toString());
    String section = 'الجزء الرئيسي';
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('إضافة تدريب إلى الوحدة'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(value: section, decoration: const InputDecoration(labelText: 'جزء الوحدة'),
            items: const ['الإحماء','الجزء الرئيسي','التهدئة'].map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(),
            onChanged: (v) => setDialog(() => section = v ?? section)),
          DropdownButtonFormField<int>(value: selected, isExpanded: true,
            decoration: const InputDecoration(labelText: 'اختر التدريب من المكتبة'),
            items: available.map((e) => DropdownMenuItem<int>(
              value: e['id'] as int,
              child: Text(e['exercise_name'] as String, overflow: TextOverflow.ellipsis),
            )).toList(),
            onChanged: (v) => setDialog(() {
              selected = v;
              final chosenExercise = available.firstWhere((item) => item['id'] == v, orElse: () => available.first);
              sets.text = chosenExercise['recommended_sets']?.toString() ?? '';
              reps.text = chosenExercise['recommended_reps']?.toString() ?? '';
              work.text = chosenExercise['recommended_work_seconds']?.toString() ?? '';
              rest.text = chosenExercise['recommended_rest_seconds']?.toString() ?? '';
              intensity = chosenExercise['recommended_intensity']?.toString() ?? 'اختر الشدة';
            })),
          TextField(controller: objective, decoration: const InputDecoration(labelText: 'ارتباطه بهدف الوحدة / الموقف المصارعي')),
          TextField(controller: sets, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'عدد المجموعات *')),
          TextField(controller: reps, decoration: const InputDecoration(labelText: 'التكرارات / المسافة *')),
          TextField(controller: work, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'زمن العمل لكل مجموعة بالثواني *')),
          TextField(controller: rest, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الراحة بين المجموعات بالثواني *')),
          DropdownButtonFormField<String>(value: intensity, decoration: const InputDecoration(labelText: 'شدة التدريب *'),
            items: const ['اختر الشدة','منخفض','متوسط','عالي','أقصى'].map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(),
            onChanged: (v) => setDialog(() => intensity = v ?? intensity)),
          TextField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات المدرب')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, selected != null && (int.tryParse(sets.text.trim()) ?? 0) > 0 && reps.text.trim().isNotEmpty && (int.tryParse(work.text.trim()) ?? 0) > 0 && (int.tryParse(rest.text.trim()) ?? -1) >= 0 && intensity != 'اختر الشدة'), child: const Text('ربط بالوحدة')),
        ],
      )),
    );
    if (ok == true && selected != null) {
      try {
        await AppDatabase.instance.addExerciseToSession(
          sessionId: unit['id'] as int, exerciseId: selected!, section: section,
          orderIndex: (await AppDatabase.instance.getSessionExercises(unit['id'] as int)).length,
          objectiveLink: objective.text.trim(), sets: int.tryParse(sets.text),
          reps: reps.text.trim(), workSeconds: int.tryParse(work.text),
          restSeconds: int.tryParse(rest.text), intensity: intensity == 'اختر الشدة' ? null : intensity, coachNotes: notes.text.trim(),
        );
        if (mounted) setState(_load);
        _message('تم ربط التدريب. راجع مجموع زمن جرعات الوحدة حتى يساوي زمنها الكلي.');
      } catch (e) { _message('تعذر ربط التدريب: $e'); }
    }
    objective.dispose(); sets.dispose(); reps.dispose(); work.dispose(); rest.dispose(); notes.dispose();
  }

  Future<void> _editSessionExercise(Map<String,Object?> exercise) async {
    final objective = TextEditingController(text: exercise['objective_link']?.toString() ?? '');
    final sets = TextEditingController(text: exercise['sets']?.toString() ?? '');
    final reps = TextEditingController(text: exercise['reps']?.toString() ?? '');
    final work = TextEditingController(text: exercise['work_seconds']?.toString() ?? '');
    final rest = TextEditingController(text: exercise['rest_seconds']?.toString() ?? '');
    final notes = TextEditingController(text: exercise['coach_notes']?.toString() ?? '');
    String intensity = exercise['intensity'] == null ? 'اختر الشدة' : _canonicalIntensity(exercise['intensity']?.toString());
    String section = exercise['section']?.toString() ?? 'الجزء الرئيسي';
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: Text('تعديل جرعة: ' + (exercise['exercise_name'] as String)),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(value: const ['الإحماء','الجزء الرئيسي','التهدئة'].contains(section) ? section : 'الجزء الرئيسي',
            decoration: const InputDecoration(labelText: 'جزء الوحدة'),
            items: const ['الإحماء','الجزء الرئيسي','التهدئة'].map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(),
            onChanged: (v) => setDialog(() => section = v ?? section)),
          TextField(controller: objective, maxLines: 2, decoration: const InputDecoration(labelText: 'الارتباط بهدف الوحدة والموقف المصارعي')),
          TextField(controller: sets, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المجموعات')),
          TextField(controller: reps, decoration: const InputDecoration(labelText: 'التكرارات / المسافة')),
          TextField(controller: work, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'زمن العمل لكل مجموعة بالثواني *')),
          TextField(controller: rest, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الراحة بالثواني')),
          DropdownButtonFormField<String>(value: intensity, decoration: const InputDecoration(labelText: 'شدة التدريب *'),
            items: const ['اختر الشدة','منخفض','متوسط','عالي','أقصى'].map((v) => DropdownMenuItem(value:v, child:Text(v))).toList(),
            onChanged: (v) => setDialog(() => intensity = v ?? intensity)),
          TextField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات المدرب')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, (int.tryParse(sets.text.trim()) ?? 0) > 0 && reps.text.trim().isNotEmpty && (int.tryParse(work.text.trim()) ?? 0) > 0 && (int.tryParse(rest.text.trim()) ?? -1) >= 0 && intensity != 'اختر الشدة'), child: const Text('حفظ الجرعة')),
        ],
      )),
    );
    if (ok == true) {
      try {
        final adjustedDose = ExercisePopulationAdaptationEngine.adjustDose(
          baseDose: {
            'sets': exercise['sets'],
            'reps': exercise['reps'],
            'work_seconds': exercise['work_seconds'],
            'rest_seconds': exercise['rest_seconds'],
            'intensity': exercise['intensity'] ?? 'متوسط',
            'dose_evidence_class': exercise['dose_evidence_class'] ?? 'experimental_proposed',
          },
          sets: int.tryParse(sets.text),
          reps: reps.text.trim(),
          workSeconds: int.tryParse(work.text),
          restBetweenSetsSeconds: int.tryParse(rest.text),
          intensity: intensity == 'اختر الشدة' ? null : intensity,
          allocatedSeconds: (exercise['allocated_seconds'] as num?)?.toInt(),
        );
        final doseWasChanged =
            adjustedDose['coach_adjustments'] is Map &&
            (adjustedDose['coach_adjustments'] as Map).isNotEmpty;
        final recordedCoachNotes = [
          notes.text.trim(),
          if (doseWasChanged)
            'تعديل جرعة بواسطة المدرب: ${adjustedDose['sets']} مجموعات؛ ${adjustedDose['reps']}؛ عمل ${adjustedDose['work_seconds']} ث؛ راحة ${adjustedDose['rest_between_sets_seconds']} ث؛ شدة ${adjustedDose['intensity']}؛ الزمن المحسوب ${adjustedDose['total_seconds']} ث. هذا التعديل لا يغير تصنيف الدليل ولا يحول الجرعة إلى بروتوكول منشور.',
        ].where((value) => value.isNotEmpty).join('\n');
        await AppDatabase.instance.updateSessionExercise(exercise['id'] as int,
          objectiveLink: objective.text, section: section, sets: int.tryParse(sets.text), reps: reps.text.trim().isEmpty ? null : reps.text,
          workSeconds: int.tryParse(work.text), restSeconds: int.tryParse(rest.text),
          intensity: intensity == 'اختر الشدة' ? null : intensity, coachNotes: recordedCoachNotes);
        if (mounted) setState(_load);
        _message(doseWasChanged
            ? 'تم تحديث الجرعة وتسجيل تعديل المدرب؛ لم يتغير تصنيف الدليل.'
            : 'تم تحديث بيانات التدريب في الوحدة');
      } catch (e) { _message('تعذر تحديث التدريب: $e'); }
    }
    objective.dispose(); sets.dispose(); reps.dispose(); work.dispose(); rest.dispose(); notes.dispose();
  }

  Future<int> _regenerateIndividualExerciseDoses({
    required int programId,
    required Map<String, Object?> unit,
    required Map<String, Object?> exercise,
    required Map<int, String> objectivesByAthlete,
  }) async {
    if (objectivesByAthlete.isEmpty) return 0;
    final allocatedSeconds = (exercise['allocated_seconds'] as num?)?.toInt();
    if (allocatedSeconds == null || allocatedSeconds < 8) return 0;

    final programs = await AppDatabase.instance.getTrainingPrograms();
    final matchingPrograms = programs.where((row) => row['id'] == programId).toList();
    if (matchingPrograms.isEmpty) {
      throw StateError('تعذر العثور على بيانات البرنامج لتحديد الفئة العمرية.');
    }
    final season = matchingPrograms.first['season']?.toString() ?? '';
    const ageGroups = ['براعم', 'ناشئين'];
    final matchingAgeGroups = ageGroups.where((value) => season.contains(value)).toList();
    if (matchingAgeGroups.length != 1) {
      throw StateError('الفئة العمرية غير محددة بوضوح في بيانات البرنامج؛ لم تُفترض فئة بديلة.');
    }
    final ageGroup = matchingAgeGroups.single;

    final notes = unit['notes']?.toString() ?? '';
    const methods = [
      'مستمر',
      'فتري منخفض الشدة',
      'فتري مرتفع الشدة',
      'تكراري',
      'تنافسي',
      'مواقف مقيدة',
    ];
    const methodMarker = 'طريقة التدريب التي اختارها المدرب للجزء الرئيسي:';
    final methodStart = notes.indexOf(methodMarker);
    final methodTail = methodStart < 0 ? '' : notes.substring(methodStart + methodMarker.length).trimLeft();
    final matchingMethods = methods.where((value) => methodTail.startsWith(value)).toList();
    if (matchingMethods.length != 1) {
      throw StateError('طريقة التدريب غير محفوظة بوضوح في الوحدة؛ لم يُفترض أسلوب بديل لتوليد الجرعة.');
    }
    final trainingMethod = matchingMethods.single;

    final roster = await AppDatabase.instance.getTrainingProgramAthletes(programId);
    final athletes = roster
        .map((row) => Athlete.fromMap(Map<String, Object?>.from(row)))
        .toList();
    final assignedIds = objectivesByAthlete.keys.toSet();
    final assignedAthletes = athletes
        .where((athlete) => athlete.id != null && assignedIds.contains(athlete.id))
        .toList();

    final hasSharedDose = exercise['sets'] != null &&
        exercise['reps'] != null &&
        exercise['work_seconds'] != null &&
        exercise['rest_seconds'] != null &&
        exercise['intensity'] != null;
    final sharedDose = hasSharedDose
        ? <String, Object?>{
            'sets': exercise['sets'],
            'reps': exercise['reps'],
            'work_seconds': exercise['work_seconds'],
            'rest_seconds': exercise['rest_seconds'],
            'intensity': exercise['intensity'],
            'total_seconds': allocatedSeconds,
          }
        : null;

    // Re-fetch the exercise's linked evidence at regeneration time so the
    // interactive coach workflow uses the same conservative evidence matcher
    // as the initial program builder. No evidence record becomes a prescription.
    final doseEvidenceRecords = await AppDatabase.instance.getExerciseDoseEvidence(
      exerciseId: (exercise['exercise_id'] as num?)?.toInt() ??
          (exercise['id'] as num?)?.toInt() ?? -1,
    );
    final proposals = IndividualExerciseDosePlanner.generate(
      exercise: exercise,
      athletes: assignedAthletes,
      objectivesByAthlete: objectivesByAthlete,
      ageGroup: ageGroup,
      unitIntensity: _canonicalIntensity(unit['intensity']?.toString()),
      section: exercise['section']?.toString() ?? 'الجزء الرئيسي',
      timeBudgetSeconds: allocatedSeconds,
      trainingMethod: trainingMethod,
      sharedDose: sharedDose,
      doseEvidenceRecords: doseEvidenceRecords,
    );
    if (proposals.isNotEmpty) {
      await AppDatabase.instance.setSessionExerciseAthleteDoses(
        exercise['id'] as int,
        proposals,
      );
    }
    return proposals.length;
  }

  Future<void> _assignExerciseToAthletes(
    Map<String, Object?> unit,
    Map<String, Object?> exercise,
  ) async {
    final programId = unit['program_id'] as int;
    final exerciseRowId = exercise['id'] as int;
    final roster = await AppDatabase.instance.getTrainingProgramAthletes(programId);
    final objectives = await AppDatabase.instance.getProgramAthleteObjectives(programId);
    final current = await AppDatabase.instance.getSessionExerciseAthleteAssignments(exerciseRowId);
    if (roster.isEmpty) {
      _message('لا توجد قائمة مصارعين مرتبطة بهذا البرنامج.');
      return;
    }

    final optionsByAthlete = <int, List<String>>{};
    for (final athlete in roster) {
      final athleteId = athlete['id'] as int;
      optionsByAthlete[athleteId] = objectives
          .where((row) => row['athlete_id'] == athleteId)
          .map((row) => row['capacity_name']?.toString() ?? '')
          .where((name) => name.trim().isNotEmpty)
          .toSet()
          .toList();
    }
    if (optionsByAthlete.values.every((items) => items.isEmpty)) {
      _message('لا توجد أهداف فردية مسجلة للمصارعين. أضف الأهداف الفردية في بيانات البرنامج أولاً.');
      return;
    }

    final selected = <int, String>{};
    for (final row in current) {
      final athleteId = row['athlete_id'] as int;
      final objective = row['objective_name']?.toString() ?? '';
      if ((optionsByAthlete[athleteId] ?? []).contains(objective)) {
        selected[athleteId] = objective;
      }
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text('تخصيص التدريب: ${exercise['exercise_name']}'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('اختر المصارعين الذين سيؤدون هذا التدريب بصورة فردية، ثم اربط كل مصارع بهدفه الفردي المسجل في البرنامج.'),
                  const SizedBox(height: 8),
                  ...roster.map((athlete) {
                    final athleteId = athlete['id'] as int;
                    final options = optionsByAthlete[athleteId] ?? <String>[];
                    if (options.isEmpty) {
                      return ListTile(
                        dense: true,
                        title: Text(athlete['name']?.toString() ?? 'مصارع'),
                        subtitle: const Text('لا توجد أهداف فردية مسجلة لهذا المصارع'),
                        leading: const Icon(Icons.person_outline, color: Colors.grey),
                      );
                    }
                    final checked = selected.containsKey(athleteId);
                    final value = selected[athleteId];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: checked,
                          title: Text(athlete['name']?.toString() ?? 'مصارع'),
                          subtitle: Text('الأهداف الفردية المتاحة: ${options.join('، ')}'),
                          onChanged: (enabled) => setDialog(() {
                            if (enabled == true) {
                              selected[athleteId] = options.first;
                            } else {
                              selected.remove(athleteId);
                            }
                          }),
                        ),
                        if (checked)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 42, bottom: 8),
                            child: DropdownButtonFormField<String>(
                              value: options.contains(value) ? value : options.first,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'الهدف الفردي المرتبط بهذا التدريب',
                                border: OutlineInputBorder(),
                              ),
                              items: options.map((item) => DropdownMenuItem(
                                value: item, child: Text(item, overflow: TextOverflow.ellipsis),
                              )).toList(),
                              onChanged: (next) {
                                if (next != null) setDialog(() => selected[athleteId] = next);
                              },
                            ),
                          ),
                        const Divider(height: 1),
                      ],
                    );
                  }),
                  const SizedBox(height: 8),
                  const Text('المصارعون غير المحددين سيظلون خارج هذا التخصيص. إلغاء جميع الاختيارات يعيد التدريب إلى نطاق الوحدة المشترك.',
                    style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected.isNotEmpty || current.isNotEmpty),
              child: const Text('حفظ التخصيص'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      try {
        await AppDatabase.instance.setSessionExerciseAthleteAssignments(
          exerciseRowId, selected,
        );
        var generatedCount = 0;
        String? regenerationError;
        if (selected.isNotEmpty) {
          try {
            generatedCount = await _regenerateIndividualExerciseDoses(
              programId: programId,
              unit: unit,
              exercise: exercise,
              objectivesByAthlete: selected,
            );
          } catch (error) {
            regenerationError = error.toString();
          }
        }
        if (mounted) setState(_load);
        _message(selected.isEmpty
            ? 'تم إلغاء التخصيص الفردي وإعادة التدريب إلى نطاق الوحدة المشترك.'
            : regenerationError != null
                ? 'تم حفظ التخصيص، لكن تعذر توليد الجرعات الجديدة: $regenerationError'
                : generatedCount == selected.length
                    ? 'تم حفظ التخصيص وتوليد مقترحات جرعات جديدة لـ $generatedCount مصارع. راجعها واعتمدها قبل التنفيذ.'
                    : 'تم حفظ التخصيص. تولدت مقترحات لـ $generatedCount من ${selected.length} مصارع؛ راجع بيانات الزمن والفئة والجرعات الناقصة قبل التنفيذ.');
      } catch (e) {
        _message('تعذر حفظ التخصيص الفردي: $e');
      }
    }
  }

  Future<void> _moveSessionExercise(Map<String,Object?> unit, int from, int to) async {
    try {
      await AppDatabase.instance.moveSessionExercise(unit['id'] as int, from, to);
      if (mounted) setState(_load);
    } catch (e) { _message('تعذر تغيير ترتيب التدريب: $e'); }
  }

  int? _exerciseDurationSeconds(Map<String, Object?> exercise) {
    final sets = (exercise['sets'] as num?)?.toInt();
    final work = (exercise['work_seconds'] as num?)?.toInt();
    final rest = (exercise['rest_seconds'] as num?)?.toInt();
    if (sets == null || sets < 1 || work == null || work < 1 || rest == null || rest < 0) return null;
    return sets * work + (sets - 1) * rest;
  }

  double? _restPercentage(Map<String, Object?> exercise) {
    final work = (exercise['work_seconds'] as num?)?.toDouble();
    final rest = (exercise['rest_seconds'] as num?)?.toDouble();
    if (work == null || work <= 0 || rest == null || rest < 0) return null;
    return rest / (work + rest) * 100;
  }

  Widget _unitExerciseSummary(List<Map<String, Object?>> exercises, Map<String,Object?> unit) {
    final counts = <String, int>{};
    for (final exercise in exercises) {
      final category = exercise['category']?.toString() ?? 'غير مصنف';
      counts[category] = (counts[category] ?? 0) + 1;
    }
    final missingObjective = exercises.where((e) =>
      e['objective_link']?.toString().trim().isNotEmpty != true).length;
    final missingSituation = exercises.where((e) =>
      e['wrestling_situation']?.toString().trim().isNotEmpty != true).length;
    final missingFocus = exercises.where((e) =>
      e['technical_focus']?.toString().trim().isNotEmpty != true).length;
    final hasGaps = missingObjective + missingSituation + missingFocus > 0;
    final durations = exercises.map(_exerciseDurationSeconds).toList();
    final allocatedDurations = exercises.map((e) => (e['allocated_seconds'] as num?)?.toInt()).toList();
    final hasAllocatedSchedule = allocatedDurations.every((value) => value != null && value > 0);
    final allocatedTotal = allocatedDurations.whereType<int>().fold<int>(0, (sum, value) => sum + value);
    final mainExercises = exercises.where((e) => (e['section']?.toString() ?? 'الجزء الرئيسي') == 'الجزء الرئيسي').toList();
    final allDosesComplete = mainExercises.isNotEmpty && mainExercises.every((e) =>
      _exerciseDurationSeconds(e) != null &&
      (e['reps']?.toString().trim().isNotEmpty ?? false) &&
      (e['intensity']?.toString().trim().isNotEmpty ?? false));
    final totalSeconds = durations.whereType<int>().fold<int>(0, (sum, value) => sum + value);
    final targetSeconds = ((unit['duration_minutes'] as num?)?.toInt() ?? 0) * 60;
    final sectionSeconds = <String,int>{'الإحماء':0,'الجزء الرئيسي':0,'التهدئة':0};
    final sectionCounts = <String,int>{'الإحماء':0,'الجزء الرئيسي':0,'التهدئة':0};
    for (final exercise in exercises) {
      final section = exercise['section']?.toString() ?? 'الجزء الرئيسي';
      final allocated = (exercise['allocated_seconds'] as num?)?.toInt();
      sectionSeconds[section] = (sectionSeconds[section] ?? 0) +
          (allocated ?? _exerciseDurationSeconds(exercise) ?? 0);
      sectionCounts[section] = (sectionCounts[section] ?? 0) + 1;
    }
    final segmentValues = <String,int?>{
      'الإحماء':(unit['warmup_minutes'] as num?)?.toInt(),
      'الجزء الرئيسي':(unit['main_minutes'] as num?)?.toInt(),
      'التهدئة':(unit['cooldown_minutes'] as num?)?.toInt(),
    };
    final hasAnySegment = segmentValues.values.any((value) => value != null);
    var effectiveSeconds = hasAllocatedSchedule ? allocatedTotal : totalSeconds;
    var sectionTimingMatches = true;
    if (hasAnySegment) {
      if (segmentValues.values.any((value) => value == null || value! <= 0) ||
          segmentValues.values.fold<int>(0, (sum, value) => sum + (value ?? 0)) * 60 != targetSeconds) {
        sectionTimingMatches = false;
      } else {
        for (final entry in segmentValues.entries) {
          final expected = entry.value! * 60;
          final count = sectionCounts[entry.key] ?? 0;
          if (count > 0) {
            if (sectionSeconds[entry.key] != expected) sectionTimingMatches = false;
          } else {
            sectionTimingMatches = false;
          }
        }
      }
    }
    final timingMatches = hasAllocatedSchedule
        ? sectionTimingMatches && effectiveSeconds == targetSeconds
        : allDosesComplete && sectionTimingMatches && effectiveSeconds == targetSeconds;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ملخص الوحدة: ${exercises.length} تدريب',
            style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(hasAllocatedSchedule
            ? 'الزمن المخصص للأجزاء والتدريبات: ${effectiveSeconds ~/ 60} د و${effectiveSeconds % 60} ث / ${targetSeconds ~/ 60} د • زمن العمل والراحة الفعلي المسجل للجزء الرئيسي: ${totalSeconds ~/ 60} د و${totalSeconds % 60} ث'
            : 'زمن الجرعات المسجل: ${totalSeconds ~/ 60} د و${totalSeconds % 60} ث • الزمن المحتسب للوحدة: ${effectiveSeconds ~/ 60} د و${effectiveSeconds % 60} ث / ${targetSeconds ~/ 60} د'),
          Text(timingMatches
            ? (allDosesComplete ? 'التوزيع الزمني مطابق تمامًا، وجرعات الجزء الرئيسي مكتملة.' : 'التوزيع الزمني المخصص مطابق تمامًا؛ ما زالت بعض جرعات الجزء الرئيسي تحتاج مراجعة المدرب.')
            : (hasAllocatedSchedule ? 'توجد فجوة في الزمن المخصص بين أجزاء الوحدة.' : (allDosesComplete ? 'الفرق الزمني: ${(targetSeconds-totalSeconds).abs()} ثانية — يجب ضبط الجرعات.' : 'توجد جرعات ناقصة؛ أكمل المجموعات والتكرارات والعمل والراحة والشدة للتدريبات الرئيسية.')),
            style: TextStyle(fontWeight: FontWeight.w600,
              color: timingMatches ? Colors.green : Colors.deepOrange)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 4, children: counts.entries.map((entry) =>
            Chip(label: Text('${entry.key}: ${entry.value}'))).toList()),
          const Divider(),
          Text(hasGaps ? 'بيانات وصفية تحتاج إلى استكمال:' : 'اكتملت البيانات الوصفية الأساسية للتدريبات.'),
          if (missingObjective > 0)
            Text('• ${missingObjective} تدريب دون ارتباط واضح بهدف الوحدة'),
          if (missingSituation > 0)
            Text('• ${missingSituation} تدريب دون تحديد الموقف المصارعي'),
          if (missingFocus > 0)
            Text('• ${missingFocus} تدريب دون تحديد التركيز الفني'),
          const Text('زمن التدريب = المجموعات × زمن العمل + (المجموعات − 1) × الراحة. تُحتسب أزمنة الإحماء والتهدئة النصية ضمن زمن الوحدة عند تحديد توزيع الأجزاء، بينما يجب أن تغطي تدريبات الجزء الرئيسي زمنه كاملًا. نسبة الراحة = الراحة ÷ (العمل + الراحة) × 100%.',
            style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
        ]),
      ),
    );
  }
  Widget _approvalHistoryPanel(String entityType, int entityId) {
    return FutureBuilder<List<Map<String,Object?>>>(
      future: AppDatabase.instance.getTrainingApprovalHistory(
        entityType: entityType, entityId: entityId),
      builder: (context, snapshot) {
        final rows = snapshot.data ?? [];
        if (snapshot.connectionState != ConnectionState.done || rows.isEmpty) {
          return const SizedBox.shrink();
        }
        return ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('أرشيف نسخ الاعتماد السابقة (${rows.length})'),
          subtitle: const Text('نسخ تاريخية للمحتوى الذي أقر المدرب اعتماده'),
          children: rows.map((row) => Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('المدرب: ${row['coach_name']}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('تاريخ الاعتماد: ${row['approved_at']}'),
                Text('إقرار القراءة: ${row['acknowledged_read'] == 1 ? 'نعم' : 'لا'} • تحمل المسؤولية: ${row['accepted_responsibility'] == 1 ? 'نعم' : 'لا'}'),
                Text(row['declaration_text']?.toString() ?? ''),
                TextButton.icon(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('نسخة المحتوى وقت الاعتماد'),
                      content: SizedBox(width: double.maxFinite,
                        child: SingleChildScrollView(
                          child: SelectableText(row['content_snapshot']?.toString() ?? ''),
                        )),
                      actions: [TextButton(onPressed: () => Navigator.pop(ctx),
                        child: const Text('إغلاق'))],
                    )),
                  icon: const Icon(Icons.history),
                  label: const Text('عرض النسخة المحفوظة'),
                ),
              ]),
            ),
          )).toList(),
        );
      },
    );
  }

  Future<void> _unitReviewDialog(Map<String,Object?> unit, String action) async {
    final coach = TextEditingController();
    final notes = TextEditingController();
    bool acknowledgedRead = false;
    bool acceptedResponsibility = false;
    final title = action == 'submit' ? 'إرسال الوحدة للمراجعة' : action == 'approve' ? 'اعتماد الوحدة التدريبية' : 'رفض الوحدة التدريبية';
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: coach, onChanged: (_) => setDialog(() {}), decoration: const InputDecoration(labelText: 'اسم المدرب المسؤول *')),
          if (action == 'approve') ...[
            const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text(
              'إقرار المدرب: أؤكد أنني قرأت الوحدة التدريبية وراجعت أهدافها وتدريباتها وجرعاتها وتوزيعها الزمني وملاحظات السلامة، وأتحمل مسؤولية قراري باعتمادها وتطبيقها.',
              style: TextStyle(fontWeight: FontWeight.w600))),
            CheckboxListTile(value: acknowledgedRead, controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero, title: const Text('أقر بأنني قرأت الوحدة وراجعت جميع تفاصيلها.'),
              onChanged: (value) => setDialog(() => acknowledgedRead = value ?? false)),
            CheckboxListTile(value: acceptedResponsibility, controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero, title: const Text('أوافق على اعتماد الوحدة وأتحمل مسؤولية قرار تطبيقها.'),
              onChanged: (value) => setDialog(() => acceptedResponsibility = value ?? false)),
          ],
          TextField(controller: notes, maxLines: 3,
            onChanged: (_) => setDialog(() {}),
            decoration: InputDecoration(labelText: action == 'reject' ? 'سبب الرفض المطلوب *' : 'ملاحظات المراجعة')),
        ])),
        actions: [
          TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
          FilledButton(
            onPressed: coach.text.trim().isNotEmpty &&
                (action != 'approve' || (acknowledgedRead && acceptedResponsibility)) &&
                (action != 'reject' || notes.text.trim().isNotEmpty)
                ? ()=>Navigator.pop(ctx,true) : null,
            child:Text(action == 'approve' ? 'أوافق وأعتمد الوحدة' : action == 'reject' ? 'تأكيد الرفض' : 'إرسال')),
        ],
      ),
    ));
    if (ok == true) {
      try {
        if (action == 'submit') {
          await AppDatabase.instance.submitTrainingSessionForReview(unit['id'] as int, coachName: coach.text, notes: notes.text);
          _message('تم إرسال الوحدة للمراجعة');
        } else {
          await AppDatabase.instance.reviewTrainingSession(unit['id'] as int,
            approve: action == 'approve', coachName: coach.text,
            acknowledgedRead: acknowledgedRead, acceptedResponsibility: acceptedResponsibility, notes: notes.text);
          _message(action == 'approve' ? 'تم اعتماد الوحدة بعد إقرار المدرب' : 'تم تسجيل رفض الوحدة');
        }
        if (mounted) setState(_load);
      } catch (e) { _message('تعذر إتمام مراجعة الوحدة: $e'); }
    }
    coach.dispose(); notes.dispose();
  }

  Future<void> _recordSessionLoad(
    Map<String, Object?> unit,
    Map<String, Object?> athlete,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AthleteResponseScreen(
          athleteId: athlete['id'] as int,
          programId: unit['program_id'] as int?,
          sessionId: unit['id'] as int,
          initialStage: 'post',
          plannedDurationMinutes: (unit['duration_minutes'] as num?)?.toInt(),
        ),
      ),
    );
    if (mounted) setState(_load);
  }

  String _recommendedNextIntensity(String previousIntensity, double averageRpe, double? targetRpe, {String? nextPhase}) {
    const levels = ['منخفض', 'متوسط', 'عالي', 'أقصى'];
    final currentIndex = levels.indexOf(_canonicalIntensity(previousIntensity));
    if (currentIndex < 0) return 'متوسط';
    final exceededTarget = targetRpe != null && averageRpe > targetRpe + 1;
    final belowTarget = targetRpe != null && averageRpe < targetRpe - 1;
    if (averageRpe >= 8 || exceededTarget) {
      final lower = levels[(currentIndex - 1).clamp(0, 3).toInt()];
      return lower == 'منخفض' && nextPhase != 'المرحلة الانتقالية' ? 'متوسط' : lower;
    }
    if (averageRpe <= 4 || belowTarget) {
      return levels[(currentIndex + 1).clamp(0, 3).toInt()];
    }
    final current = levels[currentIndex.clamp(0, 3).toInt()];
    return current == 'منخفض' && nextPhase != 'المرحلة الانتقالية' ? 'متوسط' : current;
  }

  Future<void> _applyLoadRecommendation(
    Map<String, Object?> completedUnit,
    Map<String, Object?> nextUnit,
    double averageRpe,
    String recommendedIntensity,
    int recordedAthletes,
    int totalAthletes,
  ) async {
    if (recordedAthletes != totalAthletes || totalAthletes == 0) {
      _message('لا يمكن اعتماد توصية قبل تسجيل RPE لجميع مصارعي البرنامج.');
      return;
    }
    String selected = recommendedIntensity;
    final options = <String>{recommendedIntensity, _canonicalIntensity(nextUnit['intensity']?.toString())}.toList();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('اعتماد توصية شدة الوحدة التالية'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('شدة الوحدة المنفذة: ${completedUnit['intensity']}'),
          Text('متوسط RPE: ${averageRpe.toStringAsFixed(1)} / 10 ($recordedAthletes من $totalAthletes مصارع)'),
          Text('التوصية المحسوبة: $recommendedIntensity'),
          const SizedBox(height: 8),
          const Text('التوصية استرشادية؛ لا تتغير الشدة إلا باختيار المدرب وتأكيده.'),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: selected,
            decoration: const InputDecoration(labelText: 'الشدة التي يعتمدها المدرب'),
            items: options.map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
            onChanged: (value) => setDialog(() => selected = value ?? selected),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رفض')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('اعتماد التعديل')),
        ],
      )),
    );
    if (accepted != true) {
      _message('لم يتم تغيير شدة الوحدة التالية.');
      return;
    }
    try {
      await AppDatabase.instance.updateTrainingSessionIntensity(
        id: nextUnit['id'] as int,
        intensity: selected,
        coachNote: 'اعتماد المدرب بعد الوحدة ${completedUnit['id']}؛ شدة السابقة ${completedUnit['intensity']}؛ متوسط RPE ${averageRpe.toStringAsFixed(1)}/10 ($recordedAthletes/$totalAthletes).',
      );
      _message('تم تسجيل اختيار المدرب وتحديث شدة الوحدة التالية؛ يلزم تنفيذها بعد التعديل.');
      if (mounted) setState(_load);
    } catch (e) {
      _message('تعذر حفظ قرار المدرب: $e');
    }
  }

  Widget _unitExecutionPanel(Map<String, Object?> unit, Map<String, Object?>? nextUnit) {
    if ((unit['completed'] as int? ?? 0) != 1) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Text(
          'بعد تنفيذ الوحدة وتسجيلها كمكتملة، يمكنك إدخال RPE والمدة الفعلية لكل مصارع.',
          style: TextStyle(color: Colors.blueGrey),
        ),
      );
    }
    final programId = unit['program_id'] as int;
    final sessionId = unit['id'] as int;
    return FutureBuilder<List<Map<String, Object?>>>(
      future: AppDatabase.instance.getTrainingProgramAthletes(programId),
      builder: (context, athletesSnap) {
        if (athletesSnap.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        if (athletesSnap.hasError) {
          return Text('تعذر تحميل مصارعي البرنامج: ${athletesSnap.error}');
        }
        final athletes = athletesSnap.data ?? [];
        if (athletes.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Text('لا يوجد مصارعون مرتبطون بهذا البرنامج.'),
          );
        }
        return FutureBuilder<List<Map<String, Object?>>>(
          future: AppDatabase.instance.getSessionTrainingLoads(sessionId),
          builder: (context, loadsSnap) {
            if (loadsSnap.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (loadsSnap.hasError) {
              return Text('تعذر تحميل سجلات الجهد: ${loadsSnap.error}');
            }
            final loads = <int, Map<String, Object?>>{
              for (final row in loadsSnap.data ?? [])
                row['athlete_id'] as int: row,
            };
            return Card(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'استجابة ما بعد الوحدة — تسجيل موحد لكل مصارع',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    ...athletes.map((athlete) {
                      final athleteId = athlete['id'] as int;
                      final load = loads[athleteId];
                      final recorded = load != null;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(athlete['name']?.toString() ?? 'مصارع'),
                        subtitle: Text(recorded
                            ? 'تم تسجيل الاستجابة • الحمل الداخلي: ${(load['session_load'] as num).toStringAsFixed(1)} AU'
                            : 'لم تُسجل استجابة ما بعد الوحدة بعد'),
                        trailing: TextButton(
                          onPressed: () => _recordSessionLoad(unit, athlete),
                          child: Text(recorded ? 'عرض/تعديل الاستجابة' : 'تسجيل الاستجابة'),
                        ),
                      );
                    }),
                    if (nextUnit != null) ...[
                      const Divider(),
                      Builder(builder: (context) {
                        final rpeValues = loads.values.map((row) => (row['rpe'] as num).toDouble()).toList();
                        final averageRpe = rpeValues.isEmpty ? 0.0 : rpeValues.reduce((a,b) => a+b) / rpeValues.length;
                        final completeRoster = rpeValues.length == athletes.length;
                        final targetRpe = (unit['target_rpe'] as num?)?.toDouble();
                        final recommended = _recommendedNextIntensity(
                          unit['intensity']?.toString() ?? 'متوسط',
                          averageRpe,
                          targetRpe,
                          nextPhase: nextUnit['phase']?.toString(),
                        );
                        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          const Text('توصية شدة حمل الوحدة التالية', style: TextStyle(fontWeight: FontWeight.bold)),
                          Text('الوحدة السابقة: ${unit['intensity']} • الوحدة التالية حاليًا: ${nextUnit['intensity']}'),
                          Text('متوسط RPE المسجل: ${averageRpe.toStringAsFixed(1)} / 10 من ${rpeValues.length} مصارع'),
                          if (targetRpe != null) Text('RPE المستهدف للوحدة السابقة: ${targetRpe.toStringAsFixed(1)} / 10'),
                          Text('الشدة المقترحة للوحدة التالية: $recommended'),
                          if (!completeRoster)
                            Text('متبقي تسجيل RPE لـ ${athletes.length - rpeValues.length} مصارع؛ لن تتاح الموافقة على التوصية قبل اكتمال التسجيل.',
                              style: const TextStyle(fontSize: 12, color: Colors.deepOrange))
                          else
                            FilledButton.tonalIcon(
                              onPressed: () => _applyLoadRecommendation(
                                unit, nextUnit, averageRpe, recommended, rpeValues.length, athletes.length,
                              ),
                              icon: const Icon(Icons.check),
                              label: const Text('مراجعة واعتماد شدة الوحدة التالية'),
                            ),
                        ]);
                      }),
                    ],
                    const Divider(),
                    const Text(
                      'الحمل الداخلي = RPE الفعلي × مدة الوحدة الفعلية بالدقائق. '
                      'تُحفظ الاستجابة منفصلة لكل مصارع.',
                      style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'تعتمد التوصية على شدة الوحدة المنفذة ومتوسط RPE؛ ويظل اعتماد الشدة وتغييرها بقرار المدرب. لا يرفع النظام التوصية تلقائيًا إلى الشدة القصوى.',
                      style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _unitReviewPanel(Map<String,Object?> unit) {
    final status = unit['review_status']?.toString() ?? 'draft';
    const labels = {'draft':'مسودة — لم تُرسل للمراجعة','pending_review':'قيد مراجعة المدرب','approved':'معتمدة من المدرب','rejected':'مرفوضة — تحتاج إلى تعديل'};
    final approvedBy = unit['approved_by']?.toString();
    final approvedAt = unit['approved_at']?.toString();
    return Card(margin: const EdgeInsets.fromLTRB(10, 0, 10, 8), child: Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('اعتماد الوحدة: ${labels[status] ?? status}', style: const TextStyle(fontWeight: FontWeight.bold)),
      if (status == 'approved') Text('اعتمدها: ${approvedBy ?? '—'} • ${approvedAt == null ? '—' : _date(DateTime.parse(approvedAt).toLocal())}'),
      if ((unit['review_notes']?.toString().trim().isNotEmpty ?? false)) Text('ملاحظات: ${unit['review_notes']}'),
      Wrap(spacing: 8, runSpacing: 4, children: [
        if (status != 'pending_review' && status != 'approved') OutlinedButton.icon(onPressed:()=>_unitReviewDialog(unit,'submit'), icon:const Icon(Icons.send), label:const Text('إرسال للمراجعة')),
        if (status == 'pending_review') ...[
          FilledButton.icon(onPressed:()=>_unitReviewDialog(unit,'approve'), icon:const Icon(Icons.verified), label:const Text('اعتماد المدرب')),
          OutlinedButton.icon(onPressed:()=>_unitReviewDialog(unit,'reject'), icon:const Icon(Icons.close), label:const Text('رفض')),
        ],
      ]),
      _approvalHistoryPanel('session', unit['id'] as int),
      FutureBuilder<List<Map<String,Object?>>>(future:AppDatabase.instance.getTrainingSessionReviews(unit['id'] as int), builder:(context,snap) {
        final history = snap.data ?? [];
        if (history.isEmpty) return const SizedBox.shrink();
        return ExpansionTile(tilePadding: EdgeInsets.zero, title:Text('سجل المراجعة (${history.length})'), children:history.map((r)=>ListTile(dense:true,
          title:Text('${r['action'] == 'submitted' ? 'إرسال للمراجعة' : r['action'] == 'approved' ? 'اعتماد' : r['action'] == 'rejected' ? 'رفض' : 'إلغاء اعتماد'} — ${r['coach_name']}'),
          subtitle:Text('${r['created_at']}${(r['notes']?.toString().isNotEmpty ?? false) ? ' • ${r['notes']}' : ''}'))).toList());
      }),
      const Text('أي تعديل على تدريبات الوحدة أو ترتيبها أو جرعاتها يلغي الاعتماد السابق تلقائيًا.', style: TextStyle(fontSize:12, color:Colors.blueGrey)),
    ])));
  }

  Map<String, String>? _timeRow(String raw) {
    var line = raw.trim();
    line = line.replaceFirst(RegExp(r'^[•\-]+\s*'), '').trim();
    final colon = line.indexOf(':');
    if (colon < 1) return null;
    final label = line.substring(0, colon).trim();
    final value = line.substring(colon + 1).trim();
    final minutesMatch = RegExp(r'([0-9٠-٩]+(?:[.,٫][0-9٠-٩]+)?)\s*دقيقة').firstMatch(value);
    if (minutesMatch == null) return null;
    String normalizeNumber(String input) => input
        .replaceAll('٠','0').replaceAll('١','1').replaceAll('٢','2')
        .replaceAll('٣','3').replaceAll('٤','4').replaceAll('٥','5')
        .replaceAll('٦','6').replaceAll('٧','7').replaceAll('٨','8')
        .replaceAll('٩','9').replaceAll('٫','.').replaceAll(',', '.');
    final minutes = normalizeNumber(minutesMatch.group(1)!);
    final percentMatch = RegExp(r'\(([^()]*)\)').firstMatch(value);
    final percent = percentMatch?.group(1)?.trim() ?? '—';
    if (double.tryParse(minutes) == null) return null;
    return {'label': label, 'minutes': minutes, 'percent': percent};
  }

  Widget _timeDistributionTable(String title, List<String> lines) {
    final rows = lines.map(_timeRow).whereType<Map<String, String>>().toList();
    if (rows.isEmpty) {
      final raw = lines.map((line) => line.trim()).where((line) => line.isNotEmpty).toList();
      return Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(raw.isEmpty
              ? 'بيانات هذا القسم غير موجودة في وصف البرنامج المحفوظ.'
              : raw.join('\\n'),
              textAlign: TextAlign.right),
          ]),
        ),
      );
    }
    final totalMinutes = rows.fold<double>(0, (sum, row) => sum + (double.tryParse(row['minutes'] ?? '') ?? 0));
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          ...rows.map((row) => Container(
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.45),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(width: 135, child: Text(row['label']!, textAlign: TextAlign.right, softWrap: true)),
                Text('${row['minutes']} دقيقة', style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(row['percent']!, style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          )),
          const Divider(),
          Text('الإجمالي: ${totalMinutes.toStringAsFixed(2)} دقيقة • 100%',
            textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
      ),
    );
  }

  Widget _buildProgramTimeSummary(List<String> lines) {
    const headings = <String, String>{
      'أجزاء الوحدات:': 'أجزاء البرنامج',
      'أنواع الإعداد داخل الجزء الرئيسي:': 'أنواع الإعداد',
      'المراحل التدريبية:': 'المراحل التدريبية',
      'تصنيفات الإعداد داخل كل مرحلة:': 'داخل كل مرحلة',
      'مراجعة تموج الأحمال الأسبوعي المرتبطة بجرعات الوحدات:': 'مراجعة تموج الأحمال الأسبوعي',
    };
    final groups = <String, List<String>>{for (final name in headings.values) name: <String>[]};
    final phaseRows = <String, List<String>>{};
    final metadata = <String>[];
    String? active;
    String? phase;
    for (final line in lines) {
      final normalizedLine = line.trim();
      final heading = headings[normalizedLine];
      if (heading != null) { active = heading; phase = null; continue; }
      if (active == null) {
        if (normalizedLine.startsWith('عدد الوحدات التدريبية:') || normalizedLine.startsWith('إجمالي البرنامج:')) metadata.add(normalizedLine);
      } else if (active == 'داخل كل مرحلة') {
        if (normalizedLine.startsWith('•') || normalizedLine.startsWith('-')) {
          if (phase != null) phaseRows.putIfAbsent(phase, () => <String>[]).add(normalizedLine);
        } else if (normalizedLine.isNotEmpty) { phase = normalizedLine; }
      } else {
        groups[active]!.add(normalizedLine);
      }
    }
    final weeklyReviewRows = groups['مراجعة تموج الأحمال الأسبوعي']!;
    final parsedRows = groups.entries
        .where((entry) => entry.key != 'مراجعة تموج الأحمال الأسبوعي')
        .any((entry) => entry.value.isNotEmpty) ||
        weeklyReviewRows.isNotEmpty || phaseRows.isNotEmpty;
    return Card(margin: const EdgeInsets.symmetric(vertical: 8), child: ExpansionTile(
      initiallyExpanded: true, leading: const Icon(Icons.pie_chart_outline),
      title: const Text('التوزيع الزمني الإجمالي للبرنامج التدريبي'),
      subtitle: const Text('توزيع الدقائق والنسب على أجزاء البرنامج ومراحله وأنواع الإعداد'),
      children: [Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final line in metadata) Text(line, style: const TextStyle(fontWeight: FontWeight.w600)),
        if (parsedRows) ...[
          _timeDistributionTable('أجزاء البرنامج', groups['أجزاء البرنامج']!),
          _timeDistributionTable('المراحل التدريبية', groups['المراحل التدريبية']!),
          _timeDistributionTable('أنواع الإعداد', groups['أنواع الإعداد']!),
          if (phaseRows.isNotEmpty) const Padding(padding: EdgeInsets.only(top: 8), child: Text('أنواع الإعداد داخل كل مرحلة', style: TextStyle(fontWeight: FontWeight.bold))),
          for (final entry in phaseRows.entries) _timeDistributionTable(entry.key, entry.value),
          if (weeklyReviewRows.isNotEmpty)
            Card(
              margin: const EdgeInsets.only(top: 10),
              child: ExpansionTile(
                initiallyExpanded: false,
                leading: const Icon(Icons.waves),
                title: const Text('مراجعة تموج الأحمال الأسبوعي'),
                subtitle: const Text('فحص وصفي لتوزيع الشدة ومدى توافقها مع بيانات جرعات التدريبات'),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final row in weeklyReviewRows)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(row, textAlign: TextAlign.start),
                          ),
                        const Text(
                          'تنبيه: هذا الفحص تنظيمي وصفي قائم على أعداد الوحدات والتدريبات المسجلة، وليس قياسًا للحمل الفسيولوجي.',
                          style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ] else
          _timeDistributionTable('بيانات التوزيع الزمني المحفوظة', lines),
      ]))],
    ));
  }
  Widget _coachResponsibilityNotice(String scope) => Card(
    margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Text(
        'تنبيه مسؤولية: المدرب المسؤول عن $scope والبرنامج يتحمل مسؤولية التأكد من ملاءمة الأهداف والتدريبات والجرعات والشدة والتوزيع الزمني للمصارعين، والالتزام بإجراءات السلامة قبل التطبيق.',
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.deepOrange),
      ),
    ),
  );

  Future<void> _programReviewDialog(Map<String,Object?> program, String action) async {
    final coach = TextEditingController();
    final notes = TextEditingController();
    bool acknowledgedRead = false;
    bool acceptedResponsibility = false;
    final title = action == 'submit' ? 'إرسال البرنامج للمراجعة' :
      action == 'approve' ? 'اعتماد البرنامج التدريبي' : 'رفض البرنامج التدريبي';
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: coach, onChanged: (_) => setDialog(() {}), decoration: const InputDecoration(labelText: 'اسم المدرب المسؤول *')),
          if (action == 'approve') ...[
            const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text(
              'إقرار المدرب: أؤكد أنني قرأت البرنامج التدريبي وراجعت أهدافه ومراحله وخطته ووحداته التابعة، وأتحمل مسؤولية قراري باعتماده وتطبيقه.',
              style: TextStyle(fontWeight: FontWeight.w600))),
            CheckboxListTile(value: acknowledgedRead, controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero, title: const Text('أقر بأنني قرأت البرنامج وراجعت جميع وحداته.'),
              onChanged: (value) => setDialog(() => acknowledgedRead = value ?? false)),
            CheckboxListTile(value: acceptedResponsibility, controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero, title: const Text('أوافق على اعتماد البرنامج وأتحمل مسؤولية قرار تطبيقه.'),
              onChanged: (value) => setDialog(() => acceptedResponsibility = value ?? false)),
          ],
          TextField(controller: notes, maxLines: 3,
            onChanged: (_) => setDialog(() {}),
            decoration: InputDecoration(labelText: action == 'reject' ? 'سبب الرفض المطلوب *' : 'ملاحظات المراجعة')),
        ])),
        actions: [
          TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
          FilledButton(
            onPressed: coach.text.trim().isNotEmpty &&
                (action != 'approve' || (acknowledgedRead && acceptedResponsibility)) &&
                (action != 'reject' || notes.text.trim().isNotEmpty)
                ? ()=>Navigator.pop(ctx,true) : null,
            child:Text(action == 'approve' ? 'أوافق وأعتمد البرنامج' : action == 'reject' ? 'تأكيد الرفض' : 'إرسال')),
        ],
      ),
    ));
    if (ok == true) {
      try {
        if (action == 'submit') {
          await AppDatabase.instance.submitTrainingProgramForReview(program['id'] as int,
            coachName: coach.text, notes: notes.text);
          _message('تم إرسال البرنامج للمراجعة');
        } else {
          await AppDatabase.instance.reviewTrainingProgram(program['id'] as int,
            approve: action == 'approve', coachName: coach.text,
            acknowledgedRead: acknowledgedRead, acceptedResponsibility: acceptedResponsibility, notes: notes.text);
          _message(action == 'approve' ? 'تم اعتماد البرنامج بعد إقرار المدرب' : 'تم تسجيل رفض البرنامج');
        }
        if (mounted) setState(_load);
      } catch (e) { _message('تعذر إتمام مراجعة البرنامج: $e'); }
    }
    coach.dispose(); notes.dispose();
  }

  Widget _programReviewPanel(Map<String,Object?> program) {
    final status = program['review_status']?.toString() ?? 'draft';
    const labels = {'draft':'مسودة — لم ترسل للمراجعة',
      'pending_review':'قيد مراجعة المدرب','approved':'معتمد من المدرب',
      'rejected':'مرفوض — يحتاج إلى تعديل'};
    final approvedBy = program['approved_by']?.toString();
    final approvedAt = program['approved_at']?.toString();
    return Card(margin: const EdgeInsets.fromLTRB(8, 8, 8, 10), child: Padding(
      padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('اعتماد البرنامج: ${labels[status] ?? status}',
          style: const TextStyle(fontWeight: FontWeight.bold)),
        if (status == 'approved') Text('اعتمده: ${approvedBy ?? '—'} • ${approvedAt == null ? '—' : _date(DateTime.parse(approvedAt).toLocal())}'),
        if ((program['review_notes']?.toString().trim().isNotEmpty ?? false))
          Text('ملاحظات: ${program['review_notes']}'),
        Wrap(spacing: 8, runSpacing: 4, children: [
          if (status != 'pending_review' && status != 'approved')
            OutlinedButton.icon(onPressed:()=>_programReviewDialog(program,'submit'),
              icon:const Icon(Icons.send),label:const Text('إرسال البرنامج للمراجعة')),
          if (status == 'pending_review') ...[
            FilledButton.icon(onPressed:()=>_programReviewDialog(program,'approve'),
              icon:const Icon(Icons.verified),label:const Text('اعتماد المدرب')),
            OutlinedButton.icon(onPressed:()=>_programReviewDialog(program,'reject'),
              icon:const Icon(Icons.close),label:const Text('رفض')),
          ],
        ]),
        _approvalHistoryPanel('program', program['id'] as int),
        FutureBuilder<List<Map<String,Object?>>>(future:AppDatabase.instance.getTrainingProgramReviews(program['id'] as int),
          builder:(context,snap) {
            final history = snap.data ?? [];
            if (history.isEmpty) return const SizedBox.shrink();
            return ExpansionTile(tilePadding: EdgeInsets.zero,
              title:Text('سجل مراجعة البرنامج (${history.length})'),
              children:history.map((r)=>ListTile(dense:true,
                title:Text('${r['action'] == 'submitted' ? 'إرسال للمراجعة' : r['action'] == 'approved' ? 'اعتماد' : r['action'] == 'rejected' ? 'رفض' : 'إلغاء اعتماد'} — ${r['coach_name']}'),
                subtitle:Text('${r['created_at']}${(r['notes']?.toString().isNotEmpty ?? false) ? ' • ${r['notes']}' : ''}'))).toList());
          }),
        const Text('لا يعتمد البرنامج إلا بعد اعتماد جميع وحداته. وأي إضافة أو حذف أو إعادة مراجعة لوحدة تابعة تلغي اعتماد البرنامج تلقائيًا.',
          style: TextStyle(fontSize:12,color:Colors.blueGrey)),
      ]),
    ));
  }

  Future<void> _deleteProgram(Map<String,Object?> p) async {
    final yes = await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('حذف البرنامج'),content:Text('سيتم حذف البرنامج «' + (p['name'] as String) + '» ووحداته التابعة. هل تريد المتابعة؟'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حذف'))]));
    if (yes == true) { await AppDatabase.instance.deleteTrainingProgram(p['id'] as int); if(mounted)setState(_load); }
  }

  Future<void> _toggle(Map<String,Object?> unit, bool value) async {
    try {
      await AppDatabase.instance.updateTrainingSessionStatus(unit['id'] as int, completed:value);
      if(mounted)setState(_load);
    } catch (e) {
      _message(e.toString().replaceFirst('Bad state: ', ''));
    }
  }

  Future<void> _openPlanBuilder() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => TrainingPlanBuilderScreen()),
    );
    if (created == true && mounted) setState(_load);
  }

  Future<void> _openDemoModels() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const DemoTrainingModelsScreen()),
    );
  }

  Widget _demoModelsEntry() => Card(
    child: ListTile(
      leading: const CircleAvatar(child: Icon(Icons.science_outlined)),
      title: const Text('النماذج التدريبية التجريبية',
        style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('استعرض لاعبين افتراضيين وأهدافًا وبرامج ووحدات وتدريبات مقترحة للتعرف على طريقة عمل التطبيق.'),
      trailing: const Icon(Icons.chevron_left),
      onTap: _openDemoModels,
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('البرامج والوحدات التدريبية')),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: FilledButton.icon(
        onPressed: _openPlanBuilder,
        icon: const Icon(Icons.auto_awesome),
        label: const Text('إنشاء برنامج سريع'),
      ),
    ),
    body: FutureBuilder<List<Map<String,Object?>>>(future:programs,builder:(context,snap){
      if(snap.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(snap.hasError)return Center(child:Text('تعذر تحميل البرامج: ' + snap.error.toString()));
      final rows=snap.data ?? [];
      if(rows.isEmpty)return ListView(padding:const EdgeInsets.all(12),children:[_demoModelsEntry(),const Card(child:Padding(padding:EdgeInsets.all(14),child:Text('لا توجد برامج تدريبية حقيقية مسجلة بعد. يمكنك استعراض النماذج التجريبية للتعرف على آلية التطبيق.')))]);
      return ListView(padding:const EdgeInsets.fromLTRB(12,12,12,90),children:[
        _demoModelsEntry(),
        const Card(child:Padding(padding:EdgeInsets.all(12),child:Text('أنشئ البرنامج أولاً، ثم أضف وحداته وحدد المرحلة والهدف والزمن والشدة والمحتوى.'))),
        ...rows.map((p)=>Card(child:ExpansionTile(
          key:PageStorageKey('program-' + p['id'].toString()),
          leading:const Icon(Icons.calendar_month),
          title:Text(p['name'] as String,style:const TextStyle(fontWeight:FontWeight.bold)),
          subtitle:Text('البداية: ' + _date(DateTime.parse(p['start_date'] as String).toLocal()) + ' • ' + (p['season']?.toString() ?? 'بدون موسم')),
          childrenPadding:const EdgeInsets.fromLTRB(12,0,12,12),
          children:[
            if((p['objective'] as String?)?.isNotEmpty==true)
              Builder(builder: (context) {
                final objective = p['objective'] as String;
                const marker = 'التوزيع الزمني الإجمالي للبرنامج التدريبي (بالدقائق):';
                final markerIndex = objective.indexOf(marker);
                final baseObjective = markerIndex < 0 ? objective : objective.substring(0, markerIndex).trim();
                final timeSummary = markerIndex < 0
                    ? ''
                    : objective.substring(markerIndex).trim();
                // Older generated programs stored the line breaks as the
                // two literal characters "\\n". Normalize both formats.
                final summaryLines = timeSummary
                    .replaceAll(r'\n', '\n')
                    .split('\n')
                    .map((line) => line.trim())
                    .where((line) => line.isNotEmpty)
                    .toList();
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (baseObjective.isNotEmpty)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text('الهدف: $baseObjective'),
                      ),
                    if (summaryLines.isNotEmpty) _buildProgramTimeSummary(summaryLines),
                  ],
                );
              }),
            _coachResponsibilityNotice('البرنامج التدريبي'),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => ProgramAssessmentScreen(
                    programId: p['id'] as int,
                    programName: p['name']?.toString() ?? 'البرنامج التدريبي',
                  ),
                )),
                icon: const Icon(Icons.compare_arrows),
                label: const Text('القياسات القبلية والبعدية ومقارنة النتائج'),
              ),
            ),
            TrainingCompatibilityPanel(programId: p['id'] as int),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final inserted = await AppDatabase.instance
                        .importApprovedDevelopmentTargetsToProgram(p['id'] as int);
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(inserted == 0
                          ? 'لا توجد عناصر تطوير معتمدة لهذا البرنامج حتى الآن'
                          : 'تم ربط $inserted عنصر تطوير اعتمده المدرب بأهداف البرنامج. راجع تغطية الأهداف قبل اعتماد البرنامج.'),
                    ));
                    if (mounted) setState(_load);
                  } catch (error) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('تعذر ربط عناصر التطوير: $error'),
                    ));
                  }
                },
                icon: const Icon(Icons.track_changes),
                label: const Text('إضافة عناصر التطوير المعتمدة من المدرب'),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => ProgramObjectiveCoverageScreen(program: p),
                )),
                icon: const Icon(Icons.assessment_outlined),
                label: const Text('متابعة أهداف البرنامج والقياسات المرتبطة'),
              ),
            ),
            Row(children:[
              Expanded(child:OutlinedButton.icon(onPressed:()=>_addSession(p),icon:const Icon(Icons.add),label:const Text('إضافة وحدة'))),
              IconButton(tooltip:'تعديل بيانات البرنامج',onPressed:()=>_editProgram(p),icon:const Icon(Icons.edit_outlined)),
              IconButton(tooltip:'حذف البرنامج',onPressed:()=>_deleteProgram(p),icon:const Icon(Icons.delete_outline,color:Colors.red)),
            ]),
            FutureBuilder<List<Map<String,Object?>>>(future:AppDatabase.instance.getTrainingSessions(p['id'] as int),builder:(context,units){
              if(units.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
              final list=units.data ?? [];
              if(list.isEmpty)return const Padding(padding:EdgeInsets.all(8),child:Text('لم تتم إضافة وحدات لهذا البرنامج بعد'));
              return Column(children:[
                if (list.isNotEmpty && list.every((unit) => (unit['completed'] as int? ?? 0) == 1))
                  Card(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: ListTile(
                      leading: const Icon(Icons.flag_circle),
                      title: const Text('اكتمل تنفيذ جميع وحدات البرنامج'),
                      subtitle: const Text('انتقل إلى تسجيل القياسات البعدية ومقارنة النتائج لكل مصارع.'),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => ProgramAssessmentScreen(
                          programId: p['id'] as int,
                          programName: p['name']?.toString() ?? 'البرنامج التدريبي',
                          initialStage: 'post',
                        ),
                      )),
                    ),
                  ),
                ...list.asMap().entries.map((unitEntry){
                 final unitIndex = unitEntry.key;
                 final u = unitEntry.value;
                 final nextUnit = unitIndex + 1 < list.length ? list[unitIndex + 1] : null;
                 return Card(child:ExpansionTile(
                   key:PageStorageKey('unit-card-${u['id']}'),
                   leading:CircleAvatar(child:Text('${unitIndex + 1}')),
                   title:Text('الوحدة التدريبية رقم ${unitIndex + 1}',style:const TextStyle(fontWeight:FontWeight.bold)),
                   subtitle:Text(_date(DateTime.parse(u['session_date'] as String).toLocal()) + ' • ' + (u['phase'] as String) + ' • الشدة: ' + (u['intensity'] as String)),
                   children:[Column(children:[
                ListTile(
                  isThreeLine:true,
                  leading:Icon((u['completed'] as int? ?? 0)==1 ? Icons.check_circle : Icons.radio_button_unchecked,color:(u['completed'] as int? ?? 0)==1 ? Colors.green : Colors.blueGrey),
                  title:Text(_date(DateTime.parse(u['session_date'] as String).toLocal()) + ' — ' + (u['phase'] as String)),
                  subtitle:Text((u['objective'] as String) + '\n' + u['duration_minutes'].toString() + ' دقيقة • شدة ' + (u['intensity'] as String) + '\n' + ((u['warmup_minutes'] != null && u['main_minutes'] != null && u['cooldown_minutes'] != null) ? 'الإحماء ${u['warmup_minutes']} د • الرئيسي ${u['main_minutes']} د • التهدئة ${u['cooldown_minutes']} د\n' : '') + (u['main_content'] as String)),
                  trailing:Wrap(children:[
                    IconButton(tooltip:'تعديل بيانات الوحدة',icon:const Icon(Icons.edit_outlined),onPressed:()=>_editSession(u)),
                    IconButton(tooltip:'حذف الوحدة',icon:const Icon(Icons.delete_outline),onPressed:()=>AppDatabase.instance.deleteTrainingSession(u['id'] as int).then((_){if(mounted)setState(_load);})),
                  ]),
                ),
                _coachResponsibilityNotice('الوحدة التدريبية'),
                FutureBuilder<List<Map<String,Object?>>>(future:AppDatabase.instance.getSessionExercises(u['id'] as int),builder:(context, exSnap) {
                  if (exSnap.connectionState != ConnectionState.done) return const LinearProgressIndicator();
                  if (exSnap.hasError) return Text('تعذر تحميل تدريبات الوحدة: ${exSnap.error}');
                  final attached = exSnap.data ?? [];
                  String normalizeSection(Object? value) {
                    final raw = (value?.toString() ?? '').trim().replaceAll('ـ', '');
                    if (raw.contains('إحم') || raw.contains('احم')) return 'الإحماء';
                    if (raw.contains('تهد')) return 'التهدئة';
                    if (raw.contains('رئيس') || raw.contains('أساس')) return 'الجزء الرئيسي';
                    return raw.isEmpty ? 'الجزء الرئيسي' : raw;
                  }
                  Widget sectionTable(String section) {
                    final rows = attached.where((item) => normalizeSection(item['section']) == section).toList();
                    if (rows.isEmpty) return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.info_outline, color: Colors.blueGrey),
                        title: Text('جدول $section'),
                        subtitle: const Text('لا توجد تدريبات مسجلة في هذا الجزء من الوحدة.'),
                      ),
                    );
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: ExpansionTile(
                        initiallyExpanded: true,
                        title: Text('جدول $section (${rows.length} تدريب)'),
                        childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                        children: rows.asMap().entries.map((entry) {
                          final item = entry.value;
                          final seconds = (item['allocated_seconds'] as num?)?.toInt();
                          final time = seconds == null ? 'غير محدد' : '${seconds ~/ 60} دقيقة و${seconds % 60} ثانية';
                          return Container(
                            width: double.infinity,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Theme.of(context).dividerColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text('${entry.key + 1}. ${item['exercise_name']?.toString() ?? 'تدريب بدون اسم'}',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                const SizedBox(height: 5),
                                Text('التصنيف: ${item['category']?.toString() ?? 'غير محدد'}', textAlign: TextAlign.right),
                                Text('الزمن المخصص: $time', textAlign: TextAlign.right),
                                Text('الشدة: ${item['intensity']?.toString() ?? 'غير محددة'}', textAlign: TextAlign.right),
                                FutureBuilder<List<Map<String, Object?>>>(
                                  future: AppDatabase.instance.getSessionExerciseAthleteDoses(item['id'] as int),
                                  builder: (context, doseSnap) {
                                    if (doseSnap.connectionState != ConnectionState.done) {
                                      return const Padding(
                                        padding: EdgeInsets.symmetric(vertical: 4),
                                        child: LinearProgressIndicator(),
                                      );
                                    }
                                    if (doseSnap.hasError || (doseSnap.data ?? []).isEmpty) {
                                      return const SizedBox.shrink();
                                    }
                                    final doseRows = doseSnap.data!;
                                    return Container(
                                      width: double.infinity,
                                      margin: const EdgeInsets.only(top: 8),
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          const Text('مقترحات الجرعات الفردية — للمراجعة والاعتماد',
                                            textAlign: TextAlign.right,
                                            style: TextStyle(fontWeight: FontWeight.bold)),
                                          ...doseRows.map((row) {
                                            Map<String, dynamic> dose = {};
                                            try {
                                              final decoded = jsonDecode(row['dose_json']?.toString() ?? '{}');
                                              if (decoded is Map) dose = Map<String, dynamic>.from(decoded);
                                            } catch (_) {}
                                            final comparison = row['comparison_to_shared']?.toString();
                                            final comparisonText = comparison == 'same_as_shared'
                                                ? 'مطابقة للمقترح المشترك'
                                                : comparison == 'differs_from_shared'
                                                    ? 'تختلف عن المقترح المشترك'
                                                    : 'لا توجد جرعة مشتركة للمقارنة';
                                            return Padding(
                                              padding: const EdgeInsets.only(top: 6),
                                              child: Text(
                                                '${row['athlete_name']} — الهدف: ${row['objective_name']}\\n' +
                                                ((dose['dose_model'] == 'technical_skill' || dose['dose_model'] == 'tactical_scenario' || dose['dose_model'] == 'live_wrestling')
                                                    ? '${dose['sets'] ?? '—'} فترات عمل • ${dose['reps'] ?? 'مهمة تدريبية'} • عمل ${dose['work_seconds'] ?? '—'} ث • راحة ${dose['rest_seconds'] ?? '—'} ث\\n' +
                                                        'نموذج الجرعة: ${dose['dose_model'] == 'technical_skill' ? 'فني' : dose['dose_model'] == 'tactical_scenario' ? 'تكتيكي' : 'منازلات موقفية'}\\n' +
                                                        '${dose['task_dose_note'] ?? ''}\\n' +
                                                        'تُسجل المحاولات والقرارات الفعلية أثناء التنفيذ.\\n'
                                                    : '${dose['sets'] ?? '—'} مجموعات • ${dose['reps'] ?? '—'} • عمل ${dose['work_seconds'] ?? '—'} ث • راحة ${dose['rest_seconds'] ?? '—'} ث\\n' +
                                                        'الشدة: ${dose['intensity'] ?? 'غير محددة'} — $comparisonText\\n') +
                                                '${row['context_note'] ?? ''}',
                                                textAlign: TextAlign.right,
                                              ),
                                            );
                                          }),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  }
                  return Padding(padding:const EdgeInsets.fromLTRB(12,0,12,8),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                    if(attached.isNotEmpty) _unitExerciseSummary(attached, u),
                    sectionTable('الإحماء'),
                    sectionTable('الجزء الرئيسي'),
                    sectionTable('التهدئة'),
                    if(attached.isEmpty) Card(
                      child: ListTile(
                        leading: const Icon(Icons.info_outline, color: Colors.deepOrange),
                        title: const Text('لم تُضف تدريبات لهذه الوحدة بعد'),
                        subtitle: const Text('افتح مكتبة التدريبات وأضف التدريبات المناسبة، ثم أكمل الجرعات حتى يتطابق زمنها مع زمن الوحدة.'),
                      ),
                    ),
                    if(attached.isNotEmpty) ExpansionTile(
                      title: const Text('تفاصيل التدريبات والجرعات — افتح التدريب لعرض بياناته'),
                      children: [
                      ...attached.asMap().entries.map((entry) {
                      final index = entry.key, e = entry.value;
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ExpansionTile(
                          leading: CircleAvatar(radius: 14, child: Text('${index + 1}')),
                          title: Text('${normalizeSection(e['section'])} — ${e['exercise_name']}'),
                          subtitle: Text(
                            'التصنيف: ${e['category'] ?? 'غير محدد'} • الزمن: ${e['allocated_seconds'] == null ? 'غير محدد' : '${e['allocated_seconds']} ثانية'}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                          children: [
                            Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                [
                                  'جزء الوحدة: ${normalizeSection(e['section'])}',
                                  'التصنيف: ${e['category'] ?? 'غير محدد'}',
                                  'الموقف المصارعي: ${e['wrestling_situation']?.toString().trim().isNotEmpty == true ? e['wrestling_situation'] : 'غير محدد'}',
                                  'التركيز الفني: ${e['technical_focus']?.toString().trim().isNotEmpty == true ? e['technical_focus'] : 'غير محدد'}',
                                  'الزمن المخصص: ${e['allocated_seconds'] == null ? 'غير محدد' : '${e['allocated_seconds']} ثانية'}',
                                  'الجرعة: ${e['sets'] ?? '—'} مجموعات • ${e['reps'] ?? '—'} تكرارات',
                                  'زمن العمل: ${e['work_seconds'] ?? '—'} ثانية • الراحة: ${e['rest_seconds'] ?? '—'} ثانية',
                                  'نسبة الراحة: ${_restPercentage(e)?.toStringAsFixed(1) ?? '—'}%',
                                  'زمن الجرعة الفعلي: ${_exerciseDurationSeconds(e) == null ? 'غير مكتمل' : '${_exerciseDurationSeconds(e)} ثانية'}',
                                  'الشدة: ${e['intensity'] ?? 'غير محددة'}',
                                  if (e['objective_link']?.toString().trim().isNotEmpty == true) 'الهدف: ${e['objective_link']}',
                                  if (e['individual_athlete_names']?.toString().trim().isNotEmpty == true) 'تدريب فردي للمصارعين: ${e['individual_athlete_names']}' else 'النطاق: تدريب مشترك',
                                  if (e['execution_steps']?.toString().trim().isNotEmpty == true) 'طريقة الأداء: ${e['execution_steps']}',
                                  if (e['dosage_notes']?.toString().trim().isNotEmpty == true) 'ملاحظات الجرعة بالمكتبة: ${e['dosage_notes']}',
                                  if (e['safety_notes']?.toString().trim().isNotEmpty == true) 'السلامة: ${e['safety_notes']}',
                                  if (e['source_title']?.toString().trim().isNotEmpty == true) 'المرجع: ${e['source_title']} — ${e['source_author'] ?? ''} (${e['source_year'] ?? 'د.ت'}) — الصفحة/القسم: ${e['source_page'] ?? 'غير محدد'}',
                                ].join('\n'),
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: PopupMenuButton<String>(
                                onSelected: (action) async {
                                  if (action == 'edit') await _editSessionExercise(e);
                                  if (action == 'individual') await _assignExerciseToAthletes(u, e);
                                  if (action == 'up' && index > 0) await _moveSessionExercise(u, index, index - 1);
                                  if (action == 'down' && index < attached.length - 1) await _moveSessionExercise(u, index, index + 1);
                                  if (action == 'remove') {
                                    final yes = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        title: const Text('إزالة التدريب من الوحدة'),
                                        content: Text('إزالة «${e['exercise_name']}» من هذه الوحدة؟ سيظل محفوظًا في المكتبة.'),
                                        actions: [
                                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إزالة')),
                                        ],
                                      ),
                                    );
                                    if (yes == true) {
                                      await AppDatabase.instance.removeExerciseFromSession(e['id'] as int);
                                      if (mounted) setState(_load);
                                    }
                                  }
                                },
                                itemBuilder: (ctx) => [
                                  const PopupMenuItem(value: 'edit', child: Text('تعديل الجرعة والهدف')),
                                  const PopupMenuItem(value: 'individual', child: Text('تخصيص التدريب لمصارعين محددين')),
                                  PopupMenuItem(value: 'up', enabled: index > 0, child: const Text('تحريك لأعلى')),
                                  PopupMenuItem(value: 'down', enabled: index < attached.length - 1, child: const Text('تحريك لأسفل')),
                                  const PopupMenuItem(value: 'remove', child: Text('إزالة من الوحدة')),
                                ],
                                child: const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Text('إجراءات التدريب'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                      ],
                    ),
                    FutureBuilder<List<Map<String, Object?>>>(
                      future: GeneratedExerciseDraftRepository.instance.getSessionDraftLinks(u['id'] as int),
                      builder: (context, snapshot) {
                        final generated = snapshot.data ?? <Map<String, Object?>>[];
                        if (generated.isEmpty) return const SizedBox.shrink();
                        return ExpansionTile(
                          title: Text('التدريبات المولّدة المرتبطة (${generated.length})'),
                          subtitle: const Text('مسودات اجتازت مراجعة المهمة واعتماد المدرب؛ الجرعات ليست معتمدة تلقائيًا.'),
                          children: generated.map((draft) {
                            final exercise = draft['exercise'] as Map<String, Object?>? ?? {};
                            return ListTile(
                              title: Text(draft['name']?.toString() ?? 'تدريب مولّد'),
                              subtitle: Text(
                                '${draft['section']} • ${exercise['target_capacities'] ?? 'هدف غير محدد'}\\n'
                                'زمن المهمة المقترح: ${exercise['allocated_seconds'] ?? 'غير محدد'} ثانية (ليس جرعة عمل/راحة).\\n'
                                '${exercise['task_description'] ?? ''}\\n'
                                'الجرعة: غير مقننة — ${exercise['dose_note'] ?? 'تحتاج مراجعة مستقلة'}',
                              ),
                              isThreeLine: true,
                              trailing: IconButton(
                                tooltip: 'إزالة من الوحدة',
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () async {
                                  await GeneratedExerciseDraftRepository.instance.removeSessionDraftLink(draft['link_id'] as int);
                                  if (mounted) setState(_load);
                                },
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                    Align(alignment:Alignment.centerRight,child:Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(onPressed:()=>_addExerciseToSession(u),icon:const Icon(Icons.add),label:const Text('إضافة تدريب من المكتبة')),
                        TextButton.icon(onPressed:()=>_addGeneratedDraftToSession(u),icon:const Icon(Icons.auto_awesome),label:const Text('إضافة تدريب مولّد مراجع')),
                      ],
                    )),
                  ]));
                }),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: (u['completed'] as int? ?? 0) == 1
                              ? null
                              : () {
                                  _toggle(u, false);
                                  _message('لم تُسجل الوحدة كمنفذة؛ ستظل بانتظار التنفيذ.');
                                },
                          icon: const Icon(Icons.pause_circle_outline),
                          label: const Text('لا، لم تُنفذ'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: (u['completed'] as int? ?? 0) == 1 ? null : () => _toggle(u, true),
                          icon: Icon((u['completed'] as int? ?? 0) == 1 ? Icons.check_circle : Icons.play_arrow),
                          label: Text((u['completed'] as int? ?? 0) == 1 ? 'تم تنفيذ الوحدة' : 'نعم، تم التنفيذ'),
                        ),
                      ),
                    ],
                  ),
                ),
                _unitExecutionPanel(u, nextUnit),
              ])]));}).toList(),]);
            }),
          ],
        ))),
      ]);
    }),
  );
}                                                textAlign: TextAlign.right,
                                              ),
                                            );
                                          }),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  }
                  return Padding(padding:const EdgeInsets.fromLTRB(12,0,12,8),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                    if(attached.isNotEmpty) _unitExerciseSummary(attached, u),
                    sectionTable('الإحماء'),
                    sectionTable('الجزء الرئيسي'),
                    sectionTable('التهدئة'),
                    if(attached.isEmpty) Card(
                      child: ListTile(
                        leading: const Icon(Icons.info_outline, color: Colors.deepOrange),
                        title: const Text('لم تُضف تدريبات لهذه الوحدة بعد'),
                        subtitle: const Text('افتح مكتبة التدريبات وأضف التدريبات المناسبة، ثم أكمل الجرعات حتى يتطابق زمنها مع زمن الوحدة.'),
                      ),
                    ),
                    if(attached.isNotEmpty) ExpansionTile(
                      title: const Text('تفاصيل التدريبات والجرعات — افتح التدريب لعرض بياناته'),
                      children: [
                      ...attached.asMap().entries.map((entry) {
                      final index = entry.key, e = entry.value;
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ExpansionTile(
                          leading: CircleAvatar(radius: 14, child: Text('${index + 1}')),
                          title: Text('${normalizeSection(e['section'])} — ${e['exercise_name']}'),
                          subtitle: Text(
                            'التصنيف: ${e['category'] ?? 'غير محدد'} • الزمن: ${e['allocated_seconds'] == null ? 'غير محدد' : '${e['allocated_seconds']} ثانية'}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                          children: [
                            Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                [
                                  'جزء الوحدة: ${normalizeSection(e['section'])}',
                                  'التصنيف: ${e['category'] ?? 'غير محدد'}',
                                  'الموقف المصارعي: ${e['wrestling_situation']?.toString().trim().isNotEmpty == true ? e['wrestling_situation'] : 'غير محدد'}',
                                  'التركيز الفني: ${e['technical_focus']?.toString().trim().isNotEmpty == true ? e['technical_focus'] : 'غير محدد'}',
                                  'الزمن المخصص: ${e['allocated_seconds'] == null ? 'غير محدد' : '${e['allocated_seconds']} ثانية'}',
                                  'الجرعة: ${e['sets'] ?? '—'} مجموعات • ${e['reps'] ?? '—'} تكرارات',
                                  'زمن العمل: ${e['work_seconds'] ?? '—'} ثانية • الراحة: ${e['rest_seconds'] ?? '—'} ثانية',
                                  'نسبة الراحة: ${_restPercentage(e)?.toStringAsFixed(1) ?? '—'}%',
                                  'زمن الجرعة الفعلي: ${_exerciseDurationSeconds(e) == null ? 'غير مكتمل' : '${_exerciseDurationSeconds(e)} ثانية'}',
                                  'الشدة: ${e['intensity'] ?? 'غير محددة'}',
                                  if (e['objective_link']?.toString().trim().isNotEmpty == true) 'الهدف: ${e['objective_link']}',
                                  if (e['individual_athlete_names']?.toString().trim().isNotEmpty == true) 'تدريب فردي للمصارعين: ${e['individual_athlete_names']}' else 'النطاق: تدريب مشترك',
                                  if (e['execution_steps']?.toString().trim().isNotEmpty == true) 'طريقة الأداء: ${e['execution_steps']}',
                                  if (e['dosage_notes']?.toString().trim().isNotEmpty == true) 'ملاحظات الجرعة بالمكتبة: ${e['dosage_notes']}',
                                  if (e['safety_notes']?.toString().trim().isNotEmpty == true) 'السلامة: ${e['safety_notes']}',
                                  if (e['source_title']?.toString().trim().isNotEmpty == true) 'المرجع: ${e['source_title']} — ${e['source_author'] ?? ''} (${e['source_year'] ?? 'د.ت'}) — الصفحة/القسم: ${e['source_page'] ?? 'غير محدد'}',
                                ].join('\n'),
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: PopupMenuButton<String>(
                                onSelected: (action) async {
                                  if (action == 'edit') await _editSessionExercise(e);
                                  if (action == 'individual') await _assignExerciseToAthletes(u, e);
                                  if (action == 'up' && index > 0) await _moveSessionExercise(u, index, index - 1);
                                  if (action == 'down' && index < attached.length - 1) await _moveSessionExercise(u, index, index + 1);
                                  if (action == 'remove') {
                                    final yes = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        title: const Text('إزالة التدريب من الوحدة'),
                                        content: Text('إزالة «${e['exercise_name']}» من هذه الوحدة؟ سيظل محفوظًا في المكتبة.'),
                                        actions: [
                                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إزالة')),
                                        ],
                                      ),
                                    );
                                    if (yes == true) {
                                      await AppDatabase.instance.removeExerciseFromSession(e['id'] as int);
                                      if (mounted) setState(_load);
                                    }
                                  }
                                },
                                itemBuilder: (ctx) => [
                                  const PopupMenuItem(value: 'edit', child: Text('تعديل الجرعة والهدف')),
                                  const PopupMenuItem(value: 'individual', child: Text('تخصيص التدريب لمصارعين محددين')),
                                  PopupMenuItem(value: 'up', enabled: index > 0, child: const Text('تحريك لأعلى')),
                                  PopupMenuItem(value: 'down', enabled: index < attached.length - 1, child: const Text('تحريك لأسفل')),
                                  const PopupMenuItem(value: 'remove', child: Text('إزالة من الوحدة')),
                                ],
                                child: const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Text('إجراءات التدريب'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                      ],
                    ),
                    FutureBuilder<List<Map<String, Object?>>>(
                      future: GeneratedExerciseDraftRepository.instance.getSessionDraftLinks(u['id'] as int),
                      builder: (context, snapshot) {
                        final generated = snapshot.data ?? <Map<String, Object?>>[];
                        if (generated.isEmpty) return const SizedBox.shrink();
                        return ExpansionTile(
                          title: Text('التدريبات المولّدة المرتبطة (${generated.length})'),
                          subtitle: const Text('مسودات اجتازت مراجعة المهمة واعتماد المدرب؛ الجرعات ليست معتمدة تلقائيًا.'),
                          children: generated.map((draft) {
                            final exercise = draft['exercise'] as Map<String, Object?>? ?? {};
                            return ListTile(
                              title: Text(draft['name']?.toString() ?? 'تدريب مولّد'),
                              subtitle: Text(
                                '${draft['section']} • ${exercise['target_capacities'] ?? 'هدف غير محدد'}\\n'
                                'زمن المهمة المقترح: ${exercise['allocated_seconds'] ?? 'غير محدد'} ثانية (ليس جرعة عمل/راحة).\\n'
                                '${exercise['task_description'] ?? ''}\\n'
                                'الجرعة: غير مقننة — ${exercise['dose_note'] ?? 'تحتاج مراجعة مستقلة'}',
                              ),
                              isThreeLine: true,
                              trailing: IconButton(
                                tooltip: 'إزالة من الوحدة',
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () async {
                                  await GeneratedExerciseDraftRepository.instance.removeSessionDraftLink(draft['link_id'] as int);
                                  if (mounted) setState(_load);
                                },
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                    Align(alignment:Alignment.centerRight,child:Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(onPressed:()=>_addExerciseToSession(u),icon:const Icon(Icons.add),label:const Text('إضافة تدريب من المكتبة')),
                        TextButton.icon(onPressed:()=>_addGeneratedDraftToSession(u),icon:const Icon(Icons.auto_awesome),label:const Text('إضافة تدريب مولّد مراجع')),
                      ],
                    )),
                  ]));
                }),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: (u['completed'] as int? ?? 0) == 1
                              ? null
                              : () {
                                  _toggle(u, false);
                                  _message('لم تُسجل الوحدة كمنفذة؛ ستظل بانتظار التنفيذ.');
                                },
                          icon: const Icon(Icons.pause_circle_outline),
                          label: const Text('لا، لم تُنفذ'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: (u['completed'] as int? ?? 0) == 1 ? null : () => _toggle(u, true),
                          icon: Icon((u['completed'] as int? ?? 0) == 1 ? Icons.check_circle : Icons.play_arrow),
                          label: Text((u['completed'] as int? ?? 0) == 1 ? 'تم تنفيذ الوحدة' : 'نعم، تم التنفيذ'),
                        ),
                      ),
                    ],
                  ),
                ),
                _unitExecutionPanel(u, nextUnit),
              ])]));}).toList(),]);
            }),
          ],
        ))),
      ]);
    }),
  );
}                                                textAlign: TextAlign.right,
                                              ),
                                            );
                                          }),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  }
                  return Padding(padding:const EdgeInsets.fromLTRB(12,0,12,8),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                    if(attached.isNotEmpty) _unitExerciseSummary(attached, u),
                    sectionTable('الإحماء'),
                    sectionTable('الجزء الرئيسي'),
                    sectionTable('التهدئة'),
                    if(attached.isEmpty) Card(
                      child: ListTile(
                        leading: const Icon(Icons.info_outline, color: Colors.deepOrange),
                        title: const Text('لم تُضف تدريبات لهذه الوحدة بعد'),
                        subtitle: const Text('افتح مكتبة التدريبات وأضف التدريبات المناسبة، ثم أكمل الجرعات حتى يتطابق زمنها مع زمن الوحدة.'),
                      ),
                    ),
                    if(attached.isNotEmpty) ExpansionTile(
                      title: const Text('تفاصيل التدريبات والجرعات — افتح التدريب لعرض بياناته'),
                      children: [
                      ...attached.asMap().entries.map((entry) {
                      final index = entry.key, e = entry.value;
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ExpansionTile(
                          leading: CircleAvatar(radius: 14, child: Text('${index + 1}')),
                          title: Text('${normalizeSection(e['section'])} — ${e['exercise_name']}'),
                          subtitle: Text(
                            'التصنيف: ${e['category'] ?? 'غير محدد'} • الزمن: ${e['allocated_seconds'] == null ? 'غير محدد' : '${e['allocated_seconds']} ثانية'}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                          children: [
                            Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                [
                                  'جزء الوحدة: ${normalizeSection(e['section'])}',
                                  'التصنيف: ${e['category'] ?? 'غير محدد'}',
                                  'الموقف المصارعي: ${e['wrestling_situation']?.toString().trim().isNotEmpty == true ? e['wrestling_situation'] : 'غير محدد'}',
                                  'التركيز الفني: ${e['technical_focus']?.toString().trim().isNotEmpty == true ? e['technical_focus'] : 'غير محدد'}',
                                  'الزمن المخصص: ${e['allocated_seconds'] == null ? 'غير محدد' : '${e['allocated_seconds']} ثانية'}',
                                  'الجرعة: ${e['sets'] ?? '—'} مجموعات • ${e['reps'] ?? '—'} تكرارات',
                                  'زمن العمل: ${e['work_seconds'] ?? '—'} ثانية • الراحة: ${e['rest_seconds'] ?? '—'} ثانية',
                                  'نسبة الراحة: ${_restPercentage(e)?.toStringAsFixed(1) ?? '—'}%',
                                  'زمن الجرعة الفعلي: ${_exerciseDurationSeconds(e) == null ? 'غير مكتمل' : '${_exerciseDurationSeconds(e)} ثانية'}',
                                  'الشدة: ${e['intensity'] ?? 'غير محددة'}',
                                  if (e['objective_link']?.toString().trim().isNotEmpty == true) 'الهدف: ${e['objective_link']}',
                                  if (e['individual_athlete_names']?.toString().trim().isNotEmpty == true) 'تدريب فردي للمصارعين: ${e['individual_athlete_names']}' else 'النطاق: تدريب مشترك',
                                  if (e['execution_steps']?.toString().trim().isNotEmpty == true) 'طريقة الأداء: ${e['execution_steps']}',
                                  if (e['dosage_notes']?.toString().trim().isNotEmpty == true) 'ملاحظات الجرعة بالمكتبة: ${e['dosage_notes']}',
                                  if (e['safety_notes']?.toString().trim().isNotEmpty == true) 'السلامة: ${e['safety_notes']}',
                                  if (e['source_title']?.toString().trim().isNotEmpty == true) 'المرجع: ${e['source_title']} — ${e['source_author'] ?? ''} (${e['source_year'] ?? 'د.ت'}) — الصفحة/القسم: ${e['source_page'] ?? 'غير محدد'}',
                                ].join('\n'),
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: PopupMenuButton<String>(
                                onSelected: (action) async {
                                  if (action == 'edit') await _editSessionExercise(e);
                                  if (action == 'individual') await _assignExerciseToAthletes(u, e);
                                  if (action == 'up' && index > 0) await _moveSessionExercise(u, index, index - 1);
                                  if (action == 'down' && index < attached.length - 1) await _moveSessionExercise(u, index, index + 1);
                                  if (action == 'remove') {
                                    final yes = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        title: const Text('إزالة التدريب من الوحدة'),
                                        content: Text('إزالة «${e['exercise_name']}» من هذه الوحدة؟ سيظل محفوظًا في المكتبة.'),
                                        actions: [
                                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إزالة')),
                                        ],
                                      ),
                                    );
                                    if (yes == true) {
                                      await AppDatabase.instance.removeExerciseFromSession(e['id'] as int);
                                      if (mounted) setState(_load);
                                    }
                                  }
                                },
                                itemBuilder: (ctx) => [
                                  const PopupMenuItem(value: 'edit', child: Text('تعديل الجرعة والهدف')),
                                  const PopupMenuItem(value: 'individual', child: Text('تخصيص التدريب لمصارعين محددين')),
                                  PopupMenuItem(value: 'up', enabled: index > 0, child: const Text('تحريك لأعلى')),
                                  PopupMenuItem(value: 'down', enabled: index < attached.length - 1, child: const Text('تحريك لأسفل')),
                                  const PopupMenuItem(value: 'remove', child: Text('إزالة من الوحدة')),
                                ],
                                child: const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Text('إجراءات التدريب'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                      ],
                    ),
                    FutureBuilder<List<Map<String, Object?>>>(
                      future: GeneratedExerciseDraftRepository.instance.getSessionDraftLinks(u['id'] as int),
                      builder: (context, snapshot) {
                        final generated = snapshot.data ?? <Map<String, Object?>>[];
                        if (generated.isEmpty) return const SizedBox.shrink();
                        return ExpansionTile(
                          title: Text('التدريبات المولّدة المرتبطة (${generated.length})'),
                          subtitle: const Text('مسودات اجتازت مراجعة المهمة واعتماد المدرب؛ الجرعات ليست معتمدة تلقائيًا.'),
                          children: generated.map((draft) {
                            final exercise = draft['exercise'] as Map<String, Object?>? ?? {};
                            return ListTile(
                              title: Text(draft['name']?.toString() ?? 'تدريب مولّد'),
                              subtitle: Text(
                                '${draft['section']} • ${exercise['target_capacities'] ?? 'هدف غير محدد'}\\n'
                                'زمن المهمة المقترح: ${exercise['allocated_seconds'] ?? 'غير محدد'} ثانية (ليس جرعة عمل/راحة).\\n'
                                '${exercise['task_description'] ?? ''}\\n'
                                'الجرعة: غير مقننة — ${exercise['dose_note'] ?? 'تحتاج مراجعة مستقلة'}',
                              ),
                              isThreeLine: true,
                              trailing: IconButton(
                                tooltip: 'إزالة من الوحدة',
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () async {
                                  await GeneratedExerciseDraftRepository.instance.removeSessionDraftLink(draft['link_id'] as int);
                                  if (mounted) setState(_load);
                                },
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                    Align(alignment:Alignment.centerRight,child:Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(onPressed:()=>_addExerciseToSession(u),icon:const Icon(Icons.add),label:const Text('إضافة تدريب من المكتبة')),
                        TextButton.icon(onPressed:()=>_addGeneratedDraftToSession(u),icon:const Icon(Icons.auto_awesome),label:const Text('إضافة تدريب مولّد مراجع')),
                      ],
                    )),
                  ]));
                }),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: (u['completed'] as int? ?? 0) == 1
                              ? null
                              : () {
                                  _toggle(u, false);
                                  _message('لم تُسجل الوحدة كمنفذة؛ ستظل بانتظار التنفيذ.');
                                },
                          icon: const Icon(Icons.pause_circle_outline),
                          label: const Text('لا، لم تُنفذ'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: (u['completed'] as int? ?? 0) == 1 ? null : () => _toggle(u, true),
                          icon: Icon((u['completed'] as int? ?? 0) == 1 ? Icons.check_circle : Icons.play_arrow),
                          label: Text((u['completed'] as int? ?? 0) == 1 ? 'تم تنفيذ الوحدة' : 'نعم، تم التنفيذ'),
                        ),
                      ),
                    ],
                  ),
                ),
                _unitExecutionPanel(u, nextUnit),
              ])]));}).toList(),]);
            }),
          ],
        ))),
      ]);
    }),
  );
}                                                textAlign: TextAlign.right,
                                              ),
                                            );
                                          }),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  }
                  return Padding(padding:const EdgeInsets.fromLTRB(12,0,12,8),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                    if(attached.isNotEmpty) _unitExerciseSummary(attached, u),
                    sectionTable('الإحماء'),
                    sectionTable('الجزء الرئيسي'),
                    sectionTable('التهدئة'),
                    if(attached.isEmpty) Card(
                      child: ListTile(
                        leading: const Icon(Icons.info_outline, color: Colors.deepOrange),
                        title: const Text('لم تُضف تدريبات لهذه الوحدة بعد'),
                        subtitle: const Text('افتح مكتبة التدريبات وأضف التدريبات المناسبة، ثم أكمل الجرعات حتى يتطابق زمنها مع زمن الوحدة.'),
                      ),
                    ),
                    if(attached.isNotEmpty) ExpansionTile(
                      title: const Text('تفاصيل التدريبات والجرعات — افتح التدريب لعرض بياناته'),
                      children: [
                      ...attached.asMap().entries.map((entry) {
                      final index = entry.key, e = entry.value;
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ExpansionTile(
                          leading: CircleAvatar(radius: 14, child: Text('${index + 1}')),
                          title: Text('${normalizeSection(e['section'])} — ${e['exercise_name']}'),
                          subtitle: Text(
                            'التصنيف: ${e['category'] ?? 'غير محدد'} • الزمن: ${e['allocated_seconds'] == null ? 'غير محدد' : '${e['allocated_seconds']} ثانية'}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                          children: [
                            Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                [
                                  'جزء الوحدة: ${normalizeSection(e['section'])}',
                                  'التصنيف: ${e['category'] ?? 'غير محدد'}',
                                  'الموقف المصارعي: ${e['wrestling_situation']?.toString().trim().isNotEmpty == true ? e['wrestling_situation'] : 'غير محدد'}',
                                  'التركيز الفني: ${e['technical_focus']?.toString().trim().isNotEmpty == true ? e['technical_focus'] : 'غير محدد'}',
                                  'الزمن المخصص: ${e['allocated_seconds'] == null ? 'غير محدد' : '${e['allocated_seconds']} ثانية'}',
                                  'الجرعة: ${e['sets'] ?? '—'} مجموعات • ${e['reps'] ?? '—'} تكرارات',
                                  'زمن العمل: ${e['work_seconds'] ?? '—'} ثانية • الراحة: ${e['rest_seconds'] ?? '—'} ثانية',
                                  'نسبة الراحة: ${_restPercentage(e)?.toStringAsFixed(1) ?? '—'}%',
                                  'زمن الجرعة الفعلي: ${_exerciseDurationSeconds(e) == null ? 'غير مكتمل' : '${_exerciseDurationSeconds(e)} ثانية'}',
                                  'الشدة: ${e['intensity'] ?? 'غير محددة'}',
                                  if (e['objective_link']?.toString().trim().isNotEmpty == true) 'الهدف: ${e['objective_link']}',
                                  if (e['individual_athlete_names']?.toString().trim().isNotEmpty == true) 'تدريب فردي للمصارعين: ${e['individual_athlete_names']}' else 'النطاق: تدريب مشترك',
                                  if (e['execution_steps']?.toString().trim().isNotEmpty == true) 'طريقة الأداء: ${e['execution_steps']}',
                                  if (e['dosage_notes']?.toString().trim().isNotEmpty == true) 'ملاحظات الجرعة بالمكتبة: ${e['dosage_notes']}',
                                  if (e['safety_notes']?.toString().trim().isNotEmpty == true) 'السلامة: ${e['safety_notes']}',
                                  if (e['source_title']?.toString().trim().isNotEmpty == true) 'المرجع: ${e['source_title']} — ${e['source_author'] ?? ''} (${e['source_year'] ?? 'د.ت'}) — الصفحة/القسم: ${e['source_page'] ?? 'غير محدد'}',
                                ].join('\n'),
                                textAlign: TextAlign.right,
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: PopupMenuButton<String>(
                                onSelected: (action) async {
                                  if (action == 'edit') await _editSessionExercise(e);
                                  if (action == 'individual') await _assignExerciseToAthletes(u, e);
                                  if (action == 'up' && index > 0) await _moveSessionExercise(u, index, index - 1);
                                  if (action == 'down' && index < attached.length - 1) await _moveSessionExercise(u, index, index + 1);
                                  if (action == 'remove') {
                                    final yes = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        title: const Text('إزالة التدريب من الوحدة'),
                                        content: Text('إزالة «${e['exercise_name']}» من هذه الوحدة؟ سيظل محفوظًا في المكتبة.'),
                                        actions: [
                                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إزالة')),
                                        ],
                                      ),
                                    );
                                    if (yes == true) {
                                      await AppDatabase.instance.removeExerciseFromSession(e['id'] as int);
                                      if (mounted) setState(_load);
                                    }
                                  }
                                },
                                itemBuilder: (ctx) => [
                                  const PopupMenuItem(value: 'edit', child: Text('تعديل الجرعة والهدف')),
                                  const PopupMenuItem(value: 'individual', child: Text('تخصيص التدريب لمصارعين محددين')),
                                  PopupMenuItem(value: 'up', enabled: index > 0, child: const Text('تحريك لأعلى')),
                                  PopupMenuItem(value: 'down', enabled: index < attached.length - 1, child: const Text('تحريك لأسفل')),
                                  const PopupMenuItem(value: 'remove', child: Text('إزالة من الوحدة')),
                                ],
                                child: const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Text('إجراءات التدريب'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                      ],
                    ),
                    FutureBuilder<List<Map<String, Object?>>>(
                      future: GeneratedExerciseDraftRepository.instance.getSessionDraftLinks(u['id'] as int),
                      builder: (context, snapshot) {
                        final generated = snapshot.data ?? <Map<String, Object?>>[];
                        if (generated.isEmpty) return const SizedBox.shrink();
                        return ExpansionTile(
                          title: Text('التدريبات المولّدة المرتبطة (${generated.length})'),
                          subtitle: const Text('مسودات اجتازت مراجعة المهمة واعتماد المدرب؛ الجرعات ليست معتمدة تلقائيًا.'),
                          children: generated.map((draft) {
                            final exercise = draft['exercise'] as Map<String, Object?>? ?? {};
                            return ListTile(
                              title: Text(draft['name']?.toString() ?? 'تدريب مولّد'),
                              subtitle: Text(
                                '${draft['section']} • ${exercise['target_capacities'] ?? 'هدف غير محدد'}\\n'
                                'زمن المهمة المقترح: ${exercise['allocated_seconds'] ?? 'غير محدد'} ثانية (ليس جرعة عمل/راحة).\\n'
                                '${exercise['task_description'] ?? ''}\\n'
                                'الجرعة: غير مقننة — ${exercise['dose_note'] ?? 'تحتاج مراجعة مستقلة'}',
                              ),
                              isThreeLine: true,
                              trailing: IconButton(
                                tooltip: 'إزالة من الوحدة',
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () async {
                                  await GeneratedExerciseDraftRepository.instance.removeSessionDraftLink(draft['link_id'] as int);
                                  if (mounted) setState(_load);
                                },
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                    Align(alignment:Alignment.centerRight,child:Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(onPressed:()=>_addExerciseToSession(u),icon:const Icon(Icons.add),label:const Text('إضافة تدريب من المكتبة')),
                        TextButton.icon(onPressed:()=>_addGeneratedDraftToSession(u),icon:const Icon(Icons.auto_awesome),label:const Text('إضافة تدريب مولّد مراجع')),
                      ],
                    )),
                  ]));
                }),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: (u['completed'] as int? ?? 0) == 1
                              ? null
                              : () {
                                  _toggle(u, false);
                                  _message('لم تُسجل الوحدة كمنفذة؛ ستظل بانتظار التنفيذ.');
                                },
                          icon: const Icon(Icons.pause_circle_outline),
                          label: const Text('لا، لم تُنفذ'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: (u['completed'] as int? ?? 0) == 1 ? null : () => _toggle(u, true),
                          icon: Icon((u['completed'] as int? ?? 0) == 1 ? Icons.check_circle : Icons.play_arrow),
                          label: Text((u['completed'] as int? ?? 0) == 1 ? 'تم تنفيذ الوحدة' : 'نعم، تم التنفيذ'),
                        ),
                      ),
                    ],
                  ),
                ),
                _unitExecutionPanel(u, nextUnit),
              ])]));}).toList(),]);
            }),
          ],
        ))),
      ]);
    }),
  );
}
