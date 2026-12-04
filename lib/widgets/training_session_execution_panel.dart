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
  late final TextEditingController _duration;
  late final TextEditingController _notes;
  late final TextEditingController _recommendation;
  bool _manualRecommendation = false;
  bool _saving = false;

  bool get _completed => (widget.session['completed'] as int? ?? 0) == 1;

  @override
  void initState() {
    super.initState();
    _intensity = widget.session['actual_intensity']?.toString() ??
        widget.session['intensity']?.toString() ?? 'متوسطة';
    _rpeRecorded = widget.session['actual_rpe'] != null;
    _rpe = (widget.session['actual_rpe'] as num?)?.toDouble() ?? 6;
    _duration = TextEditingController(
      text: widget.session['actual_duration_minutes']?.toString() ?? '',
    );
    _notes = TextEditingController(
      text: widget.session['execution_notes']?.toString() ?? '',
    );
    _recommendation = TextEditingController(
      text: widget.session['next_session_recommendation']?.toString() ?? '',
    );
  }

  @override
  void didUpdateWidget(covariant TrainingSessionExecutionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session['id'] != widget.session['id']) {
      _intensity = widget.session['actual_intensity']?.toString() ??
          widget.session['intensity']?.toString() ?? 'متوسطة';
      _rpeRecorded = widget.session['actual_rpe'] != null;
      _rpe = (widget.session['actual_rpe'] as num?)?.toDouble() ?? 6;
      _duration.text = widget.session['actual_duration_minutes']?.toString() ?? '';
      _notes.text = widget.session['execution_notes']?.toString() ?? '';
      _recommendation.text =
          widget.session['next_session_recommendation']?.toString() ?? '';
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
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ بيانات تنفيذ الوحدة والتوصية للوحدة التالية')),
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
            Text('الجهد المدرك للوحدة (RPE): ${_rpeRecorded ? _rpe.toStringAsFixed(1) : 'لم يسجل بعد'} / 10'),
            Slider(
              value: _rpe,
              min: 1,
              max: 10,
              divisions: 18,
              label: _rpe.toStringAsFixed(1),
              onChanged: (v) => setState(() {
                _rpe = v;
                _rpeRecorded = true;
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
