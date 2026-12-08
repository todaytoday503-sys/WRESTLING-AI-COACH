import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../models/athlete.dart';
import '../services/fuzzy_training_load_engine.dart';

class TrainingLoadScreen extends StatefulWidget {
  const TrainingLoadScreen({super.key});
  @override
  State<TrainingLoadScreen> createState() => _TrainingLoadScreenState();
}

class _TrainingLoadScreenState extends State<TrainingLoadScreen> {
  List<Athlete> athletes = [];
  List<Map<String, Object?>> programs = [];
  int? athleteId;
  int? programId;
  int? sessionId;
  double rpe = 5;
  double fatigue = 5;
  double recovery = 5;
  PainLevel pain = PainLevel.none;
  final FuzzyTrainingLoadEngine _fuzzyEngine = const FuzzyTrainingLoadEngine();
  final duration = TextEditingController(text: '90');
  final notes = TextEditingController();
  bool loading = true;
  bool saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    duration.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final a = await AppDatabase.instance.getAthletes();
      final p = await AppDatabase.instance.getTrainingPrograms();
      if (!mounted) return;
      setState(() {
        athletes = a;
        programs = p;
        athleteId = a.any((x) => x.id == athleteId) ? athleteId : (a.isEmpty ? null : a.first.id);
        programId = p.any((x) => x['id'] == programId) ? programId : (p.isEmpty ? null : p.first['id'] as int);
        loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { loading = false; error = e.toString(); });
    }
  }

  String _recommendationLabel(LoadRecommendation value) => switch (value) {
    LoadRecommendation.reduceGreatly => 'خفض كبير للحمل التالي',
    LoadRecommendation.reduce => 'خفض الحمل التالي',
    LoadRecommendation.maintain => 'الإبقاء على الحمل',
    LoadRecommendation.increaseSlightly => 'زيادة طفيفة مقترحة',
  };

  Color _recommendationColor(LoadRecommendation value) => switch (value) {
    LoadRecommendation.reduceGreatly => Colors.red,
    LoadRecommendation.reduce => Colors.deepOrange,
    LoadRecommendation.maintain => Colors.blueGrey,
    LoadRecommendation.increaseSlightly => Colors.teal,
  };

  String _date(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  DateTime get _weekStart {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
  }

  Future<void> _save() async {
    if (athleteId == null || sessionId == null) return;
    final mins = int.tryParse(duration.text.trim());
    if (mins == null || mins <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أدخل مدة فعلية صحيحة بالدقائق')));
      return;
    }
    setState(() => saving = true);
    try {
      await AppDatabase.instance.saveTrainingLoad(
        sessionId: sessionId!,
        athleteId: athleteId!,
        rpe: rpe,
        actualDurationMinutes: mins,
        notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
      );
      if (!mounted) return;
      setState(() { saving = false; notes.clear(); });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الحمل التدريبي للمصارع')));
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر الحفظ: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return Scaffold(appBar: AppBar(title: const Text('متابعة الحمل التدريبي')), body: const Center(child: CircularProgressIndicator()));
    if (error != null) return Scaffold(appBar: AppBar(title: const Text('متابعة الحمل التدريبي')), body: Center(child: Text('تعذر تحميل البيانات: $error')));
    return Scaffold(
      appBar: AppBar(title: const Text('متابعة الحمل التدريبي'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Card(child: Padding(padding: EdgeInsets.all(12), child: Text('يسجل المدرب تقييم الجهد المدرك لكل مصارع بعد الوحدة. الحمل الداخلي للوحدة = RPE × مدة التدريب الفعلية بالدقائق. مقياس RPE من 0 إلى 10.'))),
          if (athletes.isEmpty || programs.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(12), child: Text('يلزم إضافة مصارع وبرنامج ووحدة تدريبية قبل تسجيل الحمل.')))
          else ...[
            DropdownButtonFormField<int>(
              value: athleteId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'المصارع'),
              items: athletes.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
              onChanged: (v) => setState(() => athleteId = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: programId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'البرنامج التدريبي'),
              items: programs.map((p) => DropdownMenuItem(value: p['id'] as int, child: Text(p['name'] as String))).toList(),
              onChanged: (v) => setState(() { programId = v; sessionId = null; }),
            ),
            const SizedBox(height: 12),
            if (programId != null)
              FutureBuilder<List<Map<String, Object?>>>(
                key: ValueKey(programId),
                future: AppDatabase.instance.getTrainingSessions(programId!),
                builder: (context, snap) {
                  if (!snap.hasData) return const LinearProgressIndicator();
                  final sessions = snap.data!;
                  if (sessions.isEmpty) return const Padding(padding: EdgeInsets.all(12), child: Text('أضف وحدة تدريبية إلى البرنامج أولاً.'));
                  final validId = sessions.any((s) => s['id'] == sessionId) ? sessionId : sessions.first['id'] as int;
                  if (sessionId != validId) WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) setState(() => sessionId = validId); });
                  return DropdownButtonFormField<int>(
                    value: validId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'الوحدة التدريبية'),
                    items: sessions.map((s) {
                      final date = DateTime.parse(s['session_date'] as String).toLocal();
                      return DropdownMenuItem(value: s['id'] as int, child: Text('${_date(date)} — ${s['objective']}'));
                    }).toList(),
                    onChanged: (v) => setState(() => sessionId = v),
                  );
                },
              ),
            const SizedBox(height: 16),
            Text('تقييم الجهد المدرك RPE: ${rpe.toStringAsFixed(1)} / 10', style: const TextStyle(fontWeight: FontWeight.bold)),
            Slider(value: rpe, min: 0, max: 10, divisions: 20, label: rpe.toStringAsFixed(1), onChanged: (v) => setState(() => rpe = v)),
            TextField(controller: duration, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'مدة التدريب الفعلية (دقيقة)', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات المدرب (اختياري)', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('الحمل الداخلي المحسوب', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('${(rpe * (int.tryParse(duration.text) ?? 0)).toStringAsFixed(1)} وحدة اعتباطية (AU)', style: Theme.of(context).textTheme.titleLarge),
              const Text('يتغير الحساب وفق قيمة RPE والمدة الفعلية.'),
            ]))),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Builder(builder: (context) {
                  final result = _fuzzyEngine.assess(FuzzyLoadInput(
                    rpe: rpe, fatigue: fatigue, recovery: recovery, pain: pain,
                  ));
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('مساعد المنطق الضبابي للحمل التالي',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 5),
                      const Text('أدخل تقييم التعب بعد الوحدة، والاستشفاء/الاستعداد الحالي، وحدد حالة الألم. تُستخدم قيمة RPE أعلاه مع هذه المدخلات لإنتاج توصية أولية.',
                        style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
                      const SizedBox(height: 12),
                      Text('التعب المدرك: ${fatigue.toStringAsFixed(0)} / 10'),
                      Slider(value: fatigue, min: 0, max: 10, divisions: 10,
                        label: fatigue.toStringAsFixed(0),
                        onChanged: (v) => setState(() => fatigue = v)),
                      Text('الاستشفاء / الاستعداد: ${recovery.toStringAsFixed(0)} / 10'),
                      Slider(value: recovery, min: 0, max: 10, divisions: 10,
                        label: recovery.toStringAsFixed(0),
                        onChanged: (v) => setState(() => recovery = v)),
                      DropdownButtonFormField<PainLevel>(
                        value: pain,
                        decoration: const InputDecoration(labelText: 'حالة الألم'),
                        items: const [
                          DropdownMenuItem(value: PainLevel.none, child: Text('لا يوجد ألم')),
                          DropdownMenuItem(value: PainLevel.mild, child: Text('ألم خفيف')),
                          DropdownMenuItem(value: PainLevel.moderate, child: Text('ألم متوسط')),
                          DropdownMenuItem(value: PainLevel.severe, child: Text('ألم شديد')),
                        ],
                        onChanged: (v) => setState(() => pain = v ?? PainLevel.none),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _recommendationColor(result.recommendation).withValues(alpha: .08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _recommendationColor(result.recommendation).withValues(alpha: .35)),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('التوصية: ${_recommendationLabel(result.recommendation)}',
                            style: TextStyle(fontWeight: FontWeight.bold,
                              color: _recommendationColor(result.recommendation))),
                          const SizedBox(height: 5),
                          Text(result.explanation),
                          Text('مؤشر النموذج: ${result.outputScore.toStringAsFixed(2)}',
                            style: const TextStyle(fontSize: 11, color: Colors.blueGrey)),
                        ]),
                      ),
                      const SizedBox(height: 8),
                      const Text('هذه توصية تجريبية ناتجة عن قواعد وحدود أولية غير مقننة. لا تُغيّر الحمل تلقائيًا؛ راجع سجلات المصارع والبرنامج والألم، والقرار النهائي للمدرب. الألم المتوسط أو الشديد يستلزم مراجعة الحالة، والألم الشديد يوقف التوصية الآلية.',
                        style: TextStyle(fontSize: 11, color: Colors.blueGrey)),
                    ],
                  );
                }),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(onPressed: saving || sessionId == null ? null : _save, icon: const Icon(Icons.save), label: Text(saving ? 'جارٍ الحفظ...' : 'حفظ الحمل للمصارع')),
          ],
          const Divider(height: 32),
          const Text('ملخص الحمل الأسبوعي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          if (athleteId != null)
            FutureBuilder<double>(
              key: ValueKey('week-$athleteId'),
              future: AppDatabase.instance.getAthleteTrainingLoadBetween(
                athleteId!,
                _weekStart.toIso8601String(),
                _weekStart.add(const Duration(days: 7)).toIso8601String(),
              ),
              builder: (context, snap) => Card(child: ListTile(
                leading: const Icon(Icons.date_range),
                title: Text('الأسبوع الحالي: ${_date(_weekStart)} – ${_date(_weekStart.add(const Duration(days: 6)))}'),
                subtitle: const Text('مجموع أحمال الوحدات المسجلة للمصارع'),
                trailing: Text(snap.hasData ? snap.data!.toStringAsFixed(1) : '—', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              )),
            ),
          if (athleteId != null)
            FutureBuilder<List<Map<String, Object?>>>(
              key: ValueKey('history-$athleteId'),
              future: AppDatabase.instance.getAthleteTrainingLoads(athleteId!),
              builder: (context, snap) {
                if (!snap.hasData || snap.data!.isEmpty) return const Padding(padding: EdgeInsets.all(12), child: Text('لا توجد أحمال مسجلة لهذا المصارع بعد.'));
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: snap.data!.map((row) {
                  final d = DateTime.parse(row['session_date'] as String).toLocal();
                  return Card(child: ListTile(
                    title: Text('${_date(d)} — ${row['objective']}'),
                    subtitle: Text('${row['program_name']} • RPE ${(row['rpe'] as num).toStringAsFixed(1)} • ${row['actual_duration_minutes']} دقيقة'),
                    trailing: Text('${(row['session_load'] as num).toStringAsFixed(1)} AU', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ));
                }).toList());
              },
            ),
          const SizedBox(height: 20),
        ]),
      ),
    );
  }
}
