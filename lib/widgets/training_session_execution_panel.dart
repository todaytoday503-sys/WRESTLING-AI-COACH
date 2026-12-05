import 'package:flutter/material.dart';

import '../database/app_database.dart';

/// Per-unit execution log shown directly below each planned training unit.
/// The completion checkbox remains the source of truth for executed/not executed.
class TrainingSessionExecutionPanel extends StatefulWidget {
  final Map<String, Object?> session;
  final VoidCallback onSaved;

  const TrainingSessionExecutionPanel({
    super.key,
    required this.session,
    required this.onSaved,
  });

  @override
  State<TrainingSessionExecutionPanel> createState() =>
      _TrainingSessionExecutionPanelState();
}

class _TrainingSessionExecutionPanelState
    extends State<TrainingSessionExecutionPanel> {
  late String _intensity;
  late double _rpe;
  bool _rpeRecorded = false;
  bool _executionSaved = false;
  late final TextEditingController _duration;
  late final TextEditingController _notes;
  late final TextEditingController _recommendation;
  bool _manualRecommendation = false;
  bool _saving = false;
  bool _creatingNext = false;
  late Future<List<Map<String, Object?>>> _programSessions;

  bool get _completed => (widget.session['completed'] as int? ?? 0) == 1;

  @override
  void initState() {
    super.initState();
    _intensity = widget.session['actual_intensity']?.toString() ??
        widget.session['intensity']?.toString() ?? 'متوسطة';
    _rpeRecorded = widget.session['actual_rpe'] != null;
    _executionSaved = widget.session['execution_recorded_at'] != null;
    _rpe = (widget.session['actual_rpe'] as num?)?.toDouble() ?? 1;
    _duration = TextEditingController(
      text: widget.session['actual_duration_minutes']?.toString() ?? '',
    );
    _notes = TextEditingController(
      text: widget.session['execution_notes']?.toString() ?? '',
    );
    _recommendation = TextEditingController(
      text: widget.session['next_session_recommendation']?.toString() ?? '',
    );
    _programSessions = AppDatabase.instance.getTrainingSessions(
      widget.session['program_id'] as int,
    );
  }

  @override
  void didUpdateWidget(covariant TrainingSessionExecutionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);

    final oldSession = oldWidget.session;
    final newSession = widget.session;
    final sessionChanged = oldSession['id'] != newSession['id'];
    final programChanged = oldSession['program_id'] != newSession['program_id'];

    // Refresh the ordered program list whenever the parent supplies a fresh
    // session snapshot. This also catches edits to other units in the program.
    if (sessionChanged || programChanged || !identical(oldSession, newSession)) {
      _programSessions = AppDatabase.instance.getTrainingSessions(
        newSession['program_id'] as int,
      );
    }

    // Synchronize only fields that actually changed in the persisted snapshot.
    // Unchanged fields are left alone so in-progress, unsaved edits are retained.
    if (sessionChanged ||
        oldSession['actual_intensity'] != newSession['actual_intensity'] ||
        oldSession['intensity'] != newSession['intensity']) {
      _intensity = newSession['actual_intensity']?.toString() ??
          newSession['intensity']?.toString() ?? 'متوسطة';
    }

    if (sessionChanged || oldSession['actual_rpe'] != newSession['actual_rpe']) {
      _rpeRecorded = newSession['actual_rpe'] != null;
      _rpe = (newSession['actual_rpe'] as num?)?.toDouble() ?? 1;
    }

    if (sessionChanged ||
        oldSession['execution_recorded_at'] !=
            newSession['execution_recorded_at']) {
      _executionSaved = newSession['execution_recorded_at'] != null;
    }

    if (sessionChanged ||
        oldSession['actual_duration_minutes'] !=
            newSession['actual_duration_minutes']) {
      _duration.text =
          newSession['actual_duration_minutes']?.toString() ?? '';
    }

    if (sessionChanged ||
        oldSession['execution_notes'] != newSession['execution_notes']) {
      _notes.text = newSession['execution_notes']?.toString() ?? '';
    }

    if (sessionChanged ||
        oldSession['next_session_recommendation'] !=
            newSession['next_session_recommendation']) {
      _recommendation.text =
          newSession['next_session_recommendation']?.toString() ?? '';
      _manualRecommendation = false;
    }
  }

  @override
  void dispose() {
    _duration.dispose();
    _notes.dispose();
    _recommendation.dispose();
    super.dispose();
  }

  String _suggestion() {
    if (!_completed) {
      return 'لم تنفذ هذه الوحدة. راجع سبب عدم التنفيذ، ثم أعد تنظيم موعد الوحدة أو محتواها قبل الانتقال إلى الحمل التالي.';
    }
    if (!_rpeRecorded) {
      return 'سجّل الجهد المدرك الفعلي أولاً حتى يمكن صياغة توصية مرتبطة باستجابة الوحدة.';
    }
    if (_rpe >= 9) {
      return 'كان الجهد المدرك مرتفعًا جدًا. راجع الاستشفاء والألم وجودة الأداء قبل الوحدة التالية، وفكّر في خفض حجمها أو شدتها إذا استمرت مؤشرات الإجهاد. لا ترفع الحمل.';
    }
    if (_rpe >= 7) {
      return 'كان الجهد المدرك مرتفعًا. راجع استجابة المصارع واستشفاءه قبل الوحدة التالية، واستمر في الخطة فقط إذا كانت المؤشرات طبيعية وجودة الأداء محفوظة.';
    }
    if (_rpe >= 5) {
      return 'كان الجهد المدرك متوسطًا. راجع تحقيق هدف الوحدة واستجابة المصارع، ثم نفّذ الحمل المخطط للوحدة التالية إذا لم تظهر مؤشرات تعب أو ألم غير معتادة.';
    }
    return 'كان الجهد المدرك منخفضًا. تحقق من جودة التنفيذ وتحقيق الهدف أولًا؛ لا تزد الحمل تلقائيًا اعتمادًا على RPE وحده.';
  }

  Future<void> _save() async {
    final minutes = int.tryParse(_duration.text.trim());
    if (_completed && !_rpeRecorded) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('حدد الجهد المدرك الفعلي من 1 إلى 10')),
      );
      return;
    }
    if (_completed && (minutes == null || minutes <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل مدة التنفيذ الفعلية بالدقائق')),
      );
      return;
    }
    if (_recommendation.text.trim().isEmpty) {
      _recommendation.text = _suggestion();
    }
    setState(() => _saving = true);
    try {
      await AppDatabase.instance.saveTrainingSessionExecution(
        sessionId: widget.session['id'] as int,
        completed: _completed,
        actualIntensity: _intensity,
        actualRpe: _completed ? _rpe : null,
        actualDurationMinutes: _completed ? minutes : null,
        executionNotes: _notes.text,
        nextSessionRecommendation: _recommendation.text.trim().isEmpty
            ? _suggestion()
            : _recommendation.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _executionSaved = true;
        _programSessions = AppDatabase.instance.getTrainingSessions(
          widget.session['program_id'] as int,
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ التنفيذ والتوصية. راجع قسم الوحدة التالية أسفل هذه البطاقة.')),
      );
      widget.onSaved();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ بيانات الوحدة: $e')),
        );
      }
    }
  }


  Future<void> _createNextSession() async {
    final recommendation = _recommendation.text.trim().isNotEmpty
        ? _recommendation.text.trim()
        : (widget.session['next_session_recommendation']?.toString() ?? _suggestion());
    final objective = TextEditingController(
      text: 'الوحدة التالية بعد: ' + (widget.session['objective']?.toString() ?? ''),
    );
    final main = TextEditingController();
    final duration = TextEditingController(
      text: widget.session['duration_minutes']?.toString() ?? '60',
    );
    final notes = TextEditingController(text: 'توجيه الوحدة السابقة: ' + recommendation);
    final warmup = TextEditingController(text: 'إحماء عام وخاص مناسب لهدف الوحدة');
    final cooldown = TextEditingController(text: 'تهدئة واستشفاء');
    DateTime date = (DateTime.tryParse(
      widget.session['session_date']?.toString() ?? '',
    ) ?? DateTime.now()).add(const Duration(days: 1));

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: const Text('إنشاء الوحدة التدريبية التالية'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('التوجيه الناتج عن الوحدة السابقة:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text(recommendation),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('موعد الوحدة التالية'),
                  subtitle: Text(date.day.toString() + '/' + date.month.toString() + '/' + date.year.toString()),
                  trailing: IconButton(
                    icon: const Icon(Icons.calendar_month),
                    onPressed: () async {
                      final selected = await showDatePicker(
                        context: dialogContext,
                        initialDate: date,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (selected != null) setDialog(() => date = selected);
                    },
                  ),
                ),
                TextField(controller: objective,
                    decoration: const InputDecoration(labelText: 'هدف الوحدة التالية *')),
                TextField(controller: duration, keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'الزمن المخطط بالدقائق *')),
                TextField(controller: warmup, maxLines: 2,
                    decoration: const InputDecoration(labelText: 'الإحماء')),
                TextField(controller: main, maxLines: 4,
                    decoration: const InputDecoration(labelText: 'الجزء الرئيسي والتدريبات *')),
                TextField(controller: cooldown, maxLines: 2,
                    decoration: const InputDecoration(labelText: 'التهدئة')),
                TextField(controller: notes, maxLines: 3,
                    decoration: const InputDecoration(labelText: 'ملاحظات وتوجيهات الوحدة السابقة')),
                const Text('يحدد المدرب التدريبات والجرعات والشدة المناسبة قبل الحفظ؛ لا ينشئ التطبيق حملًا تلقائيًا.',
                    style: TextStyle(fontSize: 11, color: Colors.blueGrey)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء')),
            FilledButton(
              onPressed: objective.text.trim().isNotEmpty &&
                      main.text.trim().isNotEmpty &&
                      (int.tryParse(duration.text.trim()) ?? 0) > 0
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text('حفظ الوحدة التالية'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      setState(() => _creatingNext = true);
      try {
        await AppDatabase.instance.addTrainingSession(
          programId: widget.session['program_id'] as int,
          sessionDate: date.toIso8601String(),
          phase: widget.session['phase']?.toString() ?? 'الإعداد العام',
          objective: objective.text,
          durationMinutes: int.parse(duration.text.trim()),
          intensity: widget.session['intensity']?.toString() ?? 'متوسطة',
          warmup: warmup.text,
          mainContent: main.text,
          cooldown: cooldown.text,
          notes: notes.text,
        );
        if (!mounted) return;
        setState(() {
          _creatingNext = false;
          _programSessions = AppDatabase.instance.getTrainingSessions(
            widget.session['program_id'] as int,
          );
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إنشاء الوحدة التالية وإضافتها إلى البرنامج.')),
        );
        widget.onSaved();
      } catch (e) {
        if (mounted) {
          setState(() => _creatingNext = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('تعذر إنشاء الوحدة التالية: ' + e.toString())),
          );
        }
      }
    }
    objective.dispose();
    main.dispose();
    duration.dispose();
    notes.dispose();
    warmup.dispose();
    cooldown.dispose();
  }

  String _formatSessionDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return 'موعد غير محدد';
    return '${date.day}/${date.month}/${date.year}';
  }

  Widget _nextSessionPanel() {
    // Show guidance as soon as a completed unit has an RPE value; saving
    // persists it, but should not hide a useful live recommendation meanwhile.
    if (!_completed || !_rpeRecorded) {
      return const SizedBox.shrink();
    }
    return FutureBuilder<List<Map<String, Object?>>>(
      future: _programSessions,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(),
          );
        }
        if (snapshot.hasError) {
          return Text('تعذر تحديد الوحدة التالية: ' + snapshot.error.toString());
        }
        final sessions = snapshot.data ?? const <Map<String, Object?>>[];
        final currentIndex = sessions.indexWhere(
          (row) => row['id'] == widget.session['id'],
        );
        final next = currentIndex >= 0 && currentIndex + 1 < sessions.length
            ? sessions[currentIndex + 1]
            : null;
        final remaining = currentIndex >= 0
            ? sessions.length - currentIndex - 1
            : sessions.length;
        final suggestedIntensity = _rpe >= 9
            ? 'منخفضة إلى متوسطة — بعد مراجعة الاستشفاء'
            : _rpe >= 7
                ? 'متوسطة — دون زيادة تلقائية'
                : 'الشدة المخططة بعد مراجعة استجابة المصارع';
        final suggestedRpe = _rpe >= 9
            ? '4–6 من 10 مبدئيًا، مع خفض الحمل عند استمرار الإجهاد'
            : _rpe >= 7
                ? '5–7 من 10 مبدئيًا، مع تثبيت الحمل ومراجعة الاستشفاء'
                : '5–7 من 10 مبدئيًا، دون زيادة الحمل اعتمادًا على RPE وحده';
        return Card(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('الوحدات المتبقية في البرنامج: $remaining من ${sessions.length}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(_executionSaved
                    ? 'حالة التوصية: محفوظة'
                    : 'حالة التوصية: معاينة مباشرة — اضغط حفظ لتسجيلها',
                    style: const TextStyle(fontSize: 11, color: Colors.blueGrey)),
                if (next != null) ...[
                  const SizedBox(height: 8),
                  const Text('الوحدة التالية في البرنامج',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                    _formatSessionDate(next['session_date']?.toString() ?? '') +
                    ' — ' + (next['objective']?.toString() ?? 'دون هدف محدد') +
                    '\nالزمن: ' + (next['duration_minutes']?.toString() ?? '—') +
                    ' دقيقة • الشدة المخططة: ' + (next['intensity']?.toString() ?? 'غير محددة'),
                  ),
                  const SizedBox(height: 8),
                  const Text('جميع الوحدات المتبقية',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  ...sessions.skip(currentIndex + 1).toList().asMap().entries.map((entry) {
                    final index = entry.key;
                    final unit = entry.value;
                    final done = (unit['completed'] as int? ?? 0) == 1;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 13,
                        child: Text('${currentIndex + index + 2}'),
                      ),
                      title: Text(unit['objective']?.toString() ?? 'وحدة دون هدف'),
                      subtitle: Text(
                        '${_formatSessionDate(unit['session_date']?.toString() ?? '')} • '
                        '${unit['duration_minutes'] ?? '—'} دقيقة • '
                        '${unit['intensity'] ?? 'شدة غير محددة'}',
                      ),
                      trailing: Text(done ? 'نُفذت' : 'لم تنفذ',
                          style: TextStyle(
                            fontSize: 11,
                            color: done ? Colors.green : Colors.orange,
                          )),
                    );
                  }),
                ] else ...[
                  const SizedBox(height: 6),
                  const Text('لا توجد وحدة تالية مضافة إلى هذا البرنامج بعد.'),
                  OutlinedButton.icon(
                    onPressed: _creatingNext ? null : _createNextSession,
                    icon: const Icon(Icons.add_circle_outline),
                    label: Text(_creatingNext ? 'جارٍ إنشاء الوحدة...' : 'إنشاء الوحدة التدريبية التالية'),
                  ),
                ],
                const Divider(),
                const Text('اقتراح مبدئي للوحدة التالية — يراجعه المدرب',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text('الشدة المقترحة: $suggestedIntensity'),
                Text('الجهد المدرك المستهدف مبدئيًا: $suggestedRpe'),
                const Text(
                  'هذا اقتراح إرشادي مبني على RPE للوحدة السابقة فقط، وليس وصفة حمل آلية. راجع العمر والحالة التدريبية والهدف والمرحلة والاستشفاء والألم وجودة الأداء قبل اعتماد الشدة والجرعة.',
                  style: TextStyle(fontSize: 11, color: Colors.blueGrey),
                ),
              ],
            ),
          ),
        );

      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final plannedIntensity = widget.session['intensity']?.toString() ?? 'غير محددة';
    return Card(
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'تسجيل تنفيذ الوحدة وتحليل الحمل',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  _completed ? Icons.check_circle : Icons.pending_actions,
                  color: _completed ? Colors.green : Colors.orange,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_completed
                      ? 'حالة التنفيذ: نُفذت'
                      : 'حالة التنفيذ: لم تُسجل كوحدة منفذة'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('الشدة المخططة: $plannedIntensity'),
            DropdownButtonFormField<String>(
              value: ['منخفضة', 'متوسطة', 'مرتفعة', 'قصوى'].contains(_intensity)
                  ? _intensity
                  : 'متوسطة',
              decoration: const InputDecoration(labelText: 'الشدة الفعلية للوحدة'),
              items: const ['منخفضة', 'متوسطة', 'مرتفعة', 'قصوى']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                  .toList(),
              onChanged: (v) => setState(() => _intensity = v ?? _intensity),
            ),
            const SizedBox(height: 8),
            Text('الجهد المدرك للوحدة (RPE): ${_rpeRecorded ? _rpe.toStringAsFixed(1) : 'لم يُحدد بعد'} / 10'),
            if (!_rpeRecorded)
              const Text('حرّك المؤشر لتحديد الجهد الفعلي، ثم اضغط «حفظ بيانات الوحدة والتوصية».',
                  style: TextStyle(fontSize: 11, color: Colors.deepOrange)),
            Slider(
              value: _rpe.clamp(1.0, 10.0),
              min: 1,
              max: 10,
              divisions: 18,
              label: _rpe.toStringAsFixed(1),
              onChanged: (v) => setState(() {
                _rpe = v;
                _rpeRecorded = true;
                _executionSaved = false;
                if (!_manualRecommendation) _recommendation.text = _suggestion();
              }),
            ),
            TextField(
              controller: _duration,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'مدة التنفيذ الفعلية بالدقائق',
              ),
            ),
            Builder(builder: (context) {
              final minutes = int.tryParse(_duration.text.trim());
              final load = _completed && _rpeRecorded && minutes != null && minutes > 0
                  ? _rpe * minutes
                  : null;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(load == null
                    ? 'الحمل الداخلي sRPE: يظهر بعد تسجيل التنفيذ والمدة'
                    : 'الحمل الداخلي sRPE التقريبي: ${load.toStringAsFixed(1)} وحدة اعتباطية'),
              );
            }),
            TextField(
              controller: _notes,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'ملاحظات التنفيذ / سبب عدم التنفيذ',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'التوصية المقترحة للوحدة التالية — قابلة للتعديل من المدرب',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            TextField(
              controller: _recommendation,
              maxLines: 4,
              onChanged: (_) => _manualRecommendation = true,
              decoration: InputDecoration(
                hintText: _suggestion(),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => setState(() {
                _manualRecommendation = false;
                _recommendation.text = _suggestion();
              }),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('توليد توصية مبدئية من حالة التنفيذ وRPE'),
            ),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ بيانات الوحدة والتوصية'),
            ),
            if (_completed && _rpeRecorded && _recommendation.text.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Card(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('التوجيه المحفوظ للوحدة التالية',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      Text(_recommendation.text),
                    ],
                  ),
                ),
              ),
            ],
            _nextSessionPanel(),
            const Text(
              'التوصية مساعدة تنظيمية وليست قرارًا آليًا لتعديل الحمل. يراجع المدرب الاستشفاء والألم وجودة الأداء قبل اعتماد الوحدة التالية.',
              style: TextStyle(fontSize: 11, color: Colors.blueGrey),
            ),
          ],
        ),
      ),
    );
  }
}
