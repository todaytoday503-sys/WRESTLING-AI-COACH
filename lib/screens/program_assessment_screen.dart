import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../database/app_database.dart';
import '../services/program_assessment_pdf.dart';

class ProgramAssessmentScreen extends StatefulWidget {
  final int programId;
  final String programName;
  final String initialStage;
  const ProgramAssessmentScreen({super.key, required this.programId, required this.programName, this.initialStage = 'pre'});

  @override
  State<ProgramAssessmentScreen> createState() => _ProgramAssessmentScreenState();
}

class _ProgramAssessmentScreenState extends State<ProgramAssessmentScreen> {
  List<Map<String, Object?>> _athletes = [];
  List<Map<String, Object?>> _records = [];
  int? _athleteId;
  late String _stage = widget.initialStage;
  String _direction = 'higher';
  bool _loading = true;
  bool _saving = false;
  final _testName = TextEditingController();
  final _unit = TextEditingController();
  final _value = TextEditingController();
  final _notes = TextEditingController();

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() {
    _testName.dispose(); _unit.dispose(); _value.dispose(); _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final athletes = await AppDatabase.instance.getTrainingProgramAthletes(widget.programId);
      final records = await AppDatabase.instance.getProgramTestRecords(widget.programId);
      if (!mounted) return;
      setState(() {
        _athletes = athletes;
        _records = records;
        if (_athleteId == null || !athletes.any((a) => a['id'] == _athleteId)) {
          _athleteId = athletes.isEmpty ? null : athletes.first['id'] as int;
        }
        _loading = false;
      });
    } catch (error) {
      if (mounted) { setState(() => _loading = false); _message('تعذر تحميل قياسات البرنامج: $error'); }
    }
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  String _testKey(String value) => value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  Future<void> _shareReport() async {
    final athleteId = _athleteId;
    if (athleteId == null) { _message('لا يوجد مصارعون مرتبطون بالبرنامج'); return; }
    setState(() => _saving = true);
    try {
      final programs = await AppDatabase.instance.getTrainingPrograms();
      final program = programs.firstWhere((p) => p['id'] == widget.programId);
      final athletes = await AppDatabase.instance.getTrainingProgramAthletes(widget.programId);
      final records = await AppDatabase.instance.getProgramTestRecords(widget.programId);
      final sessions = await AppDatabase.instance.getTrainingSessions(widget.programId);
      for (final session in sessions) {
        final exercises = await AppDatabase.instance.getSessionExercises(session['id'] as int);
        for (final exercise in exercises) {
          exercise['individual_doses'] =
              await AppDatabase.instance.getSessionExerciseAthleteDoses(exercise['id'] as int);
        }
        session['exercises'] = exercises;
      }
      final bytes = await ProgramAssessmentPdf.build(
        program: program, athletes: athletes, records: records, sessions: sessions,
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'program_assessment_${widget.programId}.pdf',
      );
    } catch (error) {
      _message('تعذر إعداد تقرير البرنامج PDF: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save() async {
    final athleteId = _athleteId;
    final name = _testName.text.trim();
    final unit = _unit.text.trim();
    final result = double.tryParse(_value.text.trim().replaceAll(',', '.'));
    if (athleteId == null) { _message('لا يوجد مصارع مرتبط بهذا البرنامج'); return; }
    if (name.isEmpty || unit.isEmpty || result == null || result < 0) {
      _message('أدخل اسم الاختبار ووحدة القياس ونتيجة رقمية غير سالبة'); return;
    }
    setState(() => _saving = true);
    try {
      await AppDatabase.instance.saveProgramTestRecord(
        programId: widget.programId, athleteId: athleteId,
        testKey: _testKey(name), testName: name, measurementStage: _stage,
        resultValue: result, unit: unit, direction: _direction,
        measuredAt: DateTime.now().toIso8601String(), notes: _notes.text,
      );
      _value.clear(); _notes.clear();
      await _load();
      if (mounted) _message(_stage == 'pre' ? 'تم حفظ القياس القبلي داخل هذا البرنامج' : 'تم حفظ القياس البعدي داخل هذا البرنامج');
    } catch (error) { _message('تعذر حفظ القياس: $error'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  List<Map<String, Object?>> get _athleteRecords =>
      _records.where((r) => r['athlete_id'] == _athleteId).toList();

  List<Widget> _comparisonCards() {
    final grouped = <String, List<Map<String, Object?>>>{};
    for (final row in _athleteRecords) {
      grouped.putIfAbsent(row['test_key'].toString(), () => []).add(row);
    }
    final cards = <Widget>[];
    for (final entry in grouped.entries) {
      final pre = entry.value.where((r) => r['measurement_stage'] == 'pre').toList();
      final post = entry.value.where((r) => r['measurement_stage'] == 'post').toList();
      if (pre.isEmpty) continue;
      final baseline = pre.first;
      final followUp = post.isEmpty ? null : post.first;
      final before = (baseline['result_value'] as num).toDouble();
      final after = followUp == null ? null : (followUp['result_value'] as num).toDouble();
      final delta = after == null ? null : after - before;
      final direction = baseline['direction']?.toString() ?? 'neutral';
      var status = 'لم يسجل القياس البعدي بعد';
      if (after != null) {
        if (direction == 'neutral') {
          status = 'تم تسجيل القياسين — الحكم يحتاج معيارًا خارجيًا';
        } else {
          final improved = direction == 'higher' ? delta! > 0 : delta! < 0;
          status = delta == 0 ? 'ثبات النتيجة' : (improved ? 'تحسن' : 'تراجع');
        }
      }
      final percent = after == null || before == 0 ? null : (delta! / before) * 100;
      final unit = baseline['unit']?.toString() ?? '';
      cards.add(Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(baseline['test_name'].toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 6),
            Text('قبلي: $before $unit'),
            Text(after == null ? 'بعدي: لم يسجل' : 'بعدي: $after $unit'),
            if (delta != null) Text('التغير: ${delta > 0 ? '+' : ''}$delta $unit'),
            if (percent != null) Text('نسبة التغير: ${percent > 0 ? '+' : ''}${percent.toStringAsFixed(1)}%'),
            const SizedBox(height: 4),
            Text(status, style: TextStyle(fontWeight: FontWeight.w600,
              color: after == null ? Colors.blueGrey : (status == 'تحسن' ? Colors.green : status == 'تراجع' ? Colors.red : null))),
            if (direction == 'neutral')
              const Text('اتجاه الاختبار محايد؛ لا يصدر التطبيق حكم تحسن أو تراجع تلقائيًا.', style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
          ]),
        ),
      ));
    }
    return cards;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('القياسات القبلية والبعدية')),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : _athletes.isEmpty
        ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('لا يوجد مصارعون مرتبطون بهذا البرنامج. اربط المصارعين بالبرنامج أولاً.')))
        : ListView(padding: const EdgeInsets.all(16), children: [
            Text(widget.programName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('تُحفظ هذه القياسات في سجل مستقل لهذا البرنامج فقط، ولا تُسحب النتائج القديمة تلقائيًا من سجل الاختبارات العام.'),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              value: _athleteId, isExpanded: true,
              decoration: const InputDecoration(labelText: 'المصارع'),
              items: _athletes.map((a) => DropdownMenuItem<int>(value: a['id'] as int, child: Text(a['name']?.toString() ?? 'مصارع'))).toList(),
              onChanged: (value) => setState(() => _athleteId = value),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'pre', label: Text('قياس قبلي')), ButtonSegment(value: 'post', label: Text('قياس بعدي'))],
              selected: {_stage}, onSelectionChanged: (value) => setState(() => _stage = value.first),
            ),
            if (_stage == 'post' && _athleteRecords.any((r) => r['measurement_stage'] == 'pre')) ...[
              const SizedBox(height: 10),
              const Text('اختر اختبارًا من القياسات القبلية المسجلة لتجنب اختلاف الاسم أو الوحدة:'),
              Wrap(spacing: 6, runSpacing: 4, children: _athleteRecords
                .where((r) => r['measurement_stage'] == 'pre')
                .map((r) => ActionChip(
                  label: Text(r['test_name'].toString()),
                  onPressed: () => setState(() {
                    _testName.text = r['test_name'].toString();
                    _unit.text = r['unit'].toString();
                    _direction = r['direction'].toString();
                  }),
                )).toList()),
            ],
            const SizedBox(height: 12),
            TextField(controller: _testName, decoration: const InputDecoration(labelText: 'اسم الاختبار', hintText: 'مثال: الوثب العريض من الثبات')),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextField(controller: _value, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'النتيجة'))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: _unit, decoration: const InputDecoration(labelText: 'وحدة القياس'))),
            ]),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _direction, decoration: const InputDecoration(labelText: 'اتجاه التحسن في هذا الاختبار'),
              items: const [
                DropdownMenuItem(value: 'higher', child: Text('القيمة الأعلى أفضل')),
                DropdownMenuItem(value: 'lower', child: Text('القيمة الأقل أفضل')),
                DropdownMenuItem(value: 'neutral', child: Text('لا حكم تلقائي')),
              ],
              onChanged: (value) => setState(() => _direction = value ?? 'higher'),
            ),
            const SizedBox(height: 10),
            TextField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات القياس (اختياري)')),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save),
              label: Text(_stage == 'pre' ? 'حفظ القياس القبلي' : 'حفظ القياس البعدي'),
            ),
            const Divider(height: 28),
            OutlinedButton.icon(
              onPressed: _saving ? null : _shareReport,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('تصدير تقرير البرنامج PDF'),
            ),
            const SizedBox(height: 12),
            const Text('مقارنة نتائج المصارع داخل هذا البرنامج', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            if (_comparisonCards().isEmpty) const Text('لم تُسجل قياسات قبلية لهذا المصارع في البرنامج بعد.') else ..._comparisonCards(),
          ]),
  );
}
