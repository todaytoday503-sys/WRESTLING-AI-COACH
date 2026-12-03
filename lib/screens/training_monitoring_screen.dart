import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../models/athlete.dart';
import '../services/training_decision_support_engine.dart';
import '../services/training_execution_coverage.dart';

class TrainingMonitoringScreen extends StatefulWidget {
  const TrainingMonitoringScreen({super.key});
  @override
  State<TrainingMonitoringScreen> createState() => _TrainingMonitoringScreenState();
}

class _TrainingMonitoringScreenState extends State<TrainingMonitoringScreen> {
  List<Athlete> _athletes = [];
  int? _athleteId;
  bool _loading = true;
  String? _error;
  Map<String,Object?>? _data;

  @override
  void initState() { super.initState(); _loadAthletes(); }

  Future<void> _loadAthletes() async {
    try {
      final athletes = await AppDatabase.instance.getAthletes();
      if (!mounted) return;
      setState(() {
        _athletes = athletes;
        _athleteId = athletes.isEmpty ? null : athletes.first.id;
        _loading = false;
      });
      if (_athleteId != null) await _refreshData();
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _refreshData() async {
    final id = _athleteId;
    if (id == null) return;
    setState(() { _loading = true; _error = null; });
    try {
      final db = await AppDatabase.instance.database;
      final planned = await db.rawQuery('''
        SELECT strftime('%Y-%W', substr(s.session_date,1,10)) AS week_key,
               MIN(substr(s.session_date,1,10)) AS first_date,
               COUNT(s.id) AS planned_units,
               SUM(CASE WHEN s.completed = 1 THEN 1 ELSE 0 END) AS completed_units,
               SUM(s.duration_minutes) AS planned_minutes
        FROM training_sessions s
        INNER JOIN training_program_athletes pa ON pa.program_id = s.program_id
        WHERE pa.athlete_id = ?
        GROUP BY week_key
        ORDER BY week_key DESC
      ''', [id]);
      final actual = await db.rawQuery('''
        SELECT strftime('%Y-%W', substr(s.session_date,1,10)) AS week_key,
               COUNT(l.id) AS load_recorded_units,
               SUM(l.actual_duration_minutes) AS actual_minutes,
               SUM(l.session_load) AS total_load,
               AVG(l.rpe) AS average_rpe
        FROM training_load_records l
        INNER JOIN training_sessions s ON s.id = l.session_id
        WHERE l.athlete_id = ?
        GROUP BY week_key
        ORDER BY week_key DESC
      ''', [id]);
      final responses = await db.rawQuery('''
        SELECT strftime('%Y-%W', substr(recorded_at,1,10)) AS week_key,
               AVG(CASE WHEN response_stage='pre' THEN readiness_level END) AS avg_readiness,
               AVG(CASE WHEN response_stage='pre' THEN sleep_quality END) AS avg_sleep,
               AVG(CASE WHEN response_stage='pre' THEN mood_level END) AS avg_mood,
               AVG(CASE WHEN response_stage='post' THEN fatigue_level END) AS avg_post_fatigue,
               AVG(soreness_level) AS avg_soreness,
               AVG(pain_score) AS avg_pain,
               MAX(pain_score) AS max_pain,
               COUNT(id) AS response_count
        FROM athlete_response_records
        WHERE athlete_id = ?
        GROUP BY week_key
        ORDER BY week_key DESC
      ''', [id]);
      final weeks = <String,Map<String,Object?>>{};
      for (final row in planned) {
        final key = row['week_key']?.toString() ?? 'غير محدد';
        weeks[key] = {
          'week_key': key, 'first_date': row['first_date'],
          'planned_units': row['planned_units'] ?? 0,
          'planned_minutes': row['planned_minutes'] ?? 0,
          'completed_units': row['completed_units'] ?? 0,
          'load_recorded_units': 0, 'actual_minutes': null,
          'total_load': null, 'average_rpe': null,
          'avg_readiness': null, 'avg_sleep': null, 'avg_mood': null,
          'avg_post_fatigue': null, 'avg_soreness': null, 'avg_pain': null,
          'max_pain': null, 'response_count': 0,
        };
      }
      for (final row in actual) {
        final key = row['week_key']?.toString() ?? 'غير محدد';
        weeks.putIfAbsent(key, () => {'week_key':key});
        weeks[key]!.addAll({
          'load_recorded_units': row['load_recorded_units'] ?? 0,
          'actual_minutes': row['actual_minutes'],
          'total_load': row['total_load'],
          'average_rpe': row['average_rpe'],
        });
      }
      for (final row in responses) {
        final key = row['week_key']?.toString() ?? 'غير محدد';
        weeks.putIfAbsent(key, () => {'week_key':key});
        weeks[key]!.addAll({
          'avg_readiness': row['avg_readiness'],
          'avg_sleep': row['avg_sleep'],
          'avg_mood': row['avg_mood'],
          'avg_post_fatigue': row['avg_post_fatigue'],
          'avg_soreness': row['avg_soreness'],
          'avg_pain': row['avg_pain'],
          'max_pain': row['max_pain'],
          'response_count': row['response_count'] ?? 0,
        });
      }
      final sorted = weeks.values.toList()
        ..sort((a,b) => (b['week_key']?.toString() ?? '').compareTo(a['week_key']?.toString() ?? ''));
      final latestResponses = await db.rawQuery('''
        SELECT response_stage, fatigue_level, readiness_level, sleep_quality,
               mood_level, soreness_level, pain_score, pain_location, symptoms,
               recorded_at
        FROM athlete_response_records
        WHERE athlete_id = ?
        ORDER BY recorded_at DESC LIMIT 8
      ''', [id]);
      final selectedAthlete = _athletes.firstWhere((a) => a.id == id);
      final assessmentRecords = await AppDatabase.instance.getTests(id);
      final approvedMappings = <Map<String, Object?>>[];
      for (final testName in assessmentRecords
          .map((row) => row['test_name']?.toString() ?? '').where((name) => name.isNotEmpty).toSet()) {
        approvedMappings.addAll(await AppDatabase.instance.getTestCapacityMappings(
          testName: testName, approvedOnly: true,
        ));
      }
      final approvedRules = await AppDatabase.instance.getKnowledgeRules(
        reviewStatus: 'approved',
        wrestlingStyle: selectedAthlete.wrestlingStyle,
      );
      final ruleSources = <int, List<Map<String, Object?>>>{};
      for (final rule in approvedRules) {
        final ruleId = rule['id'] as int;
        final sources = await AppDatabase.instance.getKnowledgeRuleSources(ruleId);
        ruleSources[ruleId] = sources.where((source) =>
          source['reference_status'] == 'approved' &&
          (source['source_page']?.toString().trim().isNotEmpty ?? false)
        ).toList();
      }
      final decisionInsights = TrainingDecisionSupportEngine.analyze(
        weeks: sorted,
        latestResponses: latestResponses,
        approvedRules: approvedRules,
        ruleSources: ruleSources,
        assessmentRecords: assessmentRecords,
        approvedMappings: approvedMappings,
      );
      if (!mounted) return;
      setState(() {
        _data = {
          'decision_insights': decisionInsights,
          'weeks': sorted,
          'latest_responses': latestResponses,
          'approved_rules': approvedRules,
          'rule_sources': ruleSources,
        };
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  String _number(Object? value, {int digits = 1}) {
    if (value == null) return '—';
    final n = value is num ? value.toDouble() : double.tryParse(value.toString());
    if (n == null) return '—';
    return n.toStringAsFixed(digits);
  }

  String _changeText(Object? current, Object? previous, {int digits = 1}) {
    if (current == null || previous == null) return '—';
    final a = current is num ? current.toDouble() : double.tryParse(current.toString());
    final b = previous is num ? previous.toDouble() : double.tryParse(previous.toString());
    if (a == null || b == null) return '—';
    final difference = a - b;
    final sign = difference > 0 ? '+' : '';
    return '$sign${difference.toStringAsFixed(digits)}';
  }

  Widget _metric(String label, String value, {String? suffix}) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.blueGrey)),
        const SizedBox(height: 5),
        Text('$value${suffix ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_loading && _athletes.isEmpty) {
      return Scaffold(appBar: AppBar(title: const Text('تحليل الحمل والاستجابة')), body: const Center(child: CircularProgressIndicator()));
    }
    if (_error != null && _athletes.isEmpty) {
      return Scaffold(appBar: AppBar(title: const Text('تحليل الحمل والاستجابة')), body: Center(child: Text('تعذر تحميل البيانات: $_error')));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('تحليل الحمل والاستجابة'), actions: [
        IconButton(onPressed: _refreshData, icon: const Icon(Icons.refresh)),
      ]),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        child: ListView(padding: const EdgeInsets.all(14), children: [
          const Card(child: Padding(padding: EdgeInsets.all(12), child: Text(
            'تعرض هذه الشاشة سجلات التطبيق كما هي: زمن الوحدات المخطط، والزمن المسجل فعليًا مع RPE، واستجابات المصارع. الحمل الداخلي = RPE × زمن التنفيذ الفعلي. لا تمثل المؤشرات تشخيصًا طبيًا أو حدودًا تلقائية آمنة/خطرة.',
          ))),
          if (_athletes.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(12), child: Text('أضف مصارعًا لعرض لوحة المتابعة.')))
          else ...[
            DropdownButtonFormField<int>(
              value: _athleteId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'اختر المصارع'),
              items: _athletes.map((a) => DropdownMenuItem<int>(value: a.id, child: Text(a.name))).toList(),
              onChanged: (v) { setState(() { _athleteId = v; _data = null; }); _refreshData(); },
            ),
            const SizedBox(height: 12),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null) Card(child: Padding(padding: const EdgeInsets.all(12), child: Text('تعذر تحديث التحليل: $_error'))),
            if (_data != null) ...[
              const Text('مساعد المدرب للتحليل واتخاذ القرار', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Card(child: Padding(padding: EdgeInsets.all(12), child: Text(
                'تحليل وصفي شفاف يجمع اكتمال البيانات والفروق الأسبوعية واستجابات المصارع والمراجع المعتمدة. لا يستخدم نموذجًا تنبؤيًا، ولا يشخّص الإصابات، ولا يحدد جرعات أو يغيّر الحمل تلقائيًا؛ القرار النهائي للمدرب.',
                style: TextStyle(color: Colors.blueGrey, fontSize: 12),
              ))),
              ...(_data!['decision_insights'] as List<TrainingDecisionInsight>).map((insight) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(padding: const EdgeInsets.all(12), child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(insight.category == 'wellbeing' ? Icons.health_and_safety_outlined : insight.category == 'evidence' ? Icons.menu_book : insight.category == 'trend' ? Icons.insights : insight.category == 'assessment' ? Icons.fitness_center : Icons.fact_check_outlined),
                      const SizedBox(width: 8),
                      Expanded(child: Text(insight.title, style: const TextStyle(fontWeight: FontWeight.bold))),
                    ]),
                    const SizedBox(height: 8),
                    Text(insight.detail),
                    const SizedBox(height: 8),
                    Text('للمدرب: ${insight.coachPrompt}', style: const TextStyle(color: Colors.blueGrey, fontSize: 12)),
                  ],
                )),
              )),
              const SizedBox(height: 12),
              const Text('المتابعة الأسبوعية', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              if ((_data!['weeks'] as List).isEmpty)
                const Card(child: Padding(padding: EdgeInsets.all(12), child: Text('لا توجد برامج مرتبطة بهذا المصارع أو لا توجد سجلات حمل بعد.')))
              else ...(_data!['weeks'] as List<Map<String,Object?>>).asMap().entries.map((entry) {
                final weekIndex = entry.key;
                final w = entry.value;
                final weekRows = _data!['weeks'] as List<Map<String,Object?>>;
                final previousWeek = weekIndex + 1 < weekRows.length ? weekRows[weekIndex + 1] : null;
                final planned = (w['planned_minutes'] as num?)?.toDouble() ?? 0;
                final actual = (w['actual_minutes'] as num?)?.toDouble();
                final timeRatio = planned > 0 && actual != null ? (actual / planned).clamp(0.0, 1.0) : 0.0;
                final recordRatio = TrainingExecutionCoverage.ratio(
                  plannedUnits: w['planned_units'],
                  loadRecordedUnits: w['load_recorded_units'],
                );
                final missingRecords = TrainingExecutionCoverage.missingRecords(
                  plannedUnits: w['planned_units'],
                  loadRecordedUnits: w['load_recorded_units'],
                );
                final week = w['week_key']?.toString() ?? '';
                return Card(margin: const EdgeInsets.only(bottom: 10), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('الأسبوع $week', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 10),
                  Row(children: [
                    _metric('وحدات مخططة', '${w['planned_units'] ?? 0}'),
                    const SizedBox(width: 8),
                    _metric('وحدات مكتملة بالبرنامج', '${w['completed_units'] ?? 0}'),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    _metric('سجلات الحمل', '${w['load_recorded_units'] ?? 0}'),
                    const SizedBox(width: 8),
                    _metric('زمن مخطط', '${_number(planned,digits:0)}', suffix:' د'),
                    const SizedBox(width: 8),
                    _metric('زمن التنفيذ المسجل مع الحمل', '${_number(actual,digits:0)}', suffix:' د'),
                  ]),
                  const SizedBox(height: 8),
                  if (actual != null && planned > 0) ...[
                    LinearProgressIndicator(value: timeRatio, minHeight: 7),
                    const SizedBox(height: 5),
                    Text('زمن التنفيذ المسجل مقارنة بالزمن المخطط: ${_number(actual/planned*100,digits:0)}%'),
                  ] else
                    Text(
                      planned <= 0
                        ? 'لا يوجد زمن مخطط للمقارنة'
                        : 'لا توجد بيانات زمن تنفيذ مسجلة مع الحمل لهذا الأسبوع',
                      style: const TextStyle(color: Colors.blueGrey, fontSize: 12),
                    ),
                  if (recordRatio != null) ...[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: recordRatio, minHeight: 7),
                    const SizedBox(height: 5),
                    Text('تغطية تسجيل الحمل لهذه الوحدات: ${_number(recordRatio * 100, digits: 0)}% — وحدات بلا سجل حمل: $missingRecords'),
                    const Text('هذا المؤشر يوضح وجود سجل حمل فقط، ولا يثبت إتمام الوحدة كاملة.', style: TextStyle(color: Colors.blueGrey, fontSize: 11)),
                  ],
                  const Divider(height: 20),
                  Row(children: [
                    _metric('الحمل الداخلي', _number(w['total_load'],digits:0), suffix:' AU'),
                    const SizedBox(width: 8),
                    _metric('متوسط RPE', _number(w['average_rpe'])),
                  ]),
                  if (w['response_count'] != null) ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      _metric('الاستعداد قبل الوحدة', _number(w['avg_readiness'])),
                      const SizedBox(width: 8),
                      _metric('جودة النوم', _number(w['avg_sleep'])),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      _metric('الحالة المزاجية قبل الوحدة', _number(w['avg_mood'])),
                      const SizedBox(width: 8),
                      _metric('تعب ما بعد الوحدة', _number(w['avg_post_fatigue'])),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      _metric('متوسط الألم العضلي', _number(w['avg_soreness'])),
                      const SizedBox(width: 8),
                      _metric('متوسط الألم الموضعي', _number(w['avg_pain']), suffix:'/10'),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      _metric('أعلى ألم مسجل', _number(w['max_pain'],digits:0), suffix:'/10'),
                      const SizedBox(width: 8),
                      _metric('عدد الاستجابات', '${w['response_count'] ?? 0}'),
                    ]),
                  ],
                  if (previousWeek != null) ...[
                    const Divider(height: 20),
                    Text(
                      'التغير عن الأسبوع السابق المتاح (${previousWeek['week_key'] ?? ''})',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      children: [
                        Chip(label: Text('الحمل: ${_changeText(w['total_load'], previousWeek['total_load'], digits: 0)}')),
                        Chip(label: Text('RPE: ${_changeText(w['average_rpe'], previousWeek['average_rpe'])}')),
                        Chip(label: Text('الاستعداد: ${_changeText(w['avg_readiness'], previousWeek['avg_readiness'])}')),
                        Chip(label: Text('النوم: ${_changeText(w['avg_sleep'], previousWeek['avg_sleep'])}')),
                        Chip(label: Text('المزاج: ${_changeText(w['avg_mood'], previousWeek['avg_mood'])}')),
                        Chip(label: Text('تعب ما بعد الوحدة: ${_changeText(w['avg_post_fatigue'], previousWeek['avg_post_fatigue'])}')),
                        Chip(label: Text('الألم العضلي: ${_changeText(w['avg_soreness'], previousWeek['avg_soreness'])}')),
                        Chip(label: Text('الألم الموضعي: ${_changeText(w['avg_pain'], previousWeek['avg_pain'])}')),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'القيم تمثل فروقًا وصفية عن آخر أسبوع تتوافر له بيانات، ولا تعني الزيادة أو النقصان تحسنًا أو تراجعًا تلقائيًا، ولا تُصدر قرارًا آليًا بتعديل الحمل.',
                      style: TextStyle(color: Colors.blueGrey, fontSize: 12),
                    ),
                  ] else ...[
                    const SizedBox(height: 6),
                    const Text(
                      'لا توجد بيانات أسبوع أسبق متاحة للمقارنة.',
                      style: TextStyle(color: Colors.blueGrey, fontSize: 12),
                    ),
                  ],
                ])));
              }),
              const SizedBox(height: 10),
              const Text('القواعد العلمية المعتمدة للمراجعة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Card(child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'تعرض هذه القائمة قواعد علمية سبق اعتمادها ومرتبطة بأسلوب المصارعة المحدد للمصارع. هي مصادر مساندة لمراجعة المدرب وليست توصيات آلية مستنتجة من بيانات هذا المصارع، ولا تحدد جرعات أو تعديلات للحمل.',
                  style: TextStyle(color: Colors.blueGrey, fontSize: 12),
                ),
              )),
              if ((_data!['approved_rules'] as List<Map<String, Object?>>).isEmpty)
                const Card(child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('لا توجد حاليًا قواعد علمية معتمدة لهذا الأسلوب. راجع مكتبة المعرفة واعتماد القواعد بعد التحقق من المراجع والصفحات.'),
                ))
              else
                ...(_data!['approved_rules'] as List<Map<String, Object?>>).map((rule) {
                  final ruleId = rule['id'] as int;
                  final sources = (_data!['rule_sources'] as Map<int, List<Map<String, Object?>>>)[ruleId] ?? [];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ExpansionTile(
                      title: Text(rule['title']?.toString() ?? 'قاعدة علمية'),
                      subtitle: Text('المجال: ${rule['domain'] ?? 'غير محدد'} • قوة الدليل: ${rule['evidence_level'] ?? 'غير محددة'}'),
                      childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      children: [
                        Align(alignment: Alignment.centerRight, child: Text(rule['rule_text']?.toString() ?? '')),
                        const SizedBox(height: 8),
                        const Align(alignment: Alignment.centerRight, child: Text('شروط التطبيق', style: TextStyle(fontWeight: FontWeight.bold))),
                        Align(alignment: Alignment.centerRight, child: Text(rule['application_conditions']?.toString() ?? 'غير مسجلة')),
                        const SizedBox(height: 8),
                        const Align(alignment: Alignment.centerRight, child: Text('التحذيرات', style: TextStyle(fontWeight: FontWeight.bold))),
                        Align(alignment: Alignment.centerRight, child: Text((rule['cautions']?.toString().isNotEmpty ?? false) ? rule['cautions'].toString() : 'لا توجد تحذيرات مسجلة')),
                        const Divider(),
                        const Align(alignment: Alignment.centerRight, child: Text('المصادر والصفحات', style: TextStyle(fontWeight: FontWeight.bold))),
                        if (sources.isEmpty)
                          const Align(alignment: Alignment.centerRight, child: Text('لا توجد إحالات مصدرية متاحة؛ لا تستخدم هذه القاعدة كتوصية.')),
                        ...sources.map((source) => Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${source['reference_title'] ?? 'مرجع'} — ${source['authors'] ?? 'المؤلف غير محدد'} (${source['publication_year'] ?? 'د.ت'})'),
                              Text('الصفحة / القسم: ${source['source_page'] ?? 'غير محدد'}', style: const TextStyle(fontSize: 12)),
                              if ((source['evidence_note']?.toString().isNotEmpty ?? false))
                                Text('دلالة المصدر: ${source['evidence_note']}', style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                        )),
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 10),
              const Text('أحدث استجابات المصارع', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ...(_data!['latest_responses'] as List<Map<String,Object?>>).map((r) {
                final pre = r['response_stage'] == 'pre';
                final dt = DateTime.tryParse(r['recorded_at']?.toString() ?? '')?.toLocal();
                final date = dt == null ? '' : '${dt.day}/${dt.month}/${dt.year}';
                return Card(child: ListTile(
                  leading: Icon(pre ? Icons.login : Icons.logout, color: pre ? Colors.blue : Colors.deepOrange),
                  title: Text('${pre ? 'قبل الوحدة' : 'بعد الوحدة'} • $date'),
                  subtitle: Text('التعب ${r['fatigue_level']}/5 • الألم العضلي ${r['soreness_level']}/5 • الألم الموضعي ${r['pain_score']}/10'
                    '${pre ? ' • الاستعداد ${r['readiness_level']}/5 • النوم ${r['sleep_quality']}/5' : ''}'
                    '${(r['pain_location']?.toString().isNotEmpty ?? false) ? '\nمكان الألم: ${r['pain_location']}' : ''}'),
                ));
              }),
              if ((_data!['latest_responses'] as List).isEmpty)
                const Card(child: Padding(padding: EdgeInsets.all(12), child: Text('لم تسجل استجابات لهذا المصارع بعد.'))),
            ],
          ],
        ]),
      ),
    );
  }
}
