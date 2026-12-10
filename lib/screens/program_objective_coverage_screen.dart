import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../services/program_objective_coverage_analysis.dart';

class ProgramObjectiveCoverageScreen extends StatefulWidget {
  final Map<String, Object?> program;

  const ProgramObjectiveCoverageScreen({super.key, required this.program});

  @override
  State<ProgramObjectiveCoverageScreen> createState() =>
      _ProgramObjectiveCoverageScreenState();
}

class _ProgramObjectiveCoverageScreenState
    extends State<ProgramObjectiveCoverageScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, Object?>> _roster = [];
  List<ProgramObjectiveCoverage> _coverage = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final db = AppDatabase.instance;
      final programId = widget.program['id'] as int;
      final results = await Future.wait([
        db.getTrainingProgramAthletes(programId),
        db.getProgramAthleteObjectives(programId),
        db.getTestCapacityMappings(approvedOnly: true),
      ]);
      final roster = results[0] as List<Map<String, Object?>>;
      final objectives = results[1] as List<Map<String, Object?>>;
      final mappings = results[2] as List<Map<String, Object?>>;
      final records = <int, List<Map<String, Object?>>>{};
      for (final athlete in roster) {
        final athleteId = athlete['id'] as int;
        records[athleteId] = await db.getTests(athleteId);
      }
      final coverage = ProgramObjectiveCoverageAnalysis.build(
        objectives: objectives,
        approvedMappings: mappings,
        recordsByAthlete: records,
      );
      if (!mounted) return;
      setState(() {
        _roster = roster;
        _coverage = coverage;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _importApprovedTargets() async {
    try {
      final count = await AppDatabase.instance.importApprovedDevelopmentTargetsToProgram(
        widget.program['id'] as int,
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(count == 0
          ? 'لا توجد أهداف معتمدة جديدة للمصارعين المرتبطين بهذا البرنامج.'
          : 'تم نقل $count هدفاً معتمداً إلى أهداف البرنامج الفردية.'),
      ));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر نقل الأهداف المعتمدة: $error')),
      );
    }
  }

  String _date(String? value) {
    if (value == null) return 'غير محدد';
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value;
    return '${parsed.day.toString().padLeft(2, '0')}/${parsed.month.toString().padLeft(2, '0')}/${parsed.year}';
  }

  Widget _metric(String title, String value, IconData icon) => Expanded(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11)),
        ]),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final withRecords = _coverage.where((item) => item.hasRecordedData).length;
    final withoutMapping = _coverage.where((item) => !item.hasApprovedMapping).length;
    final withoutRecord = _coverage.where((item) => item.hasApprovedMapping && !item.hasRecordedData).length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('متابعة أهداف البرنامج'),
        actions: [IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh), tooltip: 'تحديث البيانات')],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('تعذر تحميل بيانات الأهداف: $_error')))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(widget.program['name']?.toString() ?? 'البرنامج التدريبي',
                      style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('الهدف العام للبرنامج', style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Text(widget.program['objective']?.toString().trim().isNotEmpty == true
                              ? widget.program['objective'].toString()
                              : 'لم يُسجل هدف عام لهذا البرنامج.'),
                          const SizedBox(height: 8),
                          const Text('يُعرض الهدف العام كما حدده المدرب. لا يحوله التطبيق تلقائيًا إلى نتيجة اختبار أو حكم على تحقق الهدف.',
                            style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: _importApprovedTargets,
                      icon: const Icon(Icons.playlist_add_check_circle_outlined),
                      label: const Text('نقل الأهداف المعتمدة من مراجعة المصارعين'),
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      _metric('أهداف فردية', _coverage.length.toString(), Icons.flag_outlined),
                      _metric('لها قياسات مسجلة', withRecords.toString(), Icons.fact_check_outlined),
                      _metric('دون ربط معتمد', withoutMapping.toString(), Icons.link_off),
                    ]),
                    Row(children: [
                      _metric('مرتبطة بلا نتائج', withoutRecord.toString(), Icons.pending_actions),
                      _metric('مصارعو البرنامج', _roster.length.toString(), Icons.groups_outlined),
                    ]),
                    const SizedBox(height: 8),
                    if (_roster.isEmpty)
                      const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('لا توجد قائمة مصارعين مرتبطة بهذا البرنامج.')))
                    else if (_coverage.isEmpty)
                      const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('لم تُسجل أهداف فردية للمصارعين في هذا البرنامج بعد.')))
                    else ..._coverage.map((item) => Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(item.athleteName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          const SizedBox(height: 4),
                          Text('الهدف الفردي: ${item.objective}'),
                          const Divider(),
                          ...item.measurements.map((measurement) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(measurement.testName == 'غير محدد'
                                  ? measurement.status
                                  : '${measurement.testName} (${measurement.unit})',
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(measurement.status,
                                style: TextStyle(color: measurement.hasRecordedData
                                  ? Colors.green.shade700 : Colors.blueGrey)),
                              if (measurement.latestValue != null)
                                Text('أحدث نتيجة: ${measurement.latestValue} ${measurement.unit} • ${_date(measurement.latestDate)} • عدد السجلات: ${measurement.recordCount}'),
                              Text(measurement.detail, style: const TextStyle(fontSize: 12)),
                              if (measurement.sourceTitle?.isNotEmpty == true)
                                Text('المصدر: ${measurement.sourceTitle} • الصفحة/القسم: ${measurement.sourcePage ?? 'غير محدد'}',
                                  style: const TextStyle(fontSize: 12, color: Colors.blueGrey)),
                            ]),
                          )),
                        ]),
                      ),
                    )),
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('تنبيه تفسيري: وجود قياس مسجل يعني توافر بيانات فقط، ولا يعني أن الهدف تحقق أو أن مستوى المصارع تحسن. يلزم تكرار القياس ببروتوكول وظروف متوافقة، ثم مراجعة المدرب للأدلة.',
                          style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ],
                ),
    );
  }
}
