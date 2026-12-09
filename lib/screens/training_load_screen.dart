import 'dart:convert';
import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../models/athlete.dart';
import '../services/fuzzy_training_load_engine.dart';
import '../services/fuzzy_training_load_assessment_service.dart';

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
  final FuzzyTrainingLoadAssessmentService _assessmentService =
      const FuzzyTrainingLoadAssessmentService();
  Future<FuzzyRecordedAssessment?>? _assessmentFuture;
  int? _assessmentAthleteId;
  Future<List<Map<String, Object?>>>? _decisionHistoryFuture;
  int? _decisionHistoryAthleteId;
  final duration = TextEditingController(text: '90');
  final notes = TextEditingController();
  final coachDecisionNote = TextEditingController();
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
    coachDecisionNote.dispose();
    super.dispose();
  }

  Future<FuzzyRecordedAssessment?> _assessmentFor(int id) {
    if (_assessmentFuture == null || _assessmentAthleteId != id) {
      _assessmentAthleteId = id;
      _assessmentFuture = _assessmentService.assessLatestCompletedSession(id);
    }
    return _assessmentFuture!;
  }

  Future<List<Map<String, Object?>>> _decisionHistoryFor(int id) {
    if (_decisionHistoryFuture == null || _decisionHistoryAthleteId != id) {
      _decisionHistoryAthleteId = id;
      _decisionHistoryFuture = AppDatabase.instance.getFuzzyRecommendationDecisions(id);
    }
    return _decisionHistoryFuture!;
  }

  String _decisionLabel(String value) => switch (value) {
    'accepted' => 'قبِل التوصية',
    'rejected' => 'رفض التوصية',
    'modified' => 'عدّل التوصية',
    _ => 'قرار غير معروف',
  };

  String _storedRecommendationLabel(String value) => switch (value) {
    'reduceGreatly' => 'خفض كبير للحمل التالي',
    'reduce' => 'خفض الحمل التالي',
    'maintain' => 'الإبقاء على الحمل',
    'increaseSlightly' => 'زيادة طفيفة مقترحة',
    _ => value,
  };

  Future<void> _load() async {
    _assessmentFuture = null;
    _assessmentAthleteId = null;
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

  Future<void> _saveRecommendationDecision(
    FuzzyRecordedAssessment assessment, String decision) async {
    if (athleteId == null) return;
    if (decision == 'modified' && coachDecisionNote.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اكتب التعديل الذي اعتمدته قبل حفظ القرار المعدل')),
      );
      return;
    }
    setState(() => saving = true);
    try {
      final result = assessment.result;
      final trace = result.ruleTrace.map((rule) => {
        'rule': rule.ruleLabel,
        'activation': rule.activation,
        'consequent': rule.consequent,
      }).toList();
      await AppDatabase.instance.saveFuzzyRecommendationDecision(
        athleteId: athleteId!,
        sessionId: assessment.sessionId,
        recommendation: result.recommendation.name,
        outputScore: result.outputScore,
        decision: decision,
        ruleTraceJson: jsonEncode(trace),
        coachNote: coachDecisionNote.text,
      );
      if (!mounted) return;
      setState(() {
        saving = false;
        coachDecisionNote.clear();
        _decisionHistoryFuture = null;
        _decisionHistoryAthleteId = null;
      });
      final label = switch (decision) {
        'accepted' => 'تم تسجيل قبول التوصية',
        'rejected' => 'تم تسجيل رفض التوصية',
        _ => 'تم تسجيل تعديل المدرب',
      };
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(label)));
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ قرار المدرب: $e')));
    }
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
      setState(() {
        saving = false;
        notes.clear();
        _assessmentFuture = null;
        _assessmentAthleteId = null;
      });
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
            FutureBuilder<FuzzyRecordedAssessment?>(
              key: ValueKey('fuzzy-assessment-$athleteId'),
              future: athleteId == null
                  ? Future<FuzzyRecordedAssessment?>.value(null)
                  : _assessmentFor(athleteId!),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: LinearProgressIndicator(),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text('تعذر قراءة سجلات الاستجابة: ${snapshot.error}'),
                    ),
                  );
                }
                final assessment = snapshot.data;
                if (assessment == null) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مساعد المنطق الضبابي للحمل التالي',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          SizedBox(height: 8),
                          Text('لا توجد وحدة مكتملة تجمع سجل الحمل وRPE مع استجابة ما بعد الوحدة. سجّل استجابة المصارع بعد الوحدة ثم أعد فتح هذه الشاشة لقراءة البيانات تلقائيًا.'),
                        ],
                      ),
                    ),
                  );
                }
                final result = assessment.result;
                final date = DateTime.tryParse(assessment.sessionDate);
                final dateLabel = date == null
                    ? assessment.sessionDate
                    : '${date.day}/${date.month}/${date.year}';
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('مساعد المنطق الضبابي للحمل التالي',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 6),
                        const Text('يقرأ المساعد آخر وحدة مكتملة لها سجل حمل واستجابة بعد الوحدة؛ لا يحتاج المدرب إلى إعادة إدخال التعب أو الاستعداد.',
                          style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
                        const SizedBox(height: 10),
                        Text('مصدر التقييم: $dateLabel • ${assessment.objective}'),
                        const SizedBox(height: 6),
                        Text('RPE المسجل: ${assessment.rpe.toStringAsFixed(1)} / 10 • المدة: ${assessment.durationMinutes} دقيقة'),
                        Text('التعب بعد الوحدة (بعد التحويل): ${assessment.fatigue.toStringAsFixed(1)} / 10'),
                        Text(assessment.readinessWasRecorded
                          ? 'الاستعداد قبل الوحدة (بعد التحويل): ${assessment.recovery.toStringAsFixed(1)} / 10'
                          : 'الاستعداد قبل الوحدة غير مسجل؛ استُخدمت قيمة وسطية محايدة مؤقتًا (5/10).'),
                        Text('أعلى ألم مسجل قبل/بعد الوحدة: ${assessment.painScore} / 10'),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _recommendationColor(result.recommendation).withValues(alpha: .08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _recommendationColor(result.recommendation).withValues(alpha: .35)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('التوصية: ${_recommendationLabel(result.recommendation)}',
                                style: TextStyle(fontWeight: FontWeight.bold,
                                  color: _recommendationColor(result.recommendation))),
                              const SizedBox(height: 5),
                              Text(result.explanation),
                              Text('مؤشر النموذج: ${result.outputScore.toStringAsFixed(2)}',
                                style: const TextStyle(fontSize: 11, color: Colors.blueGrey)),
                              const SizedBox(height: 6),
                              ExpansionTile(
                                tilePadding: EdgeInsets.zero,
                                childrenPadding: const EdgeInsets.only(bottom: 8),
                                title: const Text('كيف وصل المحرك إلى هذه التوصية؟',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                subtitle: Text('${result.ruleTrace.length} قاعدة فعّالة من أصل 27 قاعدة أولية'),
                                children: result.ruleTrace.isEmpty
                                  ? const [Text('لم تُفعّل قواعد الاستدلال؛ قد تكون التوصية ناتجة عن قاعدة أمان أو حارس نقص البيانات.')]
                                  : result.ruleTrace.take(8).map((rule) => Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 4),
                                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                          Text(rule.ruleLabel, style: const TextStyle(fontSize: 12)),
                                          Text('النتيجة: ${rule.consequent}', style: const TextStyle(fontSize: 11, color: Colors.blueGrey)),
                                        ])),
                                        Text('${(rule.activation * 100).toStringAsFixed(0)}%',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                      ]),
                                    )).toList(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text('تحويل مقياس الاستجابة من 1–5 إلى 0–10 هو تطبيع برمجي أولي وليس مقياسًا مقننًا. القواعد والحدود تجريبية؛ لا يغيّر التطبيق الحمل تلقائيًا. أي ألم مسجل يوقف توصية تغيير الحمل لحين مراجعة المدرب، والقرار النهائي للمدرب.',
                          style: TextStyle(fontSize: 11, color: Colors.blueGrey)),
                        const SizedBox(height: 12),
                        const Text('قرار المدرب بشأن التوصية',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: coachDecisionNote,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'مبررات القرار؛ واكتب التعديل المعتمد عند اختيار قرار معدل',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          OutlinedButton.icon(
                            onPressed: saving ? null : () => _saveRecommendationDecision(assessment, 'accepted'),
                            icon: const Icon(Icons.check_circle_outline),
                            label: const Text('قبول التوصية'),
                          ),
                          OutlinedButton.icon(
                            onPressed: saving ? null : () => _saveRecommendationDecision(assessment, 'rejected'),
                            icon: const Icon(Icons.cancel_outlined),
                            label: const Text('رفض التوصية'),
                          ),
                          OutlinedButton.icon(
                            onPressed: saving ? null : () => _saveRecommendationDecision(assessment, 'modified'),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('قرار معدل'),
                          ),
                        ]),
                        const SizedBox(height: 4),
                        const Text('يسجل هذا الاختيار لأغراض التوثيق فقط؛ لا يغيّر شدة الوحدة أو حملها تلقائيًا.',
                          style: TextStyle(fontSize: 11, color: Colors.blueGrey)),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            FilledButton.icon(onPressed: saving || sessionId == null ? null : _save, icon: const Icon(Icons.save), label: Text(saving ? 'جارٍ الحفظ...' : 'حفظ الحمل للمصارع')),
          ],
          const Divider(height: 32),
          const Text('سجل قرارات المدرب السابقة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          if (athleteId != null)
            FutureBuilder<List<Map<String, Object?>>>(
              key: ValueKey('fuzzy-decisions-$athleteId'),
              future: _decisionHistoryFor(athleteId!),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: LinearProgressIndicator(),
                  );
                }
                if (snap.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text('تعذر تحميل سجل قرارات المدرب: ${snap.error}'),
                  );
                }
                final rows = snap.data ?? const <Map<String, Object?>>[];
                if (rows.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('لم تُسجل قرارات سابقة لهذا المصارع بعد.'),
                    ),
                  );
                }
                return Column(
                  children: rows.map((row) {
                    final date = DateTime.tryParse(row['session_date'] as String? ?? '');
                    final dateLabel = date == null
                        ? (row['session_date']?.toString() ?? 'تاريخ غير متاح')
                        : _date(date.toLocal());
                    final note = (row['coach_note'] as String? ?? '').trim();
                    var trace = <dynamic>[];
                    try {
                      final decoded = jsonDecode(row['rule_trace_json'] as String? ?? '[]');
                      if (decoded is List) trace = decoded;
                    } catch (_) {
                      trace = [];
                    }
                    return Card(
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.history),
                            title: Text('${_decisionLabel(row['decision']?.toString() ?? '')} • $dateLabel'),
                            subtitle: Text(
                              '${row['objective'] ?? 'وحدة تدريبية'}\n'
                              'التوصية: ${_storedRecommendationLabel(row['recommendation']?.toString() ?? '')}'
                              '${note.isEmpty ? '' : '\nملاحظة المدرب: $note'}',
                            ),
                            isThreeLine: note.isNotEmpty,
                            trailing: Text(
                              (row['output_score'] as num?)?.toStringAsFixed(2) ?? '—',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (trace.isNotEmpty)
                            ExpansionTile(
                              title: Text('القواعد المؤثرة في القرار (${trace.length})'),
                              children: trace.take(8).whereType<Map>().map((rule) {
                                final activation = (rule['activation'] as num?)?.toDouble();
                                return ListTile(
                                  dense: true,
                                  title: Text(rule['rule']?.toString() ?? 'قاعدة ضبابية'),
                                  subtitle: Text(
                                    'النتيجة: ${rule['consequent'] ?? 'غير محددة'}'
                                    ' • درجة التفعيل: ${activation == null ? '—' : (activation * 100).toStringAsFixed(1) + '%'}',
                                  ),
                                );
                              }).toList(),
                            )
                          else
                            const Padding(
                              padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: Text('لا تتوفر تفاصيل القواعد لهذا القرار.'),
                            ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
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
