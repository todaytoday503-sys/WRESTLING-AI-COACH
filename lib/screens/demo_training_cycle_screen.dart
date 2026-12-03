import 'dart:convert';

import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../services/demo_measurement_comparison.dart';
import '../services/demo_cycle_report.dart';
import 'demo_cycle_report_screen.dart';
import '../services/demo_training_blueprint.dart';

class DemoTrainingCycleScreen extends StatefulWidget {
  const DemoTrainingCycleScreen({super.key});

  @override
  State<DemoTrainingCycleScreen> createState() => _DemoTrainingCycleScreenState();
}

class _DemoTrainingCycleScreenState extends State<DemoTrainingCycleScreen> {
  static const _models = <Map<String, Object>>[
    {
      'title': 'النموذج التأسيسي للمصارعة',
      'style': 'حرة ورومانية',
      'objective': 'التعرف على الوقفة والتحرك والاتزان والتحكم في المسافة.',
      'goals': ['التحكم الحركي والاتزان', 'التوافق وسرعة الاستجابة', 'الوقفة والتحرك والتمركز'],
      'sessions': [
        'الوحدة 1: الوقفة والتحرك وتغيير الاتجاه',
        'الوحدة 2: تغيير المستوى والدخول الفني',
        'الوحدة 3: مواقف لعب مبسطة ومقيدة',
      ],
      'drills': ['تدريبات التحرك في وضع المصارعة', 'تدريبات تغيير الاتجاه استجابة لإشارة', 'تدريبات الحفاظ على الوقفة والاتزان مع شريك'],
    },
    {
      'title': 'نموذج الانتقال بين الهجوم والدفاع',
      'style': 'المصارعة الحرة',
      'objective': 'التعرف على قرارات بدء الهجوم والاستجابة للدفاع والتحول إلى موقف مضاد.',
      'goals': ['سرعة الاستجابة الحركية', 'توقيت الهجوم', 'الدفاع ضد الاختراق', 'الانتقال من الدفاع إلى الهجوم المضاد'],
      'sessions': [
        'الوحدة 1: قراءة المسافة وبدء الهجوم',
        'الوحدة 2: إيقاف الاختراق والدفاع',
        'الوحدة 3: مواقف انتقالية وهجوم مضاد',
      ],
      'drills': ['تدريبات الخداع وتغيير المستوى', 'تدريبات إيقاف الاختراق', 'مواقف مصارعة مقيدة مع تسجيل القرار'],
    },
    {
      'title': 'نموذج مسكات الجذع والرميات',
      'style': 'المصارعة الرومانية',
      'objective': 'التعرف على التحكم في الجذع والذراعين والتمركز والتحضير للرمي.',
      'goals': ['التحكم في الجذع والذراعين', 'التمركز وتغيير اتجاه القوة', 'الربط الفني بين المسكة والرمي'],
      'sessions': [
        'الوحدة 1: المسك والتحكم',
        'الوحدة 2: التمركز والتحضير للرمي',
        'الوحدة 3: تطبيق موقفي من مسكات الجذع',
      ],
      'drills': ['تدريبات الدخول إلى المسكة', 'تدريبات تحريك المنافس من مسكة الجذع', 'مواقف فنية مقيدة مع شريك'],
    },
  ];

  late Future<List<Map<String, Object?>>> _roster;
  Map<String, Object?>? _profile;
  int? _athleteId;
  String _modelTitle = _models.first['title'] as String;
  final Set<String> _selectedGoals = {};
  int _rpe = 5;
  int _duration = 45;
  Map<String, Object?>? _selectedTest;
  final TextEditingController _followUpController = TextEditingController();
  Map<String, Object?>? _comparison;
  bool _loadingProfile = false;
  bool _savingRun = false;
  List<Map<String, Object?>> _savedRuns = [];

  @override
  void initState() {
    super.initState();
    _roster = AppDatabase.instance.getDemoAthletes();
    _loadSavedRuns();
  }

  @override
  void dispose() {
    _followUpController.dispose();
    super.dispose();
  }

  Map<String, Object> get _selectedModel =>
      _models.firstWhere((model) => model['title'] == _modelTitle);

  Future<void> _loadSavedRuns() async {
    try {
      final rows = await AppDatabase.instance.getDemoCycleRuns();
      if (mounted) setState(() => _savedRuns = rows);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تحميل سجل السيناريوهات التجريبية: $error')),
        );
      }
    }
  }

  Future<void> _saveCurrentRun() async {
    if (_profile == null || _athleteId == null || _savingRun) return;
    final athlete = _profile!['athlete'] as Map<String, Object?>;
    final selectedTest = _selectedTest;
    final hasComparison = _comparison != null && selectedTest != null;
    setState(() => _savingRun = true);
    try {
      await AppDatabase.instance.saveDemoCycleRun(
        athleteId: _athleteId!,
        athleteName: athlete['name']?.toString() ?? 'مصارع تجريبي',
        wrestlingStyle: athlete['wrestling_style']?.toString() ?? 'غير محدد',
        modelTitle: _modelTitle,
        modelSnapshot: _selectedModel,
        selectedGoals: _selectedGoals.toList()..sort(),
        rpe: _rpe.toDouble(),
        actualDurationMinutes: _duration,
        selectedTestName: hasComparison ? selectedTest['test_name']?.toString() : null,
        baselineValue: hasComparison ? (selectedTest['result_value'] as num?)?.toDouble() : null,
        followUpValue: hasComparison ? double.tryParse(_followUpController.text.trim()) : null,
        comparison: _comparison,
      );
      await _loadSavedRuns();
      if (!mounted) return;
      setState(() => _savingRun = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ السيناريو في سجل تجريبي منفصل عن سجلات اللاعبين الحقيقية.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _savingRun = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ السيناريو: $error')),
      );
    }
  }

  Future<void> _restoreSavedRun(Map<String, Object?> run) async {
    final athleteId = run['athlete_id'] as int?;
    if (athleteId == null) return;
    await _selectAthlete(athleteId);
    if (!mounted || _profile == null) return;
    final modelTitle = run['model_title']?.toString() ?? _models.first['title'] as String;
    final modelExists = _models.any((model) => model['title'] == modelTitle);
    final goals = (jsonDecode(run['selected_goals_json']?.toString() ?? '[]') as List)
        .map((value) => value.toString()).toList();
    final snapshot = run['comparison_json']?.toString();
    final comparison = snapshot == null
        ? null
        : Map<String, Object?>.from(jsonDecode(snapshot) as Map);
    final tests = _latestTests((_profile!['tests'] as List).cast<Map<String, Object?>>());
    final testName = run['selected_test_name']?.toString();
    final matchingTests = testName == null
        ? <Map<String, Object?>>[]
        : tests.where((test) => test['test_name'] == testName).toList();
    final selectedTest = matchingTests.isEmpty
        ? null
        : Map<String, Object?>.from(matchingTests.first);
    // Restore the exact baseline saved with this scenario. The athlete's
    // latest test may have changed since the scenario was originally saved.
    if (selectedTest != null && run['baseline_value'] is num) {
      selectedTest['result_value'] = run['baseline_value'];
    }
    setState(() {
      _modelTitle = modelExists ? modelTitle : _models.first['title'] as String;
      _selectedGoals
        ..clear()
        ..addAll(goals);
      _rpe = (run['rpe'] as num?)?.round().clamp(0, 10).toInt() ?? 5;
      _duration = (run['actual_duration_minutes'] as num?)?.toInt() ?? 45;
      _selectedTest = selectedTest;
      _comparison = comparison;
      _followUpController.text = run['follow_up_value']?.toString() ?? '';
    });
  }

  Widget _savedRunsPanel() {
    if (_savedRuns.isEmpty) {
      return const Text('لم تحفظ سيناريوهات تجريبية بعد. يمكنك حفظ السيناريو الحالي ثم العودة إليه لاحقًا.');
    }
    return Column(
      children: _savedRuns.map((run) {
        final date = DateTime.tryParse(run['created_at']?.toString() ?? '');
        final dateLabel = date == null
            ? 'تاريخ غير متاح'
            : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
        return Card(
          child: ListTile(
            leading: const Icon(Icons.history),
            title: Text('${run['athlete_name']} • ${run['model_title']}'),
            subtitle: Text('$dateLabel • الحمل ${run['session_load']} AU'),
            trailing: const Icon(Icons.restore),
            onTap: () => _restoreSavedRun(run),
          ),
        );
      }).toList(),
    );
  }

  List<Map<String, Object?>> _latestTests(List<Map<String, Object?>> tests) {
    final latest = <String, Map<String, Object?>>{};
    for (final test in tests) {
      latest[test['test_name']?.toString() ?? 'اختبار غير مسمى'] = test;
    }
    return latest.values.toList()
      ..sort((a, b) => (a['test_name'] ?? '').toString()
          .compareTo((b['test_name'] ?? '').toString()));
  }

  Future<void> _selectAthlete(int? id) async {
    if (id == null) return;
    setState(() {
      _athleteId = id;
      _profile = null;
      _selectedTest = null;
      _comparison = null;
      _followUpController.clear();
      _loadingProfile = true;
    });
    try {
      final result = await AppDatabase.instance.getDemoAthleteScenarioData(id);
      if (!mounted) return;
      setState(() {
        _profile = result;
        _loadingProfile = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingProfile = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر فتح الملف التجريبي: $error')),
      );
    }
  }

  Widget _panel(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        ...children,
      ]),
    ),
  );

  Widget _athleteSelector() => FutureBuilder<List<Map<String, Object?>>>(
    future: _roster,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) return Text('تعذر تحميل قائمة المصارعين: ${snapshot.error}');
      final athletes = snapshot.data ?? [];
      if (athletes.isEmpty) return const Text('لا توجد بيانات تجريبية متاحة.');
      return DropdownButtonFormField<int>(
        value: _athleteId,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'اختر مصارعًا تجريبيًا'),
        items: athletes.map((athlete) => DropdownMenuItem<int>(
          value: athlete['id'] as int,
          child: Text('${athlete['name']} — ${athlete['wrestling_style']}'),
        )).toList(),
        onChanged: _selectAthlete,
      );
    },
  );

  Widget _athleteMeasurements() {
    if (_loadingProfile) return const LinearProgressIndicator();
    if (_profile == null) return const Text('اختر مصارعًا لعرض ملفه وقياساته التجريبية.');
    final athlete = _profile!['athlete'] as Map<String, Object?>;
    final tests = _latestTests(
      (_profile!['tests'] as List).cast<Map<String, Object?>>(),
    );
    final weights = (_profile!['weights'] as List).cast<Map<String, Object?>>();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${athlete['name']} • ${athlete['wrestling_style']}'),
      Text('الخبرة التدريبية: ${athlete['training_experience_years'] ?? '—'} سنة'),
      const SizedBox(height: 6),
      Text('عدد القياسات المسجلة: ${(_profile!['tests'] as List).length} • سجلات الوزن: ${weights.length}'),
      const Divider(),
      if (tests.isEmpty) const Text('لا توجد نتائج اختبارات لهذا المصارع.'),
      ...tests.map((test) => ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(test['test_name']?.toString() ?? 'اختبار'),
        subtitle: Text(
          '${test['result_value'] ?? '—'} ${test['unit'] ?? ''} • ${test['recorded_at'] ?? ''}\n'
          'قيمة افتراضية للتجربة فقط، وليست معيارًا لتصنيف المستوى.',
        ),
        trailing: const Icon(Icons.science_outlined),
      )),
      if (weights.isNotEmpty)
        Text('آخر وزن مسجل تجريبيًا: ${weights.last['weight_kg']} كجم'),
    ]);
  }

  Widget _modelAndGoals() {
    final model = _selectedModel;
    final goals = (model['goals'] as List).cast<String>();
    final sessions = (model['sessions'] as List).cast<String>();
    final drills = (model['drills'] as List).cast<String>();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DropdownButtonFormField<String>(
        value: _modelTitle,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'النموذج التدريبي التجريبي'),
        items: _models.map((model) => DropdownMenuItem(
          value: model['title'] as String,
          child: Text(model['title'] as String, overflow: TextOverflow.ellipsis),
        )).toList(),
        onChanged: (value) => setState(() {
          _modelTitle = value ?? _modelTitle;
          _selectedGoals.clear();
          _comparison = null;
        }),
      ),
      const SizedBox(height: 8),
      Text('الهدف العام: ${model['objective']}'),
      Text('الأسلوب: ${model['style']}'),
      const SizedBox(height: 8),
      const Text('اختر الأهداف التي تريد استعراضها في السيناريو:'),
      ...goals.map((goal) => CheckboxListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        value: _selectedGoals.contains(goal),
        title: Text(goal),
        controlAffinity: ListTileControlAffinity.leading,
        onChanged: (checked) => setState(() {
          if (checked == true) {
            _selectedGoals.add(goal);
          } else {
            _selectedGoals.remove(goal);
          }
        }),
      )),
      const Divider(),
      const Text('الوحدات المقترحة في النموذج:'),
      ...sessions.map((session) => ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.calendar_view_week_outlined),
        title: Text(session),
      )),
      const Text('أمثلة تدريبات:'),
      ...drills.map((drill) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Text('• $drill'),
      )),
      const SizedBox(height: 6),
      const Text(
        'هذا نموذج توضيحي غير معتمد علميًا؛ لا يحدد جرعات أو شدة أو أحمالًا واجبة التطبيق.',
        style: TextStyle(fontSize: 12, color: Colors.blueGrey),
      ),
    ]);
  }


  Widget _programBlueprint() {
    final program = DemoTrainingBlueprint.program;
    final blocks = DemoTrainingBlueprint.unitBlocks;
    final total = DemoTrainingBlueprint.unitDurationMinutes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(program['title'] as String,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text('المدة: ${program['weeks']} أسابيع • ${program['sessionsPerWeek']} وحدات أسبوعيًا • نموذج تعليمي افتراضي'),
        const SizedBox(height: 8),
        const Text('مراحل المثال وتدرج محتواه:',
            style: TextStyle(fontWeight: FontWeight.w600)),
        ...DemoTrainingBlueprint.phases.map((phase) => Card(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: ListTile(
            dense: true,
            title: Text('${phase['name']} • الأسابيع ${phase['weeks']}'),
            subtitle: Text(phase['focus'] as String),
          ),
        )),
        const Divider(),
        Text('توزيع الوحدة النموذجية ($total دقيقة)',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        ...blocks.map((block) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(block['title'] as String,
                      style: const TextStyle(fontWeight: FontWeight.w600))),
                  Text('${block['minutes']} د',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              Text(block['content'] as String),
              Text('مثال جرعة/تنظيم: ${block['dose']}',
                  style: const TextStyle(fontSize: 12, color: Colors.blueGrey)),
            ],
          ),
        )),
        const Divider(),
        const Text(
          'سبب اختيار هذا المثال: يوضح الانتقال من الإعداد الحركي إلى تعلم المهارة ثم الاستجابة لمثير وموقف مقيد، مع وقت للملاحظات والاستشفاء. الأرقام لتنظيم العرض فقط وليست جرعات موصى بها.',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 6),
        Text('إجمالي توزيع الزمن: $total دقيقة (إحماء + جزء رئيسي + ختام).',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        const Text(
          'تنبيه: هذا قالب افتراضي لا يُعتمد تلقائيًا. يراجع المدرب العمر التدريبي والنضج البيولوجي والمهارة والسلامة والاستجابة الفردية والمراجع قبل تحديد الشدة والتكرار والراحة أو التطبيق.',
          style: TextStyle(fontSize: 12, color: Colors.blueGrey),
        ),
      ],
    );
  }

  Widget _loadSimulation() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('شدة الجهد المدخلة افتراضيًا (RPE)'),
      Slider(
        value: _rpe.toDouble(),
        min: 1,
        max: 10,
        divisions: 9,
        label: '$_rpe',
        onChanged: (value) => setState(() => _rpe = value.round()),
      ),
      Text('RPE: $_rpe / 10'),
      const SizedBox(height: 4),
      const Text('الزمن الفعلي الافتراضي للوحدة (دقيقة)'),
      Slider(
        value: _duration.toDouble(),
        min: 20,
        max: 120,
        divisions: 20,
        label: '$_duration دقيقة',
        onChanged: (value) => setState(() => _duration = value.round()),
      ),
      Text('الحمل الحسابي الافتراضي: ${_rpe * _duration} وحدة اعتباطية (RPE × الزمن).'),
      const Text(
        'قيمة حسابية للتدريب على الواجهة فقط، وليست حدًا آمنًا أو توصية حمل ولا تُحفظ في سجلات التدريب الحقيقية.',
        style: TextStyle(fontSize: 12, color: Colors.blueGrey),
      ),
      const SizedBox(height: 10),
      FilledButton.icon(
        onPressed: _profile == null || _savingRun ? null : _saveCurrentRun,
        icon: const Icon(Icons.save_outlined),
        label: Text(_savingRun ? 'جارٍ حفظ السيناريو...' : 'حفظ السيناريو التجريبي'),
      ),
    ],
  );

  Widget _remeasurement() {
    final tests = _profile == null
        ? <Map<String, Object?>>[]
        : _latestTests((_profile!['tests'] as List).cast<Map<String, Object?>>());
    if (tests.isEmpty) return const Text('اختر مصارعًا لديه اختبار تجريبي لعرض المقارنة.');
    final selected = _selectedTest;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DropdownButtonFormField<Map<String, Object?>>(
        value: selected,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'اختر الاختبار لإعادة القياس الافتراضية'),
        items: tests.map((test) => DropdownMenuItem(
          value: test,
          child: Text(test['test_name']?.toString() ?? 'اختبار'),
        )).toList(),
        onChanged: (value) => setState(() {
          _selectedTest = value;
          _comparison = null;
          _followUpController.clear();
        }),
      ),
      if (selected != null) ...[
        const SizedBox(height: 8),
        Text('القياس السابق: ${selected['result_value']} ${selected['unit'] ?? ''}'),
        TextField(
          controller: _followUpController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: InputDecoration(
            labelText: 'أدخل قيمة القياس الافتراضي اللاحق',
            suffixText: selected['unit']?.toString(),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () {
            final baseline = (selected['result_value'] as num?)?.toDouble();
            final followUp = double.tryParse(_followUpController.text.trim());
            if (baseline == null || followUp == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('أدخل قيمة رقمية صحيحة للمقارنة.')),
              );
              return;
            }
            final result = DemoMeasurementComparison.compare(
              testName: selected['test_name']?.toString() ?? 'اختبار',
              baseline: baseline,
              followUp: followUp,
              unit: selected['unit']?.toString() ?? '',
              lowerIsBetter: DemoMeasurementComparison.lowerIsBetterFromJson(selected['values_json']),
            );
            setState(() => _comparison = result);
          },
          icon: const Icon(Icons.compare_arrows),
          label: const Text('عرض المقارنة الافتراضية'),
        ),
      ],
      if (_comparison != null) Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('الفرق الرقمي: ${_comparison!['difference']} ${_comparison!['unit']}'),
            Text(_comparison!['direction']?.toString() ?? ''),
            Text(_comparison!['interpretation']?.toString() ?? '',
              style: const TextStyle(fontSize: 12, color: Colors.blueGrey)),
          ]),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('محاكاة دورة التدريب التجريبية')),
    body: ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
              Row(children: [
                Icon(Icons.science_outlined),
                SizedBox(width: 8),
                Expanded(child: Text('بيئة افتراضية معزولة', style: TextStyle(fontWeight: FontWeight.bold))),
              ]),
              SizedBox(height: 6),
              Text('كل البيانات والاختيارات والحمل وإعادة القياس في هذه الشاشة تجريبية. يمكن حفظ السيناريوهات في سجل منفصل لاستعادتها لاحقًا، دون إنشاء برامج حقيقية أو تغيير سجلات التدريب والاختبارات الفعلية.'),
            ]),
          ),
        ),
        _panel('1. اختيار المصارع التجريبي', [_athleteSelector()]),
        _panel('2. ملف الاختبارات والقياسات', [_athleteMeasurements()]),
        _panel('3. اختيار النموذج والأهداف', [_modelAndGoals()]),
        _panel('4. مثال برنامج تدريبي ووحدة كاملة', [_programBlueprint()]),
        _panel('5. محاكاة متابعة الحمل', [_loadSimulation()]),
        _panel('6. إعادة القياس والمقارنة', [_remeasurement()]),
        _panel('7. التقرير التحليلي التجريبي الموحد', [
          const Text('يجمع التقرير بيانات المصارع والاختبارات والأهداف والنموذج التدريبي والحمل والمقارنة الرقمية المتاحة.'),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _profile == null
                ? null
                : () {
                    final athlete = _profile!['athlete'] as Map<String, Object?>;
                    final tests = (_profile!['tests'] as List)
                        .cast<Map<String, Object?>>();
                    final report = DemoCycleReport.build(
                      athlete: athlete,
                      tests: tests,
                      selectedGoals: _selectedGoals.toList()..sort(),
                      trainingModel: _selectedModel,
                      rpe: _rpe,
                      actualDurationMinutes: _duration,
                      comparison: _comparison,
                    );
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => DemoCycleReportScreen(report: report),
                    ));
                  },
            icon: const Icon(Icons.analytics_outlined),
            label: const Text('إنشاء وعرض التقرير التجريبي'),
          ),
        ]),
        _panel('8. السيناريوهات التجريبية المحفوظة', [
          _savedRunsPanel(),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _loadSavedRuns,
              icon: const Icon(Icons.refresh),
              label: const Text('تحديث السجل'),
            ),
          ),
        ]),
        _panel('9. ملخص السيناريو', [
          Text('المصارع: ${_profile?['athlete'] is Map ? (_profile!['athlete'] as Map)['name'] : 'لم يتم الاختيار'}'),
          Text('النموذج: $_modelTitle'),
          Text('الأهداف المختارة: ${_selectedGoals.isEmpty ? 'لم يتم اختيار أهداف' : _selectedGoals.join('، ')}'),
          Text('الحمل الحسابي التجريبي: ${_rpe * _duration} وحدة اعتباطية'),
          const Text('لا توجد توصية آلية أو اعتماد علمي أو حفظ للبيانات في هذا السيناريو.',
            style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
        ]),
      ],
    ),
  );
}
