import 'package:flutter/material.dart';
import '../database/app_database.dart';

/// Creates an editable draft schedule from coach-selected constraints.
/// Only coach-approved exercises are attached; no unverified dosage is invented.
class TrainingPlanBuilderScreen extends StatefulWidget {
  const TrainingPlanBuilderScreen({super.key});

  @override
  State<TrainingPlanBuilderScreen> createState() => _TrainingPlanBuilderScreenState();
}

class _TrainingPlanBuilderScreenState extends State<TrainingPlanBuilderScreen> {
  final _name = TextEditingController(text: 'برنامج إعداد مصارعة');
  final _objective = TextEditingController(text: 'تنمية المتطلبات البدنية والمهارية والتكتيكية المرتبطة بالمصارعة');
  final _months = TextEditingController(text: '3');
  final _sessions = TextEditingController(text: '3');
  final _minutes = TextEditingController(text: '90');
  DateTime _start = DateTime.now();
  String _ageGroup = 'ناشئين';
  String _style = 'حرة';
  bool _busy = false;
  String _status = '';

  @override
  void dispose() {
    _name.dispose();
    _objective.dispose();
    _months.dispose();
    _sessions.dispose();
    _minutes.dispose();
    super.dispose();
  }

  String _date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

  Future<void> _chooseStart() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (selected != null) setState(() => _start = selected);
  }

  String _phaseFor(int week, int totalWeeks) {
    final ratio = (week + 1) / totalWeeks;
    if (ratio <= 0.34) return 'الإعداد العام';
    if (ratio <= 0.67) return 'الإعداد الخاص';
    return 'ما قبل المنافسات';
  }

  String _objectiveFor(String phase, int sessionNumber) {
    if (phase == 'الإعداد العام') {
      return sessionNumber.isEven
          ? 'تطوير المتطلبات البدنية العامة المرتبطة بأداء المصارع'
          : 'تنمية التحكم الحركي والتوافق والاتزان في مواقف المصارعة';
    }
    if (phase == 'الإعداد الخاص') {
      return sessionNumber.isEven
          ? 'تنمية القوة والقدرة والتحمل الخاص في مواقف المصارعة'
          : 'تطوير الربط بين الأداء البدني والمهارات الفنية الهجومية والدفاعية';
    }
    return sessionNumber.isEven
        ? 'تطوير كفاءة الأداء الفني والتكتيكي في مواقف قريبة من المنافسة'
        : 'تنمية الانتقال بين الهجوم والدفاع واتخاذ القرار في مواقف المصارعة';
  }

  Future<void> _generate() async {
    final months = int.tryParse(_months.text.trim()) ?? 0;
    final sessionsPerWeek = int.tryParse(_sessions.text.trim()) ?? 0;
    final minutes = int.tryParse(_minutes.text.trim()) ?? 0;
    if (_name.text.trim().isEmpty || _objective.text.trim().isEmpty ||
        months < 1 || months > 12 ||
        sessionsPerWeek < 1 || sessionsPerWeek > 7 ||
        minutes < 20 || minutes > 240) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('راجع الاسم والهدف والمدة وعدد الوحدات وزمن الوحدة. المدة 1–12 شهرًا، والوحدات 1–7 أسبوعيًا، والزمن 20–240 دقيقة.')),
      );
      return;
    }

    setState(() { _busy = true; _status = 'جارٍ فحص مكتبة التمرينات والقواعد العلمية المعتمدة...'; });
    try {
      final db = AppDatabase.instance;
      final exercises = await db.getExerciseLibrary(
        approvedOnly: true,
        wrestlingStyle: _style,
        ageGroup: _ageGroup,
      );
      final suitableExercises = exercises.where((e) =>
        (e['wrestling_situation']?.toString().trim().isNotEmpty ?? false) &&
        (e['technical_focus']?.toString().trim().isNotEmpty ?? false)
      ).toList();
      final rules = await db.getKnowledgeRules(
        reviewStatus: 'approved',
        ageGroup: _ageGroup,
        wrestlingStyle: _style,
      );

      final endDate = DateTime(_start.year, _start.month + months, _start.day);
      final totalDays = endDate.difference(_start).inDays;
      final totalWeeks = (totalDays / 7).ceil();
      final programObjective = '${_objective.text.trim()}\nالفئة: $_ageGroup • الأسلوب: $_style\nملاحظة: مسودة تخطيط أولية قابلة للتعديل، وليست وصفة تدريبية معتمدة.';
      final programId = await db.addTrainingProgram(
        name: _name.text.trim(),
        startDate: _start.toIso8601String(),
        endDate: endDate.toIso8601String(),
        season: 'خطة ${_months.text} شهر - $_ageGroup - $_style',
        objective: programObjective,
      );

      var createdUnits = 0;
      var attachedExercises = 0;
      for (var week = 0; week < totalWeeks; week++) {
        final phase = _phaseFor(week, totalWeeks);
        for (var day = 0; day < sessionsPerWeek; day++) {
          final offset = week * 7 + ((day * 7) / sessionsPerWeek).floor();
          final date = _start.add(Duration(days: offset));
          if (!date.isBefore(endDate)) continue;
          final sessionNumber = week * sessionsPerWeek + day;
          final objective = _objectiveFor(phase, sessionNumber);
          final categoryOrder = phase == 'الإعداد العام'
              ? const ['قدرات بدنية خاصة', 'تدريبات وظيفية', 'مهارات فنية']
              : phase == 'الإعداد الخاص'
                  ? const ['قدرات بدنية خاصة', 'مهارات فنية', 'تدريبات تكتيكية']
                  : const ['مهارات فنية', 'تدريبات تكتيكية', 'استشفاء ووقاية'];
          final chosen = <Map<String, Object?>>[];
          for (final category in categoryOrder) {
            final candidates = suitableExercises.where((e) => e['category'] == category).toList();
            if (candidates.isNotEmpty) {
              final index = (sessionNumber + categoryOrder.indexOf(category)) % candidates.length;
              final candidate = candidates[index];
              if (!chosen.any((x) => x['id'] == candidate['id'])) chosen.add(candidate);
            }
          }
          final content = chosen.isEmpty
              ? 'مسودة محتوى: حدد المدرب التمرينات من مكتبة المصارعة المعتمدة، ثم راجع الجرعات والتدرج قبل اعتماد الوحدة.'
              : 'تم اختيار تمرينات من المكتبة المعتمدة لهذه المسودة. راجع ترتيبها والجرعات والأحمال قبل الاعتماد.';
          final ruleNotes = rules.take(2).map((r) => '• ${r['title']}: ${r['rule_text']}').join('\n');
          final sessionId = await db.addTrainingSession(
            programId: programId,
            sessionDate: date.toIso8601String(),
            phase: phase,
            objective: objective,
            durationMinutes: minutes,
            intensity: 'متوسطة',
            warmup: 'يحدد المدرب الإحماء العام والخاص بما يتناسب مع هدف الوحدة وحالة المصارعين.',
            mainContent: content,
            cooldown: 'تهدئة واستعادة تدريجية؛ يحدد المدرب الوسائل المناسبة.',
            notes: 'مسودة مولدة تنظيميًا. الشدة المسجلة مؤقتة للعرض وليست توصية معتمدة؛ يجب ضبطها بعد مراجعة نتائج الاختبارات وحالة المصارعين.\n$ruleNotes',
          );
          createdUnits++;
          for (var i = 0; i < chosen.length; i++) {
            final exercise = chosen[i];
            await db.addExerciseToSession(
              sessionId: sessionId,
              exerciseId: exercise['id'] as int,
              orderIndex: i,
              objectiveLink: '${exercise['wrestling_situation']} • ${exercise['technical_focus']}',
              coachNotes: 'اختيار أولي من المكتبة المعتمدة؛ يحدد المدرب المجموعات والتكرارات والعمل والراحة والشدة.',
            );
            attachedExercises++;
          }
        }
      }

      if (!mounted) return;
      setState(() { _busy = false; _status = ''; });
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('تم إنشاء المسودة التدريبية'),
          content: Text(
            'تم إنشاء البرنامج «${_name.text.trim()}» مع $createdUnits وحدة تدريبية.\n'
            'التمرينات المرتبطة من المكتبة المعتمدة: $attachedExercises.\n'
            'القواعد العلمية المعتمدة المتاحة: ${rules.length}.\n\n'
            '${suitableExercises.isEmpty ? 'تنبيه: لا توجد تمرينات معتمدة مستوفية للموقف المصارعي والتركيز الفني؛ أضفها واعتمدها من مكتبة التمرينات ثم اربطها بالوحدات.' : 'راجع التمرينات والجرعات داخل كل وحدة قبل إرسالها للاعتماد.'}\n\n'
            'لم يتم اعتماد البرنامج أو الوحدات تلقائيًا. الشدة والجرعات تحتاج مراجعة المدرب وربطًا لاحقًا بنتائج كل مصارع.',
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('حسنًا'))],
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() { _busy = false; _status = ''; });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر إنشاء البرنامج: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مساعد إعداد البرنامج التدريبي')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'حدد عناصر التخطيط التي يقررها المدرب. ينشئ WAC برنامجًا ووحدات كمسودات، ويستخدم التمرينات والقواعد المعتمدة فقط. لا يحدد جرعات نهائية ولا يعتمد أي محتوى تلقائيًا.',
              ),
            ),
          ),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'اسم البرنامج')),
          const SizedBox(height: 10),
          TextField(controller: _objective, maxLines: 2, decoration: const InputDecoration(labelText: 'الهدف العام')),
          const SizedBox(height: 10),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('تاريخ بداية البرنامج'),
            subtitle: Text(_date(_start)),
            trailing: IconButton(onPressed: _chooseStart, icon: const Icon(Icons.calendar_month)),
          ),
          TextField(controller: _months, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'مدة البرنامج بالشهور (1–12)')),
          const SizedBox(height: 10),
          TextField(controller: _sessions, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'عدد الوحدات التدريبية أسبوعيًا (1–7)')),
          const SizedBox(height: 10),
          TextField(controller: _minutes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'زمن الوحدة بالدقائق (20–240)')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _ageGroup,
            decoration: const InputDecoration(labelText: 'الفئة العمرية المستهدفة'),
            items: const ['براعم', 'ناشئين', 'براعم وناشئون'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: _busy ? null : (v) => setState(() => _ageGroup = v ?? _ageGroup),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _style,
            decoration: const InputDecoration(labelText: 'أسلوب المصارعة'),
            items: const ['حرة', 'رومانية'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: _busy ? null : (v) => setState(() => _style = v ?? _style),
          ),
          const SizedBox(height: 14),
          if (_busy) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(_status),
          ],
          FilledButton.icon(
            onPressed: _busy ? null : _generate,
            icon: const Icon(Icons.auto_awesome),
            label: Text(_busy ? 'جارٍ الإنشاء...' : 'إنشاء البرنامج والوحدات كمسودة'),
          ),
          const SizedBox(height: 8),
          const Text(
            'ملاحظة تخطيطية: تقسيم المدة إلى إعداد عام ثم إعداد خاص ثم ما قبل المنافسات هو تقسيم أولي قابل للتعديل، وليس توزيعًا علميًا نهائيًا. لا تُستنتج الشدة أو الجرعة من هذا التقسيم.',
            style: TextStyle(fontSize: 12, color: Colors.blueGrey),
          ),
        ],
      ),
    );
  }
}
