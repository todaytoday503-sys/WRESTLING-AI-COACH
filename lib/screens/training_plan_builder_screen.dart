import 'dart:convert';
import '../services/exercise_population_adaptation_engine.dart';
import '../services/exercise_fallback_policy.dart';

import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../models/athlete.dart';
import '../services/development_target_evidence.dart';
import '../services/individual_exercise_assignment_planner.dart';
import '../services/wrestling_exercise_selection_engine.dart';
import '../services/wrestling_load_dosage_engine.dart';
import '../services/individual_exercise_dose_planner.dart';
import '../services/session_phase_exercise_selector.dart';
import '../services/training_section_time_allocator.dart';
import '../services/training_intensity_pattern.dart';
import '../services/training_unit_load_analyzer.dart';
import '../services/training_unit_load_compatibility.dart';
import '../services/generated_exercise_proposal_engine.dart';
import '../services/generated_exercise_draft_repository.dart';
import '../services/training_weekly_load_analyzer.dart';

/// Creates an editable draft schedule from coach-selected constraints.
/// The full age/style-matched library is searched; evidence and unknown dose fields are preserved.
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
  final _warmupMinutes = TextEditingController(text: '15');
  final _cooldownMinutes = TextEditingController();
  final _customAgeGroup = TextEditingController();
  final _customAgeMin = TextEditingController();
  final _customAgeMax = TextEditingController();
  DateTime _start = DateTime.now();
  String _ageGroup = 'ناشئين';
  String get _effectiveAgeGroup => _ageGroup == 'فئة مخصصة' ? _customAgeGroup.text.trim() : _ageGroup;
  String _style = 'حرة';
  String _higherIntensity = 'أقل من الأقصى';
  String _intensityMode = 'تلقائي ذكي';
  String _guidedPattern = 'تموج تلقائي';
  final Map<String, String> _manualIntensityOverrides = <String, String>{};
  String _lowerIntensity = 'متوسط';
  String _trainingMethod = 'فتري منخفض الشدة';
  bool _busy = false;
  bool _athletesLoading = true;
  List<Athlete> _athletes = <Athlete>[];
  final Set<int> _selectedAthleteIds = <int>{};
  String _status = '';
  static const Map<String, String> _phaseLabels = {
    'الإعداد العام': 'الإعداد العام',
    'الإعداد الخاص': 'الإعداد الخاص',
    'ما قبل المنافسات': 'ما قبل المنافسات',
    'المنافسات': 'المنافسات',
    'المرحلة الانتقالية': 'المرحلة الانتقالية',
  };

  @override
  void initState() {
    super.initState();
    _minutes.addListener(_refreshTimePreview);
    _warmupMinutes.addListener(_refreshTimePreview);
    _cooldownMinutes.addListener(_refreshTimePreview);
    _loadAthletes();
  }

  void _refreshTimePreview() {
    if (mounted) setState(() {});
  }

  Future<void> _loadAthletes() async {
    try {
      final items = await AppDatabase.instance.getAthletes();
      if (!mounted) return;
      setState(() { _athletes = items; _athletesLoading = false; });
    } catch (_) {
      if (mounted) setState(() => _athletesLoading = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _objective.dispose();
    _months.dispose();
    _sessions.dispose();
    _minutes.dispose();
    _warmupMinutes.dispose();
    _cooldownMinutes.dispose();
    _customAgeGroup.dispose();
    _customAgeMin.dispose();
    _customAgeMax.dispose();
    super.dispose();
  }

  int? _ageAtDate(String? birthDate, DateTime atDate) {
    if (birthDate == null || birthDate.trim().isEmpty) return null;
    final birth = DateTime.tryParse(birthDate.trim());
    if (birth == null || birth.isAfter(atDate)) return null;
    var age = atDate.year - birth.year;
    if (atDate.month < birth.month ||
        (atDate.month == birth.month && atDate.day < birth.day)) {
      age--;
    }
    return age;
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

  List<Map<String, dynamic>> _approvedPhaseSchedule(List<Map<String, Object?>> templates) {
    for (final template in templates.where((t) => t['status'] == 'approved')) {
      try {
        final decoded = jsonDecode(template['content_json']?.toString() ?? '');
        if (decoded is! Map || decoded['phases'] is! List) continue;
        final phases = (decoded['phases'] as List).whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
        final total = phases.fold<double>(0, (sum, phase) => sum + (double.tryParse('${phase['duration_percent']}') ?? 0));
        if (phases.isNotEmpty && phases.every((p) => (p['name']?.toString().trim().isNotEmpty ?? false) && (double.tryParse('${p['duration_percent']}') ?? 0) > 0) && (total - 100).abs() <= 0.5) return phases;
      } catch (_) {}
    }
    return <Map<String, dynamic>>[];
  }

  List<String> _approvedWeeklyFocus(List<Map<String, Object?>> templates) {
    for (final template in templates.where((t) => t['status'] == 'approved')) {
      try {
        final decoded = jsonDecode(template['content_json']?.toString() ?? '');
        if (decoded is! Map || decoded['weekly_focus'] is! List) continue;
        final focus = (decoded['weekly_focus'] as List)
            .map((item) => item.toString().trim())
            .where((item) => item.isNotEmpty).toList();
        if (focus.isNotEmpty) return focus;
      } catch (_) {}
    }
    return <String>[];
  }

  String _phaseForWeek(int week, Map<String, int> phaseWeeks) {
    var cursor = 0;
    for (final entry in phaseWeeks.entries) {
      final end = cursor + entry.value;
      if (week >= cursor && week < end) return entry.key;
      cursor = end;
    }
    throw StateError('الأسبوع ${week + 1} غير موزع على أي مرحلة تدريبية.');
  }

  Future<Map<String, int>?> _choosePhaseDistribution(int totalWeeks) async {
    final defaultPhaseCount = totalWeeks >= 3 ? 3 : totalWeeks;
    final base = totalWeeks ~/ defaultPhaseCount;
    final remainder = totalWeeks % defaultPhaseCount;
    final defaultPhases = ['الإعداد العام', 'الإعداد الخاص', 'ما قبل المنافسات'];
    final selected = <String, bool>{
      for (var i = 0; i < defaultPhases.length; i++) defaultPhases[i]: i < defaultPhaseCount,
      'المنافسات': false, 'المرحلة الانتقالية': false,
    };
    final counts = <String, int>{
      for (var i = 0; i < defaultPhases.length; i++)
        defaultPhases[i]: i < defaultPhaseCount ? base + (i < remainder ? 1 : 0) : 0,
      'المنافسات': 0, 'المرحلة الانتقالية': 0,
    };
    return showDialog<Map<String, int>>(
      context: context, barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) {
          final assigned = counts.entries.where((e) => selected[e.key] == true)
              .fold<int>(0, (sum, e) => sum + e.value);
          final remaining = totalWeeks - assigned;
          return AlertDialog(
            title: const Text('توزيع أسابيع مراحل البرنامج'),
            content: SizedBox(width: 520, child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('مدة البرنامج: $totalWeeks أسبوعًا. اختر المراحل المناسبة ووزع جميع الأسابيع عليها.'),
                const SizedBox(height: 8),
                for (final phase in _phaseLabels.keys) ...[
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero, dense: true,
                    value: selected[phase], title: Text(phase),
                    subtitle: Text(phase == 'المنافسات' || phase == 'المرحلة الانتقالية' ? 'مرحلة اختيارية' : 'مرحلة تدريبية'),
                    onChanged: (v) => refresh(() {
                      selected[phase] = v == true;
                      if (v != true) counts[phase] = 0;
                      else if (counts[phase] == 0) counts[phase] = 1;
                    }),
                  ),
                  if (selected[phase] == true)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 16, bottom: 8),
                      child: TextFormField(
                        key: ValueKey('phase-$phase'),
                        initialValue: counts[phase].toString(),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'عدد الأسابيع', isDense: true, border: OutlineInputBorder()),
                        onChanged: (v) => refresh(() { counts[phase] = int.tryParse(v) ?? 0; }),
                      ),
                    ),
                ],
                const Divider(),
                Text('الأسابيع الموزعة: $assigned من $totalWeeks'),
                Text('الأسابيع المتبقية: $remaining', style: TextStyle(color: remaining == 0 ? Colors.green : Colors.orange)),
                if (assigned > totalWeeks) const Text('تجاوزت مدة البرنامج؛ صحح التوزيع.', style: TextStyle(color: Colors.red)),
              ]),
            )),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
              FilledButton(
                onPressed: selected.values.every((v) => !v) ||
                    selected.entries.any((e) => e.value && (counts[e.key] ?? 0) < 1) ||
                    assigned != totalWeeks ? null : () => Navigator.pop(dialogContext, {
                      for (final phase in _phaseLabels.keys) if (selected[phase] == true) phase: counts[phase]!,
                    }),
                child: const Text('اعتماد توزيع المراحل'),
              ),
            ],
          );
        },
      ),
    );
  }

  // Phase-specific emphasis is a transparent generator heuristic, not a
  // research-validated percentage prescription. Actual minutes and shares
  // are calculated from the exercises and exact time allocation in each unit.
  int _phaseExerciseMultiplier(String phase, String category) {
    switch (phase) {
      case 'الإعداد العام':
        return category == 'قدرات بدنية عامة' || category == 'تدريبات وظيفية' ? 2 : 1;
      case 'الإعداد الخاص':
        return category == 'قدرات بدنية خاصة' || category == 'مهارات فنية' ? 2 : 1;
      case 'ما قبل المنافسات':
      case 'المنافسات':
        return category == 'مهارات فنية' || category == 'تدريبات تكتيكية' ? 2 : 1;
      case 'المرحلة الانتقالية':
        if (category == 'تدريبات تكتيكية') return 0;
        return category == 'استشفاء ووقاية' || category == 'قدرات بدنية عامة' ? 2 : 1;
      default:
        return 1;
    }
  }

  String _preparationTypeFor(Map<String, Object?> exercise, String phase) {
    final category = exercise['_unit_block_category']?.toString() ?? exercise['category']?.toString() ?? '';
    if (category == 'قدرات بدنية عامة') return 'الإعداد البدني العام';
    if (category == 'قدرات بدنية خاصة') return 'الإعداد البدني الخاص';
    if (category == 'مهارات فنية') return 'الإعداد المهاري';
    if (category == 'تدريبات تكتيكية') return 'الإعداد الخططي';
    if (category == 'تدريبات وظيفية') return phase == 'الإعداد العام' ? 'الإعداد البدني العام' : 'الإعداد البدني الخاص';
    if (category == 'استشفاء ووقاية') return 'الإعداد البدني العام';
    final c = category.toLowerCase();
    if (c.contains('خطط') || c.contains('تكتيك')) return 'الإعداد الخططي';
    if (c.contains('مهار') || c.contains('فني')) return 'الإعداد المهاري';
    if (c.contains('بدني') || c.contains('قوة') || c.contains('تحمل')) return phase == 'الإعداد العام' ? 'الإعداد البدني العام' : 'الإعداد البدني الخاص';
    return 'الإعداد المهاري';
  }

  String _minutesText(int seconds) {
    final value = seconds / 60;
    return value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2);
  }

  String _percentText(int seconds, int total) =>
      total <= 0 ? '0.00%' : '${(seconds * 100 / total).toStringAsFixed(2)}%';

  Map<String, int>? _approvedTimeDistribution(List<Map<String, Object?>> templates, int durationMinutes) {
    for (final template in templates.where((t) => t['status'] == 'approved')) {
      try {
        final decoded = jsonDecode(template['content_json']?.toString() ?? '');
        if (decoded is! Map) continue;
        final data = Map<String, dynamic>.from(decoded);
        final exactDuration = int.tryParse('${data['duration_minutes']}');
        final warm = int.tryParse('${data['warmup_minutes']}');
        final main = int.tryParse('${data['main_minutes']}');
        final cool = int.tryParse('${data['cooldown_minutes']}');
        if (exactDuration == durationMinutes && warm != null && main != null && cool != null && warm > 0 && main > 0 && cool > 0 && warm + main + cool == durationMinutes) return {'warmup': warm, 'main': main, 'cooldown': cool};
        final wp = double.tryParse('${data['warmup_percent']}');
        final mp = double.tryParse('${data['main_percent']}');
        final cp = double.tryParse('${data['cooldown_percent']}');
        if (wp != null && mp != null && cp != null && wp > 0 && mp > 0 && cp > 0 && (wp + mp + cp - 100).abs() <= 0.5) {
          final w = (durationMinutes * wp / 100).round();
          final c = (durationMinutes * cp / 100).round();
          final m = durationMinutes - w - c;
          if (w > 0 && m > 0 && c > 0) return {'warmup': w, 'main': m, 'cooldown': c};
        }
      } catch (_) {}
    }
    return null;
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
    if (phase == 'المنافسات') {
      return sessionNumber.isEven
          ? 'المحافظة على الجاهزية البدنية والمهارية والخططية خلال فترة المنافسات'
          : 'تدريب مواقف تنافسية محددة مع تنظيم الحمل والاستشفاء وفق جدول المنافسات';
    }
    if (phase == 'المرحلة الانتقالية') {
      return sessionNumber.isEven
          ? 'استعادة النشاط وخفض أعباء التدريب مع المحافظة على اللياقة العامة'
          : 'أنشطة بدنية ومهارية متنوعة منخفضة الحمل وفق حالة المصارع';
    }
    return sessionNumber.isEven
        ? 'تطوير الكفاءة الفنية والخططية في مواقف قريبة من المنافسة'
        : 'تنمية الانتقال بين الهجوم والدفاع واتخاذ القرار في مواقف المصارعة';
  }

  Map<String, dynamic>? _approvedUnitTemplate(List<Map<String, Object?>> templates) {
    for (final template in templates.where((t) => t['status'] == 'approved')) {
      try {
        final decoded = jsonDecode(template['content_json']?.toString() ?? '');
        if (decoded is! Map) continue;
        final data = Map<String, dynamic>.from(decoded);
        final blocks = data['main_blocks'];
        final objectives = data['objectives'] ?? data['session_objectives'];
        final hasContent = ['warmup_content', 'main_content', 'cooldown_content',
          'warmup', 'main', 'cooldown'].any((key) =>
            data[key]?.toString().trim().isNotEmpty ?? false);
        if (hasContent || blocks is List || objectives is List) return data;
      } catch (_) {}
    }
    return null;
  }

  List<Map<String, String>> _unitBlocks(Map<String, dynamic>? template, String phase) {
    const allowed = {'قدرات بدنية عامة','قدرات بدنية خاصة','تدريبات وظيفية',
      'مهارات فنية','تدريبات تكتيكية','استشفاء ووقاية'};
    const phasePriority = <String, List<String>>{
      'الإعداد العام': ['قدرات بدنية عامة','تدريبات وظيفية','مهارات فنية','قدرات بدنية خاصة','تدريبات تكتيكية','استشفاء ووقاية'],
      'الإعداد الخاص': ['قدرات بدنية خاصة','مهارات فنية','تدريبات تكتيكية','تدريبات وظيفية','قدرات بدنية عامة','استشفاء ووقاية'],
      'ما قبل المنافسات': ['مهارات فنية','تدريبات تكتيكية','قدرات بدنية خاصة','تدريبات وظيفية','قدرات بدنية عامة','استشفاء ووقاية'],
      'المنافسات': ['تدريبات تكتيكية','مهارات فنية','استشفاء ووقاية','قدرات بدنية خاصة','تدريبات وظيفية','قدرات بدنية عامة'],
      'المرحلة الانتقالية': ['استشفاء ووقاية','قدرات بدنية عامة','مهارات فنية','تدريبات وظيفية','قدرات بدنية خاصة','تدريبات تكتيكية'],
    };
    final rawBlocks = template?['main_blocks'];
    if (rawBlocks is List) {
      // Preserve order and repeated categories: two blocks may serve different purposes.
      final blocks = rawBlocks.whereType<Map>().map((item) {
        return <String, String>{
          'category': item['category']?.toString().trim() ?? '',
          'purpose': item['purpose']?.toString().trim() ?? '',
        };
      }).where((item) => allowed.contains(item['category'])).toList();
      if (blocks.isNotEmpty) {
        // Keep the coach-approved template categories, but order them by phase suitability.
        final priority = phasePriority[phase] ?? phasePriority['الإعداد الخاص']!;
        blocks.sort((a, b) => priority.indexOf(a['category']!).compareTo(priority.indexOf(b['category']!)));
        return blocks;
      }
    }
    final categories = phase == 'الإعداد العام'
        ? const ['قدرات بدنية عامة', 'قدرات بدنية خاصة', 'مهارات فنية']
        : phase == 'الإعداد الخاص'
            ? const ['قدرات بدنية خاصة', 'مهارات فنية', 'تدريبات تكتيكية']
            : phase == 'المنافسات'
                ? const ['قدرات بدنية خاصة', 'مهارات فنية', 'تدريبات تكتيكية']
                : phase == 'المرحلة الانتقالية'
                    ? const ['قدرات بدنية عامة', 'مهارات فنية', 'استشفاء ووقاية']
                    : const ['مهارات فنية', 'تدريبات تكتيكية', 'قدرات بدنية خاصة'];
    return categories.map((category) => <String, String>{
      'category': category,
      'purpose': '',
    }).toList();
  }

  String _unitObjective(Map<String, dynamic>? template, String phase, int sessionNumber) {
    final objectives = template?['objectives'] ?? template?['session_objectives'];
    if (objectives is List) {
      final values = objectives.map((v) => v.toString().trim()).where((v) => v.isNotEmpty).toList();
      if (values.isNotEmpty) return values[sessionNumber % values.length];
    }
    final phaseObjectives = template?['phase_objectives'];
    if (phaseObjectives is Map && phaseObjectives[phase] != null &&
        phaseObjectives[phase].toString().trim().isNotEmpty) {
      return phaseObjectives[phase].toString().trim();
    }
    return _objectiveFor(phase, sessionNumber);
  }

  List<Map<String, Object?>> _allocatePhaseTime(
    List<Map<String, Object?>> exercises,
    int totalSeconds,
  ) => TrainingSectionTimeAllocator.allocate(
    exercises: exercises,
    totalSeconds: totalSeconds,
  );

  bool _exerciseMatchesTargets(Map<String, Object?> exercise, Set<String> targets) {
    final raw = exercise['target_capacities']?.toString() ?? '';
    final declared = raw
        .split(RegExp(r'[,،;\n•|]'))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet();
    return targets.any(declared.contains);
  }


  Future<Map<int, List<String>>?> _chooseIndividualTargets(
    List<Athlete> athletes,
    List<Map<String, Object?>> capacities,
    Set<String> sharedTargets,
  ) async {
    if (athletes.length < 2) return <int, List<String>>{};
    final options = capacities.where((item) {
      final name = item['name']?.toString().trim() ?? '';
      return name.isNotEmpty && !sharedTargets.contains(name);
    }).toList();
    if (options.isEmpty) return <int, List<String>>{};

    final selected = <int, Set<String>>{
      for (final athlete in athletes) athlete.id!: <String>{},
    };
    return showDialog<Map<int, List<String>>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('الأهداف الفردية للمصارعين'),
          content: SizedBox(
            width: 540,
            height: 440,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'بعد تحديد الأهداف المشتركة، يمكنك إضافة أهداف مختلفة لكل مصارع وفق نتائجه واحتياجاته. الاختيار هنا قرار للمدرب، ولا يعني أن النظام أثبت وجود ضعف أو أصدر توصية آلية.',
                    style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                  ),
                  const SizedBox(height: 10),
                  for (final athlete in athletes)
                    ExpansionTile(
                      title: Text(athlete.name),
                      subtitle: Text(
                        '${selected[athlete.id]!.length} هدف فردي محدد',
                      ),
                      children: [
                        for (final item in options)
                          CheckboxListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                            value: selected[athlete.id]!.contains(item['name'].toString()),
                            title: Text(item['name'].toString()),
                            subtitle: Text(item['domain']?.toString() ?? 'غير مصنف'),
                            onChanged: (checked) => refresh(() {
                              final name = item['name'].toString();
                              if (checked == true) {
                                selected[athlete.id]!.add(name);
                              } else {
                                selected[athlete.id]!.remove(name);
                              }
                            }),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, <int, List<String>>{}),
              child: const Text('تخطي الأهداف الفردية'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                <int, List<String>>{
                  for (final entry in selected.entries)
                    if (entry.value.isNotEmpty) entry.key: entry.value.toList(),
                },
              ),
              child: const Text('حفظ الاختيارات الفردية'),
            ),
          ],
        ),
      ),
    );
  }

  Future<Set<String>?> _chooseDevelopmentTargets(
    List<Map<String, Object?>> capacities,
    Set<String> suggestedSkills,
    String assessmentSummary,
    List<Map<String, Object?>> approvedMappings,
  ) async {
    final candidates = capacities.where((item) =>
      item['name']?.toString().trim().isNotEmpty == true).toList();
    if (candidates.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لا توجد عناصر تطوير نشطة. أضف عناصر من شاشة إدارة عناصر التطوير أولاً.')),
        );
      }
      return null;
    }
    // Recommendations are deliberately not preselected. A candidate becomes
    // an AI recommendation only after an applicable validated norm/rubric exists.
    final selected = <String>{};
    final recommendations = candidates.where((item) =>
      suggestedSkills.contains(item['name']?.toString().trim())).toList();
    return showDialog<Set<String>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('مراجعة أهداف التطوير'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('أولاً: ترشيحات الذكاء الاصطناعي',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 5),
                  if (recommendations.isEmpty)
                    const Text(
                      'لا توجد حاليًا ترشيحات آلية مستوفية لشروط التفسير العلمي. لا تتوافر بعد جداول معيارية معتمدة مناسبة للاختبارات البدنية أو سلالم تقييم مهاري موثقة تسمح بتحديد ضعف أو أولوية تلقائيًا.',
                      style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                    )
                  else
                    for (final item in recommendations)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(item['name'].toString()),
                        subtitle: const Text('ترشيح يحتاج مراجعة المدرب'),
                      ),
                  const Divider(height: 22),
                  const Text('ثانيًا: مؤشرات القياس للمراجعة',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 5),
                  Text(assessmentSummary,
                    style: const TextStyle(fontSize: 11, color: Colors.blueGrey)),
                  const Divider(height: 22),
                  const Text('ثالثًا: اختيار المدرب',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 5),
                  const Text(
                    'يمكنك اختيار أي عنصر تطوير تراه مناسبًا. اختيار العنصر هنا قرار للمدرب، وليس حكمًا آليًا بأن المصارع ضعيف فيه.',
                    style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                  ),
                  const SizedBox(height: 8),
                  for (final item in candidates) ...[
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: selected.contains(item['name'].toString()),
                      onChanged: (value) => refresh(() {
                        final name = item['name'].toString();
                        if (value == true) {
                          selected.add(name);
                        } else {
                          selected.remove(name);
                        }
                      }),
                      title: Text(item['name'].toString()),
                      subtitle: Text(
                        '${item['domain'] ?? 'غير مصنف'} • اختيار المدرب'
                        '${(item['description']?.toString().trim().isNotEmpty ?? false) ? '\n${item['description']}' : ''}',
                      ),
                    ),
                    Builder(builder: (context) {
                      final evidence = DevelopmentTargetEvidence.forCapacity(
                        item['id'], approvedMappings);
                      if (evidence.isEmpty) {
                        return const Padding(
                          padding: EdgeInsetsDirectional.only(start: 16, bottom: 8),
                          child: Text(
                            'لا يوجد حاليًا اختبار مرتبط بهذا العنصر بربط علمي معتمد؛ الاختيار متاح للمدرب فقط.',
                            style: TextStyle(fontSize: 11, color: Colors.blueGrey),
                          ),
                        );
                      }
                      return ExpansionTile(
                        tilePadding: const EdgeInsetsDirectional.only(start: 12, end: 8),
                        dense: true,
                        title: Text('الأدلة المرتبطة المعتمدة (${evidence.length})',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        subtitle: const Text('عرض الاختبارات والمراجع ونطاق التطبيق'),
                        children: evidence.map((mapping) => Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 10),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${mapping['test_name']} — ${mapping['measurement_unit']}',
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                                Text('الفئة: ${mapping['age_group']} • الأسلوب: ${mapping['wrestling_style']}',
                                  style: const TextStyle(fontSize: 11)),
                                Text('طريقة التفسير: ${mapping['interpretation_method'] == 'normative' ? 'معياري (لا يصنف دون معيار مناسب)' : mapping['interpretation_method'] == 'within_athlete' ? 'مقارنة داخل المصارع بشروط متطابقة' : 'وصفي فقط'}',
                                  style: const TextStyle(fontSize: 11)),
                                if ((mapping['mapping_rationale']?.toString().trim().isNotEmpty ?? false))
                                  Text('مبرر الربط: ${mapping['mapping_rationale']}',
                                    style: const TextStyle(fontSize: 11)),
                                Text('المرجع: ${mapping['source_title'] ?? 'غير محدد'}'
                                  '${(mapping['source_authors']?.toString().isNotEmpty ?? false) ? ' — ${mapping['source_authors']}' : ''}'
                                  '${mapping['source_year'] != null ? ' (${mapping['source_year']})' : ''}',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                Text('الصفحة/القسم: ${mapping['source_page'] ?? 'غير محدد'}',
                                  style: const TextStyle(fontSize: 11)),
                                if ((mapping['source_doi']?.toString().isNotEmpty ?? false))
                                  Text('DOI: ${mapping['source_doi']}',
                                    style: const TextStyle(fontSize: 10, color: Colors.blueGrey)),
                                if ((mapping['evidence_note']?.toString().trim().isNotEmpty ?? false))
                                  Text('ملاحظة الدليل: ${mapping['evidence_note']}',
                                    style: const TextStyle(fontSize: 11)),
                              ],
                            ),
                          ),
                        )).toList(),
                      );
                    }),
                  ],
                  const Divider(height: 22),
                  const Text('الأهداف المشتركة للبرنامج',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                    selected.isEmpty
                      ? 'لم تختر أهدافًا بعد. العناصر التي تختارها ستصبح أهداف البرنامج المشترك للمصارعين المحددين.'
                      : selected.join(' • '),
                    style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, null),
              child: const Text('إلغاء التوليد'),
            ),
            FilledButton(
              onPressed: selected.isEmpty ? null : () => Navigator.pop(dialogContext, Set<String>.from(selected)),
              child: Text('اعتماد الاختيارات (${selected.length})'),
            ),
          ],
        ),
      ),
    );
  }


  String _plannedIntensityFor({
    required int week,
    required int day,
    required int sessionsPerWeek,
    required int totalWeeks,
    required String phase,
  }) {
    final higherBandForWeek = _higherIntensity == 'أقصى' &&
            week >= (totalWeeks * 2 / 3).ceil()
        ? 'أقصى'
        : _higherIntensity == 'أقصى'
            ? 'أقل من الأقصى'
            : _higherIntensity;
    final pattern = TrainingIntensityPattern.weekPattern(
      mode: _intensityMode,
      higherIntensity: higherBandForWeek,
      lowerIntensity: _lowerIntensity,
      sessionsPerWeek: sessionsPerWeek,
      phase: phase,
      guidedPattern: _guidedPattern,
      weekNumber: week,
      manualIntensities: _manualIntensityOverrides,
    );
    return pattern[day];
  }

  Future<bool> _reviewIntensityPlan({
    required int totalWeeks,
    required Map<String, int> phaseWeeks,
    required int sessionsPerWeek,
  }) async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) {
          final weeks = List<Widget>.generate(totalWeeks, (week) {
            final phase = _phaseForWeek(week, phaseWeeks);
            final pattern = TrainingIntensityPattern.weekPattern(
              mode: _intensityMode,
              higherIntensity: (_higherIntensity == 'أقصى' && week >= (totalWeeks * 2 / 3).ceil())
                  ? 'أقصى'
                  : _higherIntensity == 'أقصى' ? 'أقل من الأقصى' : _higherIntensity,
              lowerIntensity: _lowerIntensity,
              sessionsPerWeek: sessionsPerWeek,
              phase: phase,
              guidedPattern: _guidedPattern,
              weekNumber: week,
              manualIntensities: _manualIntensityOverrides,
            );
            final warnings = TrainingIntensityPattern.validateWeek(pattern);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الأسبوع ${week + 1} — $phase',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List<Widget>.generate(sessionsPerWeek, (day) {
                        final key = '$week-$day';
                        return SizedBox(
                          width: 145,
                          child: DropdownButtonFormField<String>(
                            key: ValueKey('intensity-$key-${_manualIntensityOverrides[key] ?? pattern[day]}'),
                            value: pattern[day],
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'الوحدة ${day + 1}',
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                            items: const [
                              'أقصى', 'أقل من الأقصى', 'متوسط', 'خفيف', 'راحة إيجابية',
                            ].where((value) => value != 'أقصى' ||
                                ((_effectiveAgeGroup == 'ناشئين') &&
                                 _athletes.where((a) => a.id != null && _selectedAthleteIds.contains(a.id)).isNotEmpty &&
                                 _athletes.where((a) => a.id != null && _selectedAthleteIds.contains(a.id)).every((a) => a.trainingLevel == 'متقدم') &&
                                 week >= (totalWeeks * 2 / 3).ceil()) || pattern[day] == 'أقصى').map((value) => DropdownMenuItem(
                              value: value,
                              child: Text(value, overflow: TextOverflow.ellipsis),
                            )).toList(),
                            onChanged: _intensityMode != 'يدوي' || _busy ? null : (value) {
                              if (value == null) return;
                              _manualIntensityOverrides[key] = value;
                              refresh(() {});
                            },
                          ),
                        );
                      }),
                    ),
                    if (warnings.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      ...warnings.map((warning) => Text(
                        warning,
                        style: const TextStyle(color: Colors.deepOrange, fontSize: 12),
                      )),
                    ],
                  ],
                ),
              ),
            );
          });
          return AlertDialog(
            title: const Text('معاينة تموج الأحمال قبل التوليد'),
            content: SizedBox(
              width: double.maxFinite,
              height: 520,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _intensityMode == 'تلقائي ذكي'
                      ? 'النظام يقترح التوزيع تلقائيًا وفق عدد الوحدات والفترة.'
                      : _intensityMode == 'موجّه'
                        ? 'نمط إرشادي جاهز؛ راجع ملاءمته للفئة والجاهزية.'
                        : 'يمكنك تعديل شدة كل وحدة على حدة. التحذيرات لا تمنع التعديل لكنها تستلزم المراجعة.',
                    style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
                  ),
                  const SizedBox(height: 8),
                  Expanded(child: ListView(children: weeks)),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('العودة للتعديل'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('اعتماد المعاينة ومتابعة التوليد'),
              ),
            ],
          );
        },
      ),
    ) ?? false;
  }


  Future<void> _createGeneratedExerciseDraft() async {
    final name = TextEditingController();
    final objective = TextEditingController();
    final target = TextEditingController();
    final task = TextEditingController();
    final equipment = TextEditingController(text: 'بدون أدوات');
    final duration = TextEditingController(text: '60');
    String category = 'مهارات فنية';
    String level = 'متوسط';
    bool partnerAvailable = true;
    bool painReported = false;
    GeneratedExerciseProposal? proposal;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('إنشاء تدريب غير موجود بالمكتبة'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'يبحث التطبيق في المكتبة أولًا. هذه الشاشة تنشئ مسودة مستقلة عند عدم وجود تدريب مناسب؛ ولا تضيفها إلى المكتبة المعتمدة.',
                    style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم التدريب (اختياري)')),
                  TextField(controller: objective, decoration: const InputDecoration(labelText: 'الهدف التدريبي *')),
                  DropdownButtonFormField<String>(
                    value: category,
                    decoration: const InputDecoration(labelText: 'تصنيف التدريب *'),
                    items: const ['مهارات فنية','تدريبات تكتيكية','تدريبات وظيفية','قدرات بدنية عامة','قدرات بدنية خاصة','استشفاء ووقاية']
                      .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) => refresh(() { category = v ?? category; proposal = null; }),
                  ),
                  TextField(controller: target, decoration: const InputDecoration(labelText: 'القدرة أو المهارة المستهدفة *')),
                  TextField(controller: task, maxLines: 3, decoration: const InputDecoration(labelText: 'وصف المهمة الحركية بالتفصيل *')),
                  DropdownButtonFormField<String>(
                    value: level,
                    decoration: const InputDecoration(labelText: 'مستوى الخبرة'),
                    items: const ['مبتدئ','متوسط','متقدم'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) => refresh(() { level = v ?? level; proposal = null; }),
                  ),
                  TextField(controller: equipment, decoration: const InputDecoration(labelText: 'الأدوات المتاحة')),
                  TextField(controller: duration, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الزمن المخصص للمهمة بالثواني *')),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('يتطلب توفر شريك'),
                    value: partnerAvailable,
                    onChanged: (v) => refresh(() { partnerAvailable = v; proposal = null; }),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('يوجد ألم أو إصابة مُبلغ عنها'),
                    value: painReported,
                    onChanged: (v) => refresh(() { painReported = v == true; proposal = null; }),
                  ),
                  const SizedBox(height: 8),
                  if (proposal != null) ...[
                    const Divider(),
                    Text(
                      proposal!.status == 'generated_draft'
                        ? 'تدريب مولّد بالذكاء الاصطناعي — مسودة تحتاج مراجعة'
                        : proposal!.status == 'safety_review_required'
                          ? 'يلزم تقييم السلامة قبل إنشاء التدريب'
                          : proposal!.status == 'library_match_found'
                            ? 'عُثر على تدريب قريب في المكتبة؛ لا تنشئ نسخة مكررة'
                            : 'استكمل البيانات التالية',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    if (proposal!.missingInformation.isNotEmpty)
                      ...proposal!.missingInformation.map((v) => Text('• $v', style: const TextStyle(color: Colors.deepOrange))),
                    if (proposal!.warnings.isNotEmpty)
                      ...proposal!.warnings.map((v) => Text('• $v', style: const TextStyle(fontSize: 12))),
                    if (proposal!.isReadyForCoachReview) ...[
                      const SizedBox(height: 6),
                      Text('الاسم: ${proposal!.exercise!['name']}'),
                      Text('الدليل: مقترح تجريبي غير مثبت — الجرعة غير محددة علميًا.'),
                      const Text('المراجعة العلمية: معلقة • اعتماد المدرب: معلق • غير مضافة للمكتبة.',
                        style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
                    ],
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('إغلاق')),
            OutlinedButton(
              onPressed: saving ? null : () async {
                final targetText = target.text.trim().toLowerCase();
                if (targetText.isNotEmpty) {
                  final library = await AppDatabase.instance.getExerciseLibrary(approvedOnly: false);
                  final matches = library.where((exercise) {
                    final categoryMatches = exercise['category']?.toString() == category;
                    final style = exercise['wrestling_style']?.toString() ?? 'كلاهما';
                    final styleMatches = style == 'كلاهما' || style == 'حرة ورومانية' || style == _style;
                    final age = exercise['age_group']?.toString() ?? 'براعم وناشئون';
                    final ageMatches = age == 'براعم وناشئون' || age == _effectiveAgeGroup;
                    final searchable = [
                      exercise['exercise_name'], exercise['target_capacities'],
                      exercise['description'], exercise['technical_focus'],
                      exercise['wrestling_situation'],
                    ].whereType<Object>().join(' ').toLowerCase();
                    return categoryMatches && styleMatches && ageMatches &&
                        searchable.contains(targetText);
                  }).toList();
                  if (matches.isNotEmpty) {
                    refresh(() => proposal = GeneratedExerciseProposal(
                      status: 'library_match_found',
                      exercise: null,
                      missingInformation: const [],
                      warnings: matches.take(5).map((item) =>
                        'تدريب موجود بالمكتبة: ${item['exercise_name']} — حالة المراجعة: ${item['review_status'] ?? 'غير محددة'}. راجع السجل الموجود بدل إنشاء نسخة مكررة.'
                      ).toList(),
                    ));
                    return;
                  }
                }
                final result = GeneratedExerciseProposalEngine.generate(
                  GeneratedExerciseRequest(
                    name: name.text,
                    objective: objective.text,
                    category: category,
                    targetCapacity: target.text,
                    ageGroup: _effectiveAgeGroup,
                    experienceLevel: level,
                    wrestlingStyle: _style,
                    taskDescription: task.text,
                    availableEquipment: equipment.text,
                    partnerAvailable: partnerAvailable,
                    painOrInjuryReported: painReported,
                    allocatedSeconds: int.tryParse(duration.text.trim()) ?? 0,
                  ),
                );
                refresh(() => proposal = result);
              },
              child: const Text('ابحث في المكتبة ثم أنشئ المسودة عند عدم وجود تطابق'),
            ),
            if (proposal?.isReadyForCoachReview == true)
              FilledButton(
                onPressed: saving ? null : () async {
                  refresh(() => saving = true);
                  try {
                    await GeneratedExerciseDraftRepository.instance.saveDraft(proposal!.exercise!);
                    if (!mounted) return;
                    Navigator.pop(dialogContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('حُفظت المسودة منفصلة عن مكتبة التدريبات، وبقيت المراجعتان معلقتين.')),
                    );
                    await _showGeneratedExerciseDrafts();
                  } catch (error) {
                    refresh(() => saving = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('تعذر حفظ المسودة: $error')),
                    );
                  }
                },
                child: Text(saving ? 'جارٍ الحفظ...' : 'حفظ المسودة'),
              ),
          ],
        ),
      ),
    );
    name.dispose();
    objective.dispose();
    target.dispose();
    task.dispose();
    equipment.dispose();
    duration.dispose();
  }

  Future<void> _showGeneratedExerciseDrafts() async {
    List<Map<String, Object?>> drafts = await GeneratedExerciseDraftRepository.instance.getDrafts(
      ageGroup: _effectiveAgeGroup,
      wrestlingStyle: _style,
    );
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('مسودات التدريبات المولّدة'),
          content: SizedBox(
            width: 560,
            height: 460,
            child: drafts.isEmpty
              ? const Center(child: Text('لا توجد مسودات مولّدة لهذه الفئة وهذا الأسلوب.'))
              : ListView.separated(
                  itemCount: drafts.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (context, index) {
                    final row = drafts[index];
                    final exercise = row['exercise'] as Map<String, Object?>? ?? {};
                    final id = row['id'] as int;
                    final scientific = row['scientific_review_status']?.toString() ?? 'pending';
                    final coach = row['coach_approval_status']?.toString() ?? 'pending';
                    String statusText(String value) => value == 'approved' ? 'معتمد' : value == 'rejected' ? 'مرفوض' : 'معلق';
                    Future<void> collectReview(String reviewType, String decision) async {
                      final reviewer = TextEditingController();
                      final rationale = TextEditingController();
                      final sourceTitle = TextEditingController();
                      final sourceAuthor = TextEditingController();
                      final sourceYear = TextEditingController();
                      final sourcePage = TextEditingController();
                      final sourceUrl = TextEditingController();
                      final scientific = reviewType == 'scientific';
                      final accepted = await showDialog<bool>(
                        context: context,
                        builder: (reviewContext) => AlertDialog(
                          title: Text(scientific
                            ? 'مراجعة ملاءمة المهمة والسلامة'
                            : 'اعتماد المدرب'),
                          content: SizedBox(
                            width: 520,
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextField(
                                    controller: reviewer,
                                    decoration: const InputDecoration(labelText: 'اسم المراجع/المدرب *'),
                                  ),
                                  TextField(
                                    controller: rationale,
                                    minLines: 2,
                                    maxLines: 4,
                                    decoration: InputDecoration(
                                      labelText: decision == 'approved' ? 'مبرر الاعتماد *' : 'سبب الرفض *',
                                    ),
                                  ),
                                  if (scientific) ...[
                                    const SizedBox(height: 8),
                                    const Align(
                                      alignment: Alignment.centerRight,
                                      child: Text('هذه المراجعة تخص ملاءمة المهمة والسلامة فقط، ولا تعتمد جرعة التدريب.',
                                        style: TextStyle(fontSize: 12, color: Colors.deepOrange)),
                                    ),
                                    TextField(controller: sourceTitle, decoration: const InputDecoration(labelText: 'عنوان المرجع * عند الاعتماد')),
                                    TextField(controller: sourceAuthor, decoration: const InputDecoration(labelText: 'المؤلف')),
                                    TextField(
                                      controller: sourceYear,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(labelText: 'السنة'),
                                    ),
                                    TextField(controller: sourcePage, decoration: const InputDecoration(labelText: 'الصفحة/القسم * عند الاعتماد')),
                                    TextField(controller: sourceUrl, decoration: const InputDecoration(labelText: 'الرابط/DOI')),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(reviewContext, false), child: const Text('إلغاء')),
                            FilledButton(onPressed: () => Navigator.pop(reviewContext, true), child: const Text('حفظ المراجعة')),
                          ],
                        ),
                      );
                      if (accepted == true) {
                        final year = int.tryParse(sourceYear.text.trim());
                        try {
                          await GeneratedExerciseDraftRepository.instance.updateReview(
                            id: id,
                            reviewType: reviewType,
                            status: decision,
                            reviewerName: reviewer.text,
                            rationale: rationale.text,
                            sourceTitle: sourceTitle.text,
                            sourceAuthor: sourceAuthor.text,
                            sourceYear: year,
                            sourcePage: sourcePage.text,
                            sourceUrl: sourceUrl.text,
                          );
                          drafts = await GeneratedExerciseDraftRepository.instance.getDrafts(
                            ageGroup: _effectiveAgeGroup, wrestlingStyle: _style);
                          refresh(() {});
                          if (context.mounted && drafts.any((item) => item['id'] == id && item['catalog_exercise_id'] is int)) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('اجتاز التدريب المراجعتين وأُضيف إلى مكتبة التدريبات بمعرّف جديد. الجرعة ما زالت غير مثبتة ما لم يُربط بروتوكول جرعة مستقل.')),
                            );
                          }
                        } catch (error) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(error.toString())),
                            );
                          }
                        }
                      }
                      reviewer.dispose();
                      rationale.dispose();
                      sourceTitle.dispose();
                      sourceAuthor.dispose();
                      sourceYear.dispose();
                      sourcePage.dispose();
                      sourceUrl.dispose();
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(row['name']?.toString() ?? 'تدريب مولّد', style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text('${row['age_group']} • ${row['wrestling_style']} • مستوى ${row['experience_level']}'),
                        Text('مراجعة ملاءمة المهمة والسلامة: ${statusText(scientific)} | اعتماد المدرب: ${statusText(coach)}',
                          style: const TextStyle(fontSize: 12, color: Colors.blueGrey)),
                        if (row['catalog_exercise_id'] is int)
                          Text('أُضيف إلى المكتبة — معرّف التدريب: ${row['catalog_exercise_id']}',
                            style: const TextStyle(fontSize: 12, color: Colors.green)),
                        if ((row['scientific_reviewer_name']?.toString().isNotEmpty ?? false))
                          Text('المراجع العلمي: ${row['scientific_reviewer_name']} • ${row['scientific_reviewed_at'] ?? ''}',
                            style: const TextStyle(fontSize: 11)),
                        if ((row['scientific_source_title']?.toString().isNotEmpty ?? false))
                          Text('المرجع: ${row['scientific_source_title']} • ${row['scientific_source_page'] ?? 'موضع غير محدد'}',
                            style: const TextStyle(fontSize: 11)),
                        Text(exercise['task_description']?.toString() ?? '', style: const TextStyle(fontSize: 12)),
                        Wrap(
                          spacing: 6,
                          children: [
                            TextButton(
                              onPressed: row['catalog_exercise_id'] is int ? null : () => collectReview('scientific', 'approved'),
                              child: const Text('مراجعة ملاءمة وسلامة'),
                            ),
                            TextButton(
                              onPressed: row['catalog_exercise_id'] is int ? null : () => collectReview('scientific', 'rejected'),
                              child: const Text('رفض المراجعة العلمية'),
                            ),
                            TextButton(
                              onPressed: row['catalog_exercise_id'] is int ? null : () => collectReview('coach', 'approved'),
                              child: const Text('اعتماد المدرب'),
                            ),
                            TextButton(
                              onPressed: row['catalog_exercise_id'] is int ? null : () => collectReview('coach', 'rejected'),
                              child: const Text('رفض المدرب'),
                            ),
                          ],
                        ),
                        if (scientific == 'approved' && coach == 'approved' && row['catalog_exercise_id'] is int)
                          const Text('أُضيف التدريب إلى المكتبة بعد المراجعتين؛ الجرعة لا تزال غير مثبتة وتحتاج تقنينًا مستقلًا.',
                            style: TextStyle(fontSize: 11, color: Colors.green)),
                      ],
                    );
                  },
                ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق'))],
        ),
      ),
    );
  }

  Future<void> _generate() async {
    final selectedForLoad = _athletes
        .where((a) => a.id != null && _selectedAthleteIds.contains(a.id))
        .toList();
    if (_ageGroup == 'فئة مخصصة') {
      final minAge = double.tryParse(_customAgeMin.text.trim());
      final maxAge = double.tryParse(_customAgeMax.text.trim());
      final ages = selectedForLoad
          .map((athlete) => _ageAtDate(athlete.birthDate, _start))
          .toList();
      if (minAge == null || maxAge == null || minAge < 0 ||
          maxAge < minAge || ages.any((age) => age == null) ||
          ages.any((age) => age! < minAge || age > maxAge)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('للفئة المخصصة أدخل الحد الأدنى والأقصى للعمر، وتأكد من تسجيل تاريخ ميلاد كل لاعب وأن عمره عند بداية البرنامج يقع داخل النطاق.'),
        ));
        return;
      }
    }
    final allSelectedAreAdvanced = selectedForLoad.isNotEmpty &&
        selectedForLoad.every((athlete) => athlete.trainingLevel == 'متقدم');
    if (_higherIntensity == 'أقصى' &&
        (_effectiveAgeGroup != 'ناشئين' || !allSelectedAreAdvanced)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('لإدراج الحمل الأقصى اختر فئة الناشئين، وحدد جميع المصارعين المختارين بمستوى «متقدم» في ملفاتهم، ثم راجع جاهزيتهم قبل الاعتماد.'),
      ));
      return;
    }
    final months = int.tryParse(_months.text.trim()) ?? 0;
    final sessionsPerWeek = int.tryParse(_sessions.text.trim()) ?? 0;
    final minutes = int.tryParse(_minutes.text.trim()) ?? 0;
    final warmupMinutes = int.tryParse(_warmupMinutes.text.trim()) ?? 0;
    final cooldownMinutes = int.tryParse(_cooldownMinutes.text.trim()) ?? 0;
    final mainMinutes = minutes - warmupMinutes - cooldownMinutes;
    if (_name.text.trim().isEmpty || _objective.text.trim().isEmpty ||
        _effectiveAgeGroup.trim().isEmpty || _selectedAthleteIds.isEmpty ||
        months < 1 || months > 12 ||
        sessionsPerWeek < 1 || sessionsPerWeek > 7 ||
        minutes < 20 || minutes > 240 || warmupMinutes < 12 ||
        warmupMinutes > 20 || cooldownMinutes < 1 || mainMinutes < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('راجع الاسم والهدف والمصارعين، وتأكد أن زمن الإحماء والجزء الرئيسي والتهدئة أكبر من صفر ومجموعها يساوي زمن الوحدة.')),
      );
      return;
    }

    final phaseEndDate = DateTime(_start.year, _start.month + months, _start.day);
    final phaseTotalWeeks = (phaseEndDate.difference(_start).inDays / 7).ceil();
    if (phaseTotalWeeks < 1) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('مدة البرنامج لا تكفي لتكوين أسبوع تدريبي كامل.')));
      return;
    }
    final phaseWeeks = await _choosePhaseDistribution(phaseTotalWeeks);
    if (phaseWeeks == null) return;
    if (phaseWeeks.values.fold<int>(0, (sum, value) => sum + value) != phaseTotalWeeks) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('يجب توزيع جميع أسابيع البرنامج دون ترك أي أسبوع.')));
      return;
    }
    final intensityApproved = await _reviewIntensityPlan(
      totalWeeks: phaseTotalWeeks,
      phaseWeeks: phaseWeeks,
      sessionsPerWeek: sessionsPerWeek,
    );
    if (!intensityApproved) return;
    final manualMaximumRequested = _manualIntensityOverrides.entries.any((entry) {
      if (entry.value != 'أقصى') return false;
      final week = int.tryParse(entry.key.split('-').first);
      return week == null || week < (phaseTotalWeeks * 2 / 3).ceil();
    });
    if ((_intensityMode == 'يدوي' && manualMaximumRequested) ||
        (_intensityMode == 'يدوي' && _manualIntensityOverrides.values.contains('أقصى') &&
         (_effectiveAgeGroup != 'ناشئين' || !allSelectedAreAdvanced))) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('الحمل الأقصى في النمط اليدوي لا يُتاح إلا في الثلث الأخير، لفئة الناشئين، وعندما يكون جميع المصارعين المختارين بمستوى متقدم.'),
      ));
      return;
    }
    setState(() { _busy = true; _status = 'جارٍ فحص بيانات المصارعين والعناصر النشطة والتدريبات والقواعد العلمية المعتمدة...'; });
    try {
      final db = AppDatabase.instance;
      final exercises = await db.getExerciseLibrary(
        approvedOnly: false,
        wrestlingStyle: _style,
        ageGroup: _effectiveAgeGroup,
      );
      // Load age-specific suitability separately from exercise/source approval.
      // A not-recommended entry cannot enter the automatic candidate pool,
      // even if its sets, repetitions or intensity could be reduced.
      final populationRows = await db.getExercisePopulationSuitability(
        ageGroup: _effectiveAgeGroup,
      );
      if (_ageGroup == 'فئة مخصصة') {
        final selectedAges = selectedForLoad
            .map((athlete) => _ageAtDate(athlete.birthDate, _start))
            .whereType<int>()
            .toList();
        populationRows.removeWhere((row) {
          final minAge = (row['age_min'] as num?)?.toDouble();
          final maxAge = (row['age_max'] as num?)?.toDouble();
          return minAge == null || maxAge == null ||
              selectedAges.any((age) => age < minAge || age > maxAge);
        });
      }
      final suitabilityByExerciseId = <int, Map<String, Object?>>{
        for (final row in populationRows)
          if (row['exercise_id'] is int) (row['exercise_id'] as int): row,
      };
      final suitableExercises = <Map<String, Object?>>[];
      // Unknown or awaiting-review records remain visible as coach-controlled
      // fallbacks when no automatically eligible alternative matches a block.
      // Explicit not-recommended records are never placed in this pool.
      final coachDoseFallbackExercises = <Map<String, Object?>>[];
      const fallbackPolicy = ExerciseFallbackPolicy();
      var missingPopulationSuitabilityCount = 0;
      var notRecommendedPopulationCount = 0;
      var awaitingPopulationReviewCount = 0;
      for (final exercise in exercises) {
        final exerciseId = exercise['id'];
        Map<String, Object?>? suitability = exerciseId is int
            ? suitabilityByExerciseId[exerciseId]
            : null;
        var suitabilityWasInferred = false;
        if (suitability == null) {
          // Do not discard an existing, explicitly age-scoped youth exercise
          // solely because its separate suitability row has not been entered.
          // Keep the inference visible and provisional; custom age bands never
          // use this shortcut and still require exact reviewed records.
          suitability = ExercisePopulationAdaptationEngine.inferCatalogSuitability(
            exercise: exercise,
            ageGroup: _effectiveAgeGroup,
          );
          suitabilityWasInferred = suitability != null;
          if (suitability == null) {
            missingPopulationSuitabilityCount++;
            coachDoseFallbackExercises.add({
              ...exercise,
              '_population_suitability_status': 'غير محددة — مراجعة المدرب مطلوبة',
              '_population_review_status': 'missing',
              '_population_coach_approval_status': 'pending',
              '_population_suitability_inferred': false,
              '_population_review_reasons': 'لا يوجد سجل ملاءمة مطابق؛ لا يُفترض أن التدريب آمن تلقائيًا.',
              '_requires_manual_coach_dose': true,
              '_manual_dose_reason': 'بيانات الملاءمة أو الجرعة غير مكتملة؛ يلزم فحص المدرب واعتماده.',
            });
            continue;
          }
        }
        final populationDecision = ExercisePopulationAdaptationEngine.assess(
          exercise: exercise,
          ageGroup: _effectiveAgeGroup,
          wrestlingStyle: _style,
          suitability: suitability,
        );
        if (!populationDecision.mayAutoGenerate) {
          if (populationDecision.status == 'not_recommended') {
            notRecommendedPopulationCount++;
          } else {
            awaitingPopulationReviewCount++;
            coachDoseFallbackExercises.add({
              ...exercise,
              '_population_suitability_status': suitability['suitability_status'],
              '_population_review_status': suitability['review_status'],
              '_population_coach_approval_status': suitability['coach_approval_status'],
              '_population_suitability_inferred': suitabilityWasInferred,
              '_population_suitability_basis': suitability['evidence_basis'],
              '_population_prerequisites': suitability['prerequisites'],
              '_population_regression': suitability['regression_guidance'],
              '_population_progression': suitability['progression_guidance'],
              '_population_review_reasons': populationDecision.reasons.join('؛ '),
              '_requires_manual_coach_dose': true,
              '_manual_dose_reason': 'سجل الملاءمة يحتاج مراجعة أو اعتمادًا؛ لا تُولد جرعة آلية قبل مراجعة المدرب.',
            });
          }
          continue;
        }
        suitableExercises.add({
          ...exercise,
          '_population_suitability_status': suitability['suitability_status'],
          '_population_review_status': suitability['review_status'],
          '_population_coach_approval_status': suitability['coach_approval_status'],
          '_population_suitability_inferred': suitabilityWasInferred,
          '_population_suitability_basis': suitability['evidence_basis'],
          '_population_prerequisites': suitability['prerequisites'],
          '_population_regression': suitability['regression_guidance'],
          '_population_progression': suitability['progression_guidance'],
          '_population_review_reasons': populationDecision.reasons.join('؛ '),
        });
      }
      // Routine generation uses the age/style/safety eligibility decision.
      // When an explicit youth age scope exists but its separate suitability
      // row is absent, a provisional catalogue-scope inference keeps the
      // exercise available while preserving a visible non-scientific status.
      // Custom age bands still require their own exact approved records.
      // This does not promote the dose evidence class or claim validation.
      final eligibleExercises = suitableExercises;
      if (eligibleExercises.isEmpty && coachDoseFallbackExercises.isEmpty) {
        throw StateError('لم توجد تدريبات يمكن عرضها تلقائيًا أو للمراجعة لهذه الفئة والأسلوب. المستبعدة لعدم التوصية: $notRecommendedPopulationCount؛ سجلات الملاءمة المفقودة: $missingPopulationSuitabilityCount؛ سجلات الملاءمة غير المكتملة: $awaitingPopulationReviewCount. لا يجوز تجاوز موانع السلامة.');
      }
      final rules = await db.getKnowledgeRules(
        reviewStatus: 'approved',
        ageGroup: _effectiveAgeGroup,
        wrestlingStyle: _style,
      );
      // Read the live, coach-editable target catalogue on every generation.
      final allCapacityDefinitions = await db.getTrainingCapacities();
      final applicableCapacities = allCapacityDefinitions.where((item) {
        final age = item['age_group']?.toString() ?? 'براعم وناشئون';
        final style = item['wrestling_style']?.toString() ?? 'كلاهما';
        return (age == 'براعم وناشئون' || age == _effectiveAgeGroup) &&
            (style == 'كلاهما' || style == _style);
      }).toList();
      final programTemplates = await db.getMethodologyTemplates(templateType: 'program');
      final weeklyTemplate = programTemplates.firstWhere(
        (t) => t['status'] == 'approved' && _approvedWeeklyFocus([t]).isNotEmpty,
        orElse: () => <String, Object?>{},
      );
      final weeklyFocus = weeklyTemplate.isEmpty ? <String>[] : _approvedWeeklyFocus([weeklyTemplate]);
      final timeTemplates = await db.getMethodologyTemplates(templateType: 'time_distribution');
      final unitTemplates = await db.getMethodologyTemplates(templateType: 'unit');
      final unitTemplateRecord = unitTemplates.firstWhere(
        (t) => t['status'] == 'approved' && _approvedUnitTemplate([t]) != null,
        orElse: () => <String, Object?>{},
      );
      final unitTemplate = unitTemplateRecord.isEmpty ? null : _approvedUnitTemplate([unitTemplateRecord]);
      // Keep the displayed source title tied to the exact valid template used.
      // توزيع الأسابيع الذي حدده المدرب هو المرجع الحاكم لمراحل هذا البرنامج.
      final timeTemplate = timeTemplates.firstWhere(
        (t) => t['status'] == 'approved' && _approvedTimeDistribution([t], minutes) != null,
        orElse: () => <String, Object?>{},
      );
      // Coach-entered time split is authoritative and shared by every unit.
      // The main block is the exact remainder; legacy time templates are not used.
      final timeDistribution = <String, int>{
        'warmup': warmupMinutes,
        'main': mainMinutes,
        'cooldown': cooldownMinutes,
      };
      final selectedAthletes = _athletes
          .where((a) => a.id != null && _selectedAthleteIds.contains(a.id))
          .toList();
      final incompatibleAthletes = selectedAthletes
          .where((a) => a.wrestlingStyle != _style)
          .toList();
      if (incompatibleAthletes.isNotEmpty) {
        final names = incompatibleAthletes.map((a) => a.name).join('، ');
        throw StateError('يوجد مصارعون لا يتوافق أسلوبهم مع أسلوب البرنامج المحدد ($_style): $names. اختر مصارعين من الأسلوب نفسه أو غيّر أسلوب البرنامج.');
      }
      final assessmentLines = <String>[];
      final athletePrioritySkills = <Set<String>>[];
      // Only reviewer-approved mappings backed by an approved source and page
      // may be shown as evidence links. They do not by themselves establish weakness.
      final approvedTestMappings = await db.getTestCapacityMappings(approvedOnly: true);
      for (final athlete in selectedAthletes) {
        final records = await db.getTests(athlete.id!);
        final latestSkillByName = <String, Map<String, dynamic>>{};
        var skillAssessments = 0;
        var physicalTests = 0;
        for (final record in records) {
          Map<String, dynamic> metadata = <String, dynamic>{};
          try {
            final decoded = jsonDecode(record['values_json']?.toString() ?? '');
            if (decoded is Map) metadata = Map<String, dynamic>.from(decoded);
          } catch (_) {}
          if (metadata['record_type'] == 'skill_assessment') {
            skillAssessments++;
            final skillName = (metadata['skill_element'] ?? metadata['skill'])?.toString().trim().isNotEmpty == true
                ? (metadata['skill_element'] ?? metadata['skill']).toString().trim()
                : (record['test_name']?.toString() ?? 'مهارة غير مسماة');
            latestSkillByName.putIfAbsent(skillName, () => metadata);
          } else {
            physicalTests++;
          }
        }

        final physicalEvidence = <String>[];
        final seenTests = <String>{};
        for (var index = 0; index < records.length; index++) {
          final record = records[index];
          Map<String, dynamic> metadata = <String, dynamic>{};
          try {
            final decoded = jsonDecode(record['values_json']?.toString() ?? '');
            if (decoded is Map) metadata = Map<String, dynamic>.from(decoded);
          } catch (_) {}
          if (metadata['record_type'] == 'skill_assessment') continue;
          final testName = record['test_name']?.toString() ?? 'اختبار غير مسمى';
          final unit = record['unit']?.toString() ?? '';
          final key = '$testName|$unit';
          if (!seenTests.add(key)) continue;
          final age = (metadata['stage'] ?? metadata['test_age_group'] ?? metadata['age_group'])?.toString() ?? '';
          final style = (metadata['wrestling_style'] ??
              metadata['test_wrestling_style'] ?? athlete.wrestlingStyle).toString();
          final matchingMappings = approvedTestMappings.where((item) =>
            item['test_name'] == testName &&
            item['measurement_unit'] == unit &&
            (item['age_group'] == 'براعم وناشئون' || item['age_group'] == age) &&
            (item['wrestling_style'] == 'كلاهما' || item['wrestling_style'] == style)
          ).toList();
          if (matchingMappings.isEmpty) {
            physicalEvidence.add(
              'الاختبار: $testName = ${record['result_value'] ?? 'غير مسجل'} $unit. لا يوجد ربط علمي معتمد مطابق للوحدة والفئة والأسلوب؛ لا يُستخدم لترشيح هدف تطوير.'
            );
            if (physicalEvidence.length >= 8) break;
            continue;
          }
          // Multiple approved mappings for the same test/scope are ambiguous;
          // surface the ambiguity instead of selecting one arbitrarily.
          if (matchingMappings.length != 1) {
            physicalEvidence.add(
              'الاختبار: $testName. يوجد أكثر من ربط علمي معتمد محتمل؛ يلزم حسمه ومراجعته قبل ربطه بعنصر تطوير.'
            );
            if (physicalEvidence.length >= 8) break;
            continue;
          }
          final mapping = matchingMappings.single;

          final current = record['result_value'];
          final currentProtocol = (metadata['protocol'] ??
              metadata['assessment_context'])?.toString().trim() ?? '';
          Map<String, Object?>? previous;
          Map<String, dynamic> previousMetadata = <String, dynamic>{};
          for (final candidate in records.skip(index + 1)) {
            if (candidate['test_name'] == testName &&
                candidate['unit']?.toString() == unit &&
                candidate['result_value'] is num) {
              Map<String, dynamic> candidateMetadata = <String, dynamic>{};
              try {
                final decoded = jsonDecode(candidate['values_json']?.toString() ?? '');
                if (decoded is Map) candidateMetadata = Map<String, dynamic>.from(decoded);
              } catch (_) {}
              if (candidateMetadata['record_type'] != 'skill_assessment') {
                previous = candidate;
                previousMetadata = candidateMetadata;
                break;
              }
            }
          }
          final previousProtocol = (previousMetadata['protocol'] ??
              previousMetadata['assessment_context'])?.toString().trim() ?? '';
          final method = mapping['interpretation_method']?.toString() ?? 'descriptive';
          final currentConditions = metadata['measurement_conditions']?.toString().trim() ?? '';
          final previousConditions = previousMetadata['measurement_conditions']?.toString().trim() ?? '';
          final currentAge = (metadata['stage'] ?? metadata['test_age_group'] ?? metadata['age_group'])?.toString() ?? '';
          final previousAge = (previousMetadata['stage'] ?? previousMetadata['test_age_group'] ?? previousMetadata['age_group'])?.toString() ?? '';
          final currentStyle = (metadata['wrestling_style'] ?? metadata['test_wrestling_style'])?.toString() ?? '';
          final previousStyle = (previousMetadata['wrestling_style'] ?? previousMetadata['test_wrestling_style'])?.toString() ?? '';
          var changeNote = 'لا توجد مقارنة تطورية؛ يلزم تطابق البروتوكول وظروف القياس والفئة والأسلوب.';
          if (method == 'within_athlete' &&
              current is num && previous?['result_value'] is num &&
              currentProtocol.isNotEmpty && previousProtocol.isNotEmpty &&
              currentProtocol == previousProtocol &&
              currentConditions.isNotEmpty && previousConditions.isNotEmpty &&
              currentConditions == previousConditions &&
              currentAge.isNotEmpty && currentAge == previousAge &&
              currentStyle.isNotEmpty && currentStyle == previousStyle) {
            final delta = current.toDouble() -
                (previous!['result_value'] as num).toDouble();
            final sign = delta > 0 ? '+' : '';
            changeNote = 'التغير الحسابي داخل المصارع: $sign${delta.toStringAsFixed(2)} $unit؛ ليس حكمًا على التحسن.';
          }
          final interpretation = method == 'normative'
              ? 'ربط معياري؛ لا يصدر تصنيف دون جدول معياري مناسب ومراجعته.'
              : method == 'within_athlete'
                  ? 'متابعة داخل المصارع؛ تعرض القيم للمراجعة ولا تثبت وحدها تحسنًا حقيقيًا.'
                  : 'ربط وصفي فقط؛ لا ينتج توصية آلية.';
          physicalEvidence.add(
            '${mapping['capacity_name'] ?? 'عنصر تطوير غير مسمى'} — الاختبار: $testName = ${current ?? 'غير مسجل'} $unit. $changeNote $interpretation المرجع: ${mapping['source_title'] ?? 'غير محدد'}، الصفحة/القسم: ${mapping['source_page'] ?? 'غير محدد'}.'
          );
          if (physicalEvidence.length >= 8) break;
        }

        final skillEvidence = latestSkillByName.entries.map((entry) {
          final ratings = entry.value['ratings'];
          final scoreText = ratings is Map
              ? ratings.entries.map((e) => '${e.key}: ${e.value}').join('، ')
              : 'لا توجد درجات تفصيلية';
          return '${entry.key}: $scoreText (تقييم وصفي يحتاج مراجعة المدرب؛ لا يوجد سلم/حد فاصل معتمد في النظام حاليًا).';
        }).take(8).toList();

        final coverage = 'سجلات القياس: ${records.length} • اختبارات بدنية: $physicalTests • تقييمات مهارية: $skillAssessments';
        final physicalSummary = physicalEvidence.isEmpty
            ? 'لا توجد روابط اختبار-عنصر تطوير معتمدة ومطابقة لهذه القياسات والفئة والأسلوب.'
            : physicalEvidence.join('\n');
        final skillSummary = skillEvidence.isEmpty
            ? 'لا توجد تقييمات مهارية مسجلة.'
            : skillEvidence.join('\n');
        assessmentLines.add(
          '${athlete.name} (${athlete.wrestlingStyle}) — $coverage.\n'
          'مؤشرات الاختبارات البدنية المرتبطة علميًا:\n$physicalSummary\n'
          'التقييمات المهارية الوصفية:\n$skillSummary'
        );
        // No score cut-off or unvalidated rubric is used to infer an AI target.
        athletePrioritySkills.add(<String>{});
      }

      // Until validated age/style-specific norms or a reviewed skill rubric are
      // available, the AI recommendation list remains empty by design.
      final commonPrioritySkills = <String>{};
      final assessmentContext = assessmentLines.isEmpty
          ? 'لا توجد ملخصات اختبارات متاحة.'
          : assessmentLines.join('\n');
      final selectedDevelopmentTargets = await _chooseDevelopmentTargets(
        applicableCapacities,
        commonPrioritySkills,
        assessmentContext,
        approvedTestMappings,
      );
      if (selectedDevelopmentTargets == null || selectedDevelopmentTargets.isEmpty) {
        if (mounted) setState(() { _busy = false; _status = ''; });
        return;
      }
      final individualDevelopmentTargets = await _chooseIndividualTargets(
        selectedAthletes,
        applicableCapacities,
        selectedDevelopmentTargets,
      );
      if (individualDevelopmentTargets == null) {
        if (mounted) setState(() { _busy = false; _status = ''; });
        return;
      }

      final endDate = DateTime(_start.year, _start.month + months, _start.day);
      final totalDays = endDate.difference(_start).inDays;
      final totalWeeks = (totalDays / 7).ceil();
      final methodologyNote = 'توزيع المراحل وفق اختيار المدرب: ${phaseWeeks.entries.map((e) => '${e.key} (${e.value} أسبوع)').join('، ')}. لا توجد نسب مراحل ثابتة مفروضة.';
      final weeklyMethodologyNote = weeklyFocus.isEmpty
          ? 'لا يوجد نموذج معتمد لتركيز الأسابيع؛ يراجع المدرب تسلسل أهداف الوحدات أسبوعيًا.'
          : 'تم استخدام تركيزات الأسابيع من النموذج المعتمد: ${weeklyTemplate['title']}؛ تُكرر قائمة التركيزات بالتتابع إذا زاد عدد أسابيع البرنامج عليها.';
      final timingNote = 'توزيع زمني حدده المدرب ويطبق على جميع الوحدات: إحماء $warmupMinutes دقيقة + رئيسي $mainMinutes دقيقة + تهدئة وختام $cooldownMinutes دقيقة = $minutes دقيقة. يجب أن يكون الفرق صفرًا.';
      final unitMethodologyNote = unitTemplateRecord.isEmpty
          ? 'لا يوجد نموذج وحدة معتمد صالح؛ تُستخدم بنية مسودة تحتاج مراجعة المدرب.'
          : 'تم استخدام نموذج الوحدة المعتمد: ${unitTemplateRecord['title']}.';
      final intensityModeNote = _intensityMode == 'تلقائي ذكي'
          ? 'نمط تشكيل الحمل: تلقائي ذكي.'
          : _intensityMode == 'موجّه'
              ? 'نمط تشكيل الحمل: موجّه — $_guidedPattern.'
              : 'نمط تشكيل الحمل: يدوي؛ اعتمد المدرب شدة كل وحدة من المعاينة الأسبوعية.';
      final individualObjectiveSummary = individualDevelopmentTargets.entries.map((entry) {
        final athlete = selectedAthletes.firstWhere((item) => item.id == entry.key);
        return '${athlete.name}: ${entry.value.join('، ')}';
      }).join('\n');
      final programObjective = '${_objective.text.trim()}\nزمن الوحدة الموحد لكل الوحدات: $minutes دقيقة (إحماء $warmupMinutes، رئيسي $mainMinutes، تهدئة وختام $cooldownMinutes).\nالفئة: $_effectiveAgeGroup • الأسلوب: $_style\n$methodologyNote\n$timingNote\n$unitMethodologyNote\n$intensityModeNote\n\nعناصر التطوير التي اختارها المدرب للبرنامج المشترك:\n${selectedDevelopmentTargets.join('، ')}\n\nالأهداف الفردية التي اختارها المدرب:\n${individualObjectiveSummary.isEmpty ? 'لم تُحدد أهداف فردية إضافية.' : individualObjectiveSummary}\n\nتحليل بيانات المصارعين المختارين (عدد السجلات وأحدث نتائج الاختبارات والتقييمات المهارية؛ للاطلاع والمراجعة دون تصنيف معياري):\n$assessmentContext\n\nملاحظة تحليلية: هذه البيانات تصف القياسات المسجلة فقط؛ لا تستنتج مستوى معياريًا أو نضجًا بيولوجيًا، ولا تُستخدم وحدها لتحديد الشدة أو الجرعات. يُستخدم ربط الاختبار بعنصر التطوير فقط عند وجود ربط علمي معتمد واحد متوافق مع الوحدة والفئة والأسلوب؛ ولا ينتج ذلك ترشيحًا آليًا للضعف أو جرعات تدريبية. مسودة تخطيط أولية قابلة للتعديل وليست وصفة تدريبية معتمدة.';
      final programId = await db.addTrainingProgram(
        name: _name.text.trim(),
        startDate: _start.toIso8601String(),
        endDate: endDate.toIso8601String(),
        season: 'خطة ${_months.text} شهر - $_effectiveAgeGroup - $_style',
        objective: programObjective,
      );
      await db.setTrainingProgramAthletes(programId, selectedAthletes.map((a) => a.id!).toList());
      await db.setProgramAthleteObjectives(programId, individualDevelopmentTargets);

      var createdUnits = 0;
      var attachedExercises = 0;
      final sectionSeconds = <String, int>{'الإحماء': 0, 'الجزء الرئيسي': 0, 'التهدئة': 0};
      final preparationSeconds = <String, int>{
        'الإعداد البدني العام': 0, 'الإعداد البدني الخاص': 0,
        'الإعداد المهاري': 0, 'الإعداد الخططي': 0,
      };
      final phaseSeconds = <String, int>{for (final phase in phaseWeeks.keys) phase: 0};
      final phasePreparationSeconds = <String, Map<String, int>>{
        for (final phase in phaseWeeks.keys) phase: <String, int>{
          'الإعداد البدني العام': 0, 'الإعداد البدني الخاص': 0,
          'الإعداد المهاري': 0, 'الإعداد الخططي': 0,
        },
      };
      final weeklyUnitCounts = <int, int>{};
      final weeklyEmptyUnitCounts = <int, int>{};
      final weeklyMissingBlocks = <int, int>{};
      final weeklyLoadRecords = <int, List<Map<String, Object?>>>{};
      for (var week = 0; week < totalWeeks; week++) {
        final phase = _phaseForWeek(week, phaseWeeks);
        final weekFocus = weeklyFocus.isEmpty ? '' : weeklyFocus[week % weeklyFocus.length];
        for (var day = 0; day < sessionsPerWeek; day++) {
          final offset = week * 7 + ((day * 7) / sessionsPerWeek).floor();
          final date = _start.add(Duration(days: offset));
          if (!date.isBefore(endDate)) continue;
          phaseSeconds[phase] = (phaseSeconds[phase] ?? 0) + minutes * 60;
          final sessionNumber = week * sessionsPerWeek + day;
          final unitIntensity = _plannedIntensityFor(
            week: week,
            day: day,
            sessionsPerWeek: sessionsPerWeek,
            totalWeeks: totalWeeks,
            phase: phase,
          );
          final baseObjective = _unitObjective(unitTemplate, phase, sessionNumber);
          final objective = weekFocus.isEmpty
              ? baseObjective
              : '$baseObjective — تركيز الأسبوع ${week + 1}: $weekFocus';
          final unitBlocks = _unitBlocks(unitTemplate, phase);
          // Select phase drills by stable catalog keys and their reviewed age/style
          // eligibility, not by display names that may be edited or translated.
          // Warm-up is progressive: dynamic mobility, then wrestling stance movement.
          final warmupPreparationPool = SessionPhaseExerciseSelector.selectWarmupPreparation(
            eligibleExercises, sessionNumber: sessionNumber);
          final warmupWrestlingPool = SessionPhaseExerciseSelector.selectWarmupWrestlingMovement(
            eligibleExercises, sessionNumber: sessionNumber);
          final cooldownPool = SessionPhaseExerciseSelector.selectCooldown(
            eligibleExercises, cooldownSeconds: cooldownMinutes * 60,
            sessionNumber: sessionNumber);
          // If a phase has no auto-eligible library entry, expose a matching
          // existing entry for coach review/manual dosing rather than silently
          // omitting the requested phase. Hard-stop records are excluded above.
          final fallbackWarmupPreparationPool =
              SessionPhaseExerciseSelector.selectWarmupPreparation(
                coachDoseFallbackExercises, sessionNumber: sessionNumber);
          final fallbackWarmupWrestlingPool =
              SessionPhaseExerciseSelector.selectWarmupWrestlingMovement(
                coachDoseFallbackExercises, sessionNumber: sessionNumber);
          final fallbackWarmupPool = <Map<String, Object?>>[
            ...fallbackWarmupPreparationPool,
            ...fallbackWarmupWrestlingPool,
          ];
          final fallbackCooldownPool = SessionPhaseExerciseSelector.selectCooldown(
            coachDoseFallbackExercises, cooldownSeconds: cooldownMinutes * 60,
            sessionNumber: sessionNumber);
          final phaseDrafts = <String>[];
          final athleteLevelsForPhase = selectedAthletes.map((athlete) => athlete.trainingLevel).toSet();
          final phaseLevel = athleteLevelsForPhase.contains('مبتدئ') ? 'مبتدئ'
              : (athleteLevelsForPhase.contains('متوسط') || athleteLevelsForPhase.length > 1 || athleteLevelsForPhase.isEmpty)
                  ? 'متوسط' : athleteLevelsForPhase.first;
          final missingPhases = <String>[
            if (warmupPreparationPool.isEmpty && fallbackWarmupPreparationPool.isEmpty) 'إحماء — رفع الحرارة والتحريك والتنشيط',
            if (warmupWrestlingPool.isEmpty && fallbackWarmupWrestlingPool.isEmpty) 'إحماء — حركة مصارعية تدريجية',
            if (cooldownPool.isEmpty && fallbackCooldownPool.isEmpty) 'تهدئة واستعادة',
          ];
          for (final missingPhase in missingPhases) {
            final proposal = GeneratedExerciseProposalEngine.generateForMissingPhase(
              phase: missingPhase,
              targetCapacity: missingPhase.contains('تهدئة') ? 'خفض تدريجي للجهد والاستعادة'
                  : missingPhase.contains('تحريك') ? 'التهيئة الحركية للمفاصل'
                  : 'التهيئة التدريجية لحركة المصارعة',
              ageGroup: _effectiveAgeGroup, experienceLevel: phaseLevel, wrestlingStyle: _style,
              allocatedSeconds: (missingPhase.contains('تهدئة') ? cooldownMinutes
                  : warmupMinutes) * 60,
            );
            if (proposal.isReadyForCoachReview) {
              final phaseDraftId = await GeneratedExerciseDraftRepository.instance.saveDraft(proposal.exercise!);
              phaseDrafts.add(missingPhase + ': مسودة رقم ' + phaseDraftId.toString());
            } else {
              phaseDrafts.add(missingPhase + ': تعذر التوليد — ' +
                  [...proposal.missingInformation, ...proposal.warnings].join('؛ '));
            }
          }
          if (missingPhases.isNotEmpty) {
            throw StateError('لا تتوفر تدريبات معتمدة كافية للإحماء/التهدئة لهذه الفئة والأسلوب. '
              'أنشأ النظام مسودات مطابقة للمراحل الناقصة: ' + phaseDrafts.join('؛ ') +
              '. راجعها علميًا واعتمدها كمدرب قبل إعادة إنشاء البرنامج. لم تُدرج المسودات في وحدة تنفيذية.');
          }
          final warmupPool = <Map<String, Object?>>[
            ...warmupPreparationPool,
            if (warmupPreparationPool.isEmpty) ...fallbackWarmupPreparationPool,
            ...warmupWrestlingPool,
            if (warmupWrestlingPool.isEmpty) ...fallbackWarmupWrestlingPool,
          ];
          final cooldownSelectionPool = cooldownPool.isNotEmpty ? cooldownPool : fallbackCooldownPool;
          final warmupChosen = _allocatePhaseTime(
            warmupPool, warmupMinutes * 60);
          final cooldownChosen = _allocatePhaseTime(
            cooldownSelectionPool, cooldownMinutes * 60);
          for (final exercise in [...warmupChosen, ...cooldownChosen]) {
            if (exercise['_requires_manual_coach_dose'] == true) {
              exercise['_manual_dose_reason'] = 'لا يوجد تدريب مطابق اجتاز الفحص الآلي لهذه المرحلة؛ يتطلب هذا الاختيار مراجعة المدرب وتحديد الجرعة يدويًا.';
            }
          }
          final reservedPhaseIds = <int>{
            ...warmupChosen.map((item) => item['id'] as int),
            ...cooldownChosen.map((item) => item['id'] as int),
          };
          final chosen = <Map<String, Object?>>[];
          for (var blockIndex = 0; blockIndex < unitBlocks.length; blockIndex++) {
            final block = unitBlocks[blockIndex];
            final category = block['category']!;
            final purpose = block['purpose'] ?? '';
            final categoryCandidates = eligibleExercises.where((e) =>
              e['category'] == category && !reservedPhaseIds.contains(e['id'])).toList();
            // Never substitute a different category for a coach-selected block.
            // Missing categories are handled as review-only generated proposals below.
            final candidates = categoryCandidates;
            final priorityCandidates = candidates.where((exercise) =>
              _exerciseMatchesTargets(exercise, selectedDevelopmentTargets)).toList();
            // If the coach selected explicit targets, do not silently use a
            // same-category exercise that does not address any selected target.
            final rawPool = selectedDevelopmentTargets.isNotEmpty
                ? priorityCandidates : candidates;
            final fallbackCandidates = coachDoseFallbackExercises.where((exercise) =>
              exercise['category'] == category &&
              !reservedPhaseIds.contains(exercise['id']) &&
              (selectedDevelopmentTargets.isEmpty ||
                _exerciseMatchesTargets(exercise, selectedDevelopmentTargets))).toList();
            final useCoachFallback = rawPool.isEmpty && fallbackCandidates.isNotEmpty;
            final candidateSource = useCoachFallback ? fallbackCandidates : rawPool;
            final candidatePool = WrestlingExerciseSelectionEngine.rankCandidates(
              candidateSource,
              intensity: unitIntensity,
              trainingMethod: _trainingMethod,
              phase: phase,
            );
            final basePerBlock = minutes >= 75 ? 3 : minutes >= 45 ? 2 : 1;
            final phaseMultiplier = _phaseExerciseMultiplier(phase, category);
            final desiredPerBlock = basePerBlock * phaseMultiplier;
            for (var offset = 0; offset < desiredPerBlock && candidatePool.isNotEmpty; offset++) {
              final index = (sessionNumber * desiredPerBlock + blockIndex + offset) % candidatePool.length;
              final candidate = Map<String, Object?>.from(candidatePool[index])
                ..['_unit_block_category'] = category
                ..['_unit_block_purpose'] = purpose;
              if (candidate['_requires_manual_coach_dose'] == true) {
                final decision = fallbackPolicy.decide(
                  safeAlternativeFound: false,
                  safety: ExerciseFallbackSafety.unknown,
                  doseIsCompleteAndContextMatched: false,
                );
                candidate['_manual_dose_reason'] = decision.message;
                candidate['_manual_dose_fields'] = 'الشدة؛ الحجم؛ الكثافة';
                candidate['_coach_approval_required'] = decision.requiresCoachApproval;
              }
              candidate['_preparation_type'] = _preparationTypeFor(candidate, phase);
              if (!chosen.any((x) => x['id'] == candidate['id'])) chosen.add(candidate);
            }
          }
          final individualPlans = IndividualExerciseAssignmentPlanner.plan(
            targetsByAthlete: individualDevelopmentTargets,
            approvedExercises: eligibleExercises,
            allowedCategories: unitBlocks.map((block) => block['category']!).toList(),
            excludedExerciseIds: chosen.map((exercise) => exercise['id'] as int).toSet(),
            rotationOffset: sessionNumber,
          );
          for (final plan in individualPlans.entries) {
            final matches = eligibleExercises.where((exercise) => exercise['id'] == plan.key);
            if (matches.isEmpty) continue;
            final exercise = matches.first;
            final matchingBlocks = unitBlocks.where((block) => block['category'] == exercise['category']);
            final block = matchingBlocks.isEmpty
                ? <String, String>{'category': exercise['category']?.toString() ?? 'غير محدد', 'purpose': 'تدريب فردي'}
                : matchingBlocks.first;
            final individualExercise = Map<String, Object?>.from(exercise)
              ..['_unit_block_category'] = block['category']
              ..['_unit_block_purpose'] = block['purpose'] ?? ''
              ..['_individual_objectives_by_athlete'] = plan.value
              ..['_is_individual_only'] = true;
            individualExercise['_preparation_type'] = _preparationTypeFor(individualExercise, phase);
            chosen.add(individualExercise);
          }

          final sharedChosen = chosen.where((exercise) =>
            exercise['_individual_objectives_by_athlete'] == null).toList();
          final chosenPrioritySkills = selectedDevelopmentTargets.where((target) => sharedChosen.any((exercise) =>
            _exerciseMatchesTargets(exercise, {target}))).toList();
          final missingBlocks = unitBlocks.where((block) => !sharedChosen.any((exercise) =>
            exercise['_unit_block_category'] == block['category'] &&
            (exercise['_unit_block_purpose']?.toString() ?? '') == (block['purpose'] ?? ''))).toList();
          final generatedMissingDrafts = <String>[];
          if (missingBlocks.isNotEmpty) {
            final levels = selectedAthletes.map((athlete) => athlete.trainingLevel).toSet();
            // Mixed groups use the least experienced level, never the most advanced one.
            final conservativeLevel = levels.contains('مبتدئ') ? 'مبتدئ'
                : (levels.contains('متوسط') || levels.length > 1 || levels.isEmpty)
                    ? 'متوسط' : levels.first;
            for (final block in missingBlocks) {
              final proposal = GeneratedExerciseProposalEngine.generateForMissingSelection(
                category: block['category'] ?? '',
                purpose: block['purpose'] ?? '',
                targetCapacity: selectedDevelopmentTargets.isEmpty
                    ? (block['purpose'] ?? objective)
                    : selectedDevelopmentTargets.join('، '),
                objective: objective, ageGroup: _effectiveAgeGroup,
                experienceLevel: conservativeLevel, wrestlingStyle: _style, allocatedSeconds: 60,
              );
              if (proposal.isReadyForCoachReview) {
                final draftId = await GeneratedExerciseDraftRepository.instance.saveDraft(proposal.exercise!);
                generatedMissingDrafts.add(proposal.exercise!['name'].toString() + ' (مسودة رقم ' + draftId.toString() + ')');
              } else {
                generatedMissingDrafts.add('تعذر توليد مسودة للتصنيف ' + block['category'].toString() + ': ' +
                    [...proposal.missingInformation, ...proposal.warnings].join('؛ '));
              }
            }
          }
          if (missingBlocks.isNotEmpty) {
            throw StateError('لا يمكن إنشاء وحدة تنفيذية ناقصة عن اختيارات المدرب. التصنيفات/الأهداف التي لم تجد تدريبًا معتمدًا: ' + missingBlocks.map((block) => block['category'].toString() + (block['purpose']?.toString().isNotEmpty == true ? ' — ' + block['purpose'].toString() : '')).join('؛ ') + '. المسودات التي أُنشئت: ' + generatedMissingDrafts.join('؛ ') + '. افتح «عرض ومراجعة مسودات التدريبات المولّدة»، وراجع واعتمد التدريبات أولًا، ثم أعد إنشاء البرنامج. لم يُدرج أي تدريب مولّد غير معتمد في وحدة قابلة للتنفيذ.');
          }
          final missingIndividualTargets = <String>[];
          for (final entry in individualDevelopmentTargets.entries) {
            for (final target in entry.value) {
              final covered = chosen.any((exercise) {
                if (!_exerciseMatchesTargets(exercise, {target})) return false;
                final assignments = exercise['_individual_objectives_by_athlete'];
                return assignments == null || assignments is! Map ||
                    assignments.containsKey(entry.key);
              });
              if (!covered) {
                final athleteRows = selectedAthletes.where((athlete) => athlete.id == entry.key);
                final athleteName = athleteRows.isEmpty ? 'مصارع ${entry.key}' : athleteRows.first.name;
                missingIndividualTargets.add('$athleteName: $target');
              }
            }
          }
          weeklyUnitCounts[week + 1] = (weeklyUnitCounts[week + 1] ?? 0) + 1;
          if (chosen.isEmpty) weeklyEmptyUnitCounts[week + 1] = (weeklyEmptyUnitCounts[week + 1] ?? 0) + 1;
          weeklyMissingBlocks[week + 1] = (weeklyMissingBlocks[week + 1] ?? 0) + missingBlocks.length;
          final mainAllocated = _allocatePhaseTime(chosen, mainMinutes * 60);
          chosen
            ..clear()
            ..addAll(mainAllocated);
          final warmupTotal = warmupChosen.fold<int>(0, (sum, item) => sum + (item['allocated_seconds'] as int));
          final mainTotal = chosen.fold<int>(0, (sum, item) => sum + (item['allocated_seconds'] as int));
          final cooldownTotal = cooldownChosen.fold<int>(0, (sum, item) => sum + (item['allocated_seconds'] as int));
          if (chosen.isEmpty || chosen.any((item) => (item['allocated_seconds'] as int) < 20) ||
              warmupTotal != warmupMinutes * 60 || mainTotal != mainMinutes * 60 ||
              cooldownTotal != cooldownMinutes * 60 || warmupTotal + mainTotal + cooldownTotal != minutes * 60) {
            throw StateError('لا يمكن توزيع زمن الوحدة بدقة وبشكل عملي على التدريبات المختارة؛ عدّل زمن الجزء الرئيسي أو عدد الأجزاء.');
          }
          sectionSeconds['الإحماء'] = (sectionSeconds['الإحماء'] ?? 0) + warmupTotal;
          sectionSeconds['الجزء الرئيسي'] = (sectionSeconds['الجزء الرئيسي'] ?? 0) + mainTotal;
          sectionSeconds['التهدئة'] = (sectionSeconds['التهدئة'] ?? 0) + cooldownTotal;
          for (final exercise in chosen) {
            final type = exercise['_preparation_type']?.toString() ?? 'الإعداد المهاري';
            final seconds = (exercise['allocated_seconds'] as int?) ?? 0;
            preparationSeconds[type] = (preparationSeconds[type] ?? 0) + seconds;
            phasePreparationSeconds[phase]![type] = (phasePreparationSeconds[phase]![type] ?? 0) + seconds;
          }
          final generatedDoses = <int, Map<String, Object?>>{};
          final doseTargets = <MapEntry<Map<String, Object?>, String>>[
            ...warmupChosen.map((exercise) => MapEntry(exercise, 'الإحماء')),
            ...chosen.map((exercise) => MapEntry(exercise, 'الجزء الرئيسي')),
            ...cooldownChosen.map((exercise) => MapEntry(exercise, 'التهدئة')),
          ];
          final experienceValues = selectedAthletes
              .map((athlete) => athlete.trainingExperienceYears)
              .toList();
          final allExperienceRecorded = experienceValues.isNotEmpty &&
              experienceValues.every((value) => value != null);
          final knownExperienceValues = experienceValues.whereType<double>().toList();
          final experienceRange = knownExperienceValues.isEmpty
              ? null
              : knownExperienceValues.reduce((a, b) => a > b ? a : b) -
                  knownExperienceValues.reduce((a, b) => a < b ? a : b);
          final selectedTrainingLevels = selectedAthletes
              .map((athlete) => athlete.trainingLevel)
              .toSet();
          // A group mean must not masquerade as an individual athlete's
          // training age. Use a mean only when every selected athlete has a
          // recorded, closely comparable experience and the same experience level.
          final comparableGroupExperience = allExperienceRecorded &&
              selectedTrainingLevels.length == 1 &&
              experienceRange != null && experienceRange <= 0.5;
          final averageExperienceYears = comparableGroupExperience
              ? knownExperienceValues.reduce((a, b) => a + b) /
                  knownExperienceValues.length
              : null;
          final trainingLevelContext = selectedTrainingLevels.length == 1
              ? selectedTrainingLevels.single
              : 'مختلط؛ لا يمثل مستوى واحد جميع المصارعين';
          final experienceContextNote = selectedAthletes.length == 1
              ? (allExperienceRecorded
                  ? 'خبرة تدريبية مسجلة للاعب الفردي.'
                  : 'سنوات الخبرة التدريبية غير مسجلة لهذا اللاعب؛ لم تُستخدم في تخصيص الجرعة.')
              : !allExperienceRecorded
                  ? 'مجموعة تضم بيانات خبرة تدريبية ناقصة؛ لم يُستخدم متوسط الخبرة لتجنب تمثيل اللاعبين بمتوسط مضلل.'
                  : !comparableGroupExperience
                      ? 'مستويات الخبرة أو سنواتها متفاوتة؛ لم يُستخدم متوسط المجموعة لتخصيص جرعة موحدة.'
                      : 'خبرات المصارعين المسجلة متقاربة (فارق لا يتجاوز نصف سنة)؛ استُخدم متوسط وصفي للمجموعة، ولا يحل محل التقييم الفردي.';
          for (final target in doseTargets) {
            final exercise = target.key;
            final exerciseId = exercise['id'];
            if (exerciseId is! int || exercise['_requires_manual_coach_dose'] == true) continue;
            final proposal = WrestlingLoadDosageEngine.generate(
              exercise: exercise,
              ageGroup: _effectiveAgeGroup,
              unitIntensity: unitIntensity,
              section: target.value,
              timeBudgetSeconds: (exercise['allocated_seconds'] as int?) ?? 0,
              trainingMethod: _trainingMethod,
              trainingLevel: trainingLevelContext,
              averageExperienceYears: averageExperienceYears,
              experienceContextNote: experienceContextNote,
              hasAssessmentData: assessmentLines.isNotEmpty,
            );
            if (proposal != null) {
              generatedDoses[exerciseId] = proposal;
            } else {
              exercise['_requires_manual_coach_dose'] = true;
              exercise['_manual_dose_reason'] =
                  'تعذر توليد جرعة آلية موثوقة لهذا التدريب ضمن البيانات والزمن المتاحين؛ يحدد المدرب الشدة والحجم والكثافة.';
              exercise['_manual_dose_fields'] = 'الشدة؛ الحجم؛ الكثافة (العمل والراحة)';
              exercise['_coach_approval_required'] = true;
            }
          }
          bool phaseDoseMatchesExactly(List<Map<String, Object?>> exercises) {
            if (exercises.isEmpty) return false;
            var prescribedTotal = 0;
            var allocatedTotal = 0;
            for (final exercise in exercises) {
              if (exercise['_requires_manual_coach_dose'] == true) {
                // The section remains pending until the coach enters all dose
                // fields and the editor validates its exact time allocation.
                continue;
              }
              final dose = generatedDoses[exercise['id']];
              if (dose == null) return false;
              prescribedTotal += WrestlingLoadDosageEngine.totalSeconds(dose);
              allocatedTotal += (exercise['allocated_seconds'] as int?) ?? 0;
            }
            // Validate the automatically prescribed portion exactly. Manual
            // entries reserve their allocated time but remain pending until
            // the coach supplies work/rest and the editor validates the total.
            return prescribedTotal == allocatedTotal;
          }
          if (!phaseDoseMatchesExactly(warmupChosen) ||
              !phaseDoseMatchesExactly(chosen) ||
              !phaseDoseMatchesExactly(cooldownChosen)) {
            throw StateError('تعذر بناء جرعات تستهلك الزمن المحدد بالكامل مع احتساب العمل والراحة بين المجموعات والتكرارات؛ لم تُنشأ الوحدة بجرعات غير مكتملة. راجع عدد التدريبات أو الزمن المتاح.');
          }
          final autoDosedChosen = chosen.where((e) => e['_requires_manual_coach_dose'] != true).toList();
          final unitLoadProfile = TrainingUnitLoadAnalyzer.analyze(
            exercises: autoDosedChosen,
            doses: generatedDoses,
          );
          final unitLoadProfileText = TrainingUnitLoadAnalyzer.format(unitLoadProfile);
          final unitCompatibility = TrainingUnitLoadCompatibility.assess(
            targetIntensity: unitIntensity,
            exercises: autoDosedChosen,
            doses: generatedDoses,
          );
          final unitCompatibilityText = TrainingUnitLoadCompatibility.format(unitCompatibility);
          weeklyLoadRecords.putIfAbsent(week, () => <Map<String, Object?>>[]).add({
            'intensity': unitIntensity,
            'profile': unitLoadProfile,
            'compatibility': unitCompatibility,
          });
          String phaseDoseSummary(List<Map<String, Object?>> exercises, String section) {
            return exercises.map((exercise) {
              final dose = generatedDoses[exercise['id']];
              final allocated = (exercise['allocated_seconds'] as int?) ?? 0;
              final detail = exercise['_requires_manual_coach_dose'] == true
                  ? 'جرعة معلقة لاعتماد المدرب: الشدة والحجم والكثافة يحددها المدرب؛ السبب: ${exercise['_manual_dose_reason'] ?? 'مراجعة مطلوبة'}.'
                  : dose == null
                  ? 'تعذر توليد مقترح جرعة ضمن الزمن المتاح؛ يلزم تعديل التوزيع.'
                  : '${dose['sets']} مجموعة؛ ${dose['reps']}؛ عمل ${dose['work_seconds']} ث لكل مجموعة؛ راحة بين المجموعات ${dose['rest_seconds']} ث؛ راحة بين التكرارات ${dose['rest_between_reps_seconds'] ?? 0} ث؛ شدة ${dose['intensity']}؛ مصدر الشدة: ${dose['dose_intensity_source_note'] ?? 'غير محدد'}؛ زمن الجرعة ${dose['total_seconds']} ث؛ متبقٍ من الزمن: ${dose['remaining_schedule_seconds'] ?? 0} ث';
              return '• ${exercise['exercise_name']} — ${section}: زمن مخصص ${allocated} ث — ${detail}';
            }).join('\n');
          }
          final chosenSummary = chosen.map((exercise) {
            final blockPurpose = exercise['_unit_block_purpose']?.toString().trim() ?? '';
            final blockCategory = exercise['_unit_block_category']?.toString() ?? exercise['category']?.toString() ?? 'غير محدد';
            final assignments = exercise['_individual_objectives_by_athlete'];
            final individualText = assignments is Map
                ? assignments.entries.map((entry) {
                    final athletes = selectedAthletes.where((athlete) => athlete.id == entry.key);
                    final athleteName = athletes.isEmpty ? 'مصارع ${entry.key}' : athletes.first.name;
                    return '$athleteName: ${entry.value}';
                  }).join('، ')
                : '';
            final evidence = exercise['evidence_class']?.toString() ?? 'غير محدد';
            final dose = generatedDoses[exercise['id']];
            final allocatedSeconds = (exercise['allocated_seconds'] as int?) ?? 0;
            final doseText = exercise['_requires_manual_coach_dose'] == true
                ? 'الجرعة غير مولدة آليًا — الشدة والحجم والكثافة من اختصاص المدرب — السبب: ${exercise['_manual_dose_reason'] ?? 'مراجعة مطلوبة'}'
                : dose == null
                ? 'تعذر توليد جرعة ضمن الحصة الزمنية المتاحة؛ يلزم تعديل عدد التدريبات أو الزمن.'
                : '${dose['sets']} مجموعات × ${dose['reps']}؛ عمل ${dose['work_seconds']} ث لكل مجموعة؛ راحة بين المجموعات ${dose['rest_seconds']} ث؛ راحة بين التكرارات ${dose['rest_between_reps_seconds'] ?? 0} ث؛ شدة ${dose['intensity']}؛ مصدر الشدة: ${dose['dose_intensity_source_note'] ?? 'غير محدد'}؛ كثافة ${dose['density']}؛ زمن الجرعة الفعلي ${dose['total_seconds']} ث (مقترح آلي قائم على قواعد، غير مرجعي)';
            return '• ${exercise['exercise_name'] ?? 'تدريب'} — تصنيف الإعداد: ${exercise['_preparation_type'] ?? 'الإعداد المهاري'} — جزء الوحدة: $blockCategory'
                '${blockPurpose.isNotEmpty ? ' — غرض الجزء: $blockPurpose' : ''}'
                '${individualText.isNotEmpty ? ' — تخصيص فردي: $individualText' : ''}'
                ' — الموقف: ${exercise['wrestling_situation']}'
                ' — التركيز الفني: ${exercise['technical_focus']}'
                ' — المستهدف: ${exercise['target_capacities'] ?? 'غير محدد'}'
                ' — الزمن المخصص داخل الجزء الرئيسي: $allocatedSeconds ثانية'
                ' — ملاءمة الفئة: ${exercise['_population_suitability_status'] ?? 'غير محدد'}'
                '${exercise['_requires_manual_coach_dose'] == true ? ' — حالة الجرعة: معلقة لاعتماد المدرب (الشدة والحجم والكثافة)' : ''}'
                ' — حالة المراجعة العلمية: ${exercise['_population_review_status'] ?? 'غير متاحة'}'
                ' — حالة اعتماد المدرب للملاءمة: ${exercise['_population_coach_approval_status'] ?? 'غير متاحة'}'
                '${(exercise['_population_prerequisites']?.toString().trim().isNotEmpty ?? false) ? ' — اشتراطات الفئة: ${exercise['_population_prerequisites']}' : ''}'
                '${(exercise['_population_review_reasons']?.toString().trim().isNotEmpty ?? false) ? ' — تنبيه المراجعة: ${exercise['_population_review_reasons']}' : ''}'
                ' — الدليل: $evidence — الجرعة المقترحة: $doseText — شدة الوحدة: $unitIntensity';
          }).join('\n');
          final templateMain = (unitTemplate?['main_content'] ?? unitTemplate?['main'] ?? '').toString().trim();
          final templateWarmup = (unitTemplate?['warmup_content'] ?? unitTemplate?['warmup'] ?? '').toString().trim();
          final templateCooldown = (unitTemplate?['cooldown_content'] ?? unitTemplate?['cooldown'] ?? '').toString().trim();
          final warmupSequence = warmupChosen
              .map((exercise) => exercise['exercise_name']?.toString() ?? 'تدريب إحماء')
              .join(' ثم ');
          final cooldownSequence = cooldownChosen
              .map((exercise) => exercise['exercise_name']?.toString() ?? 'تدريب تهدئة')
              .join(' ثم ');
          final warmupSessionText = [
            if (templateWarmup.isNotEmpty) templateWarmup,
            'تسلسل الإحماء المختار: $warmupSequence. يبدأ بتحريك ديناميكي مريح ثم ينتقل إلى حركة الوقفة المصارعية تدريجيًا، دون مقاومة عالية أو ألم.',
          ].join('\n');
          final cooldownSessionText = [
            if (templateCooldown.isNotEmpty) templateCooldown,
            'تسلسل التهدئة المختار: $cooldownSequence. خفض تدريجي لسرعة الحركة، وتنفس هادئ، وحركة مرونة مريحة دون ضغط أو ألم.',
          ].join('\n');
          final content = [
            if (weekFocus.isNotEmpty) 'تركيز الأسبوع ${week + 1}: $weekFocus',
            if (templateMain.isNotEmpty) 'محتوى الجزء الرئيسي وفق نموذج الوحدة المعتمد:\n$templateMain',
            'طريقة التدريب المختارة للجزء الرئيسي: $_trainingMethod. تطبق على جميع تدريبات الجزء الرئيسي في وحدات البرنامج؛ الإحماء والتهدئة يظلان وفق طبيعتهما الخاصة.',
            'مقترحات جرعات الإحماء:\n${phaseDoseSummary(warmupChosen, 'الإحماء')}',
            if (chosen.isNotEmpty) 'التدريبات المختارة من مكتبة المصارعة لهذه المسودة:\n$chosenSummary',
            unitLoadProfileText,
            unitCompatibilityText,
            'مقترحات جرعات التهدئة:\n${phaseDoseSummary(cooldownChosen, 'التهدئة')}',
            if (chosen.isEmpty) 'لم يتوفر تدريب مناسب في المكتبة لهذه الوحدة؛ راجع الأهداف أو أضف تدريبات مناسبة.',
            if (missingBlocks.isNotEmpty) 'لم يُستخدم تصنيف بديل غير مطابق. أُنشئت مسودات جديدة مطابقة للتصنيفات الناقصة، لكنها غير قابلة للتنفيذ حتى المراجعة العلمية واعتماد المدرب: ${generatedMissingDrafts.join('؛ ')}. افتح مسودات التدريبات المولّدة لمراجعتها.',
            if (chosenPrioritySkills.isNotEmpty) 'ارتباط أولي بأولويات مشتركة في التقييم: ${chosenPrioritySkills.join('، ')}. تحقق من ملاءمة هذا الارتباط قبل الاعتماد.',
            if (individualDevelopmentTargets.isNotEmpty) 'التدريبات الفردية المخصصة في هذه الوحدة تظهر بأسماء المصارعين وأهدافهم؛ راجع التخصيص قبل الاعتماد.',
            if (missingIndividualTargets.isNotEmpty) 'لم يتوفر تدريب مطابق للأهداف الفردية التالية: ${missingIndividualTargets.join('، ')}. لم يُنشأ بديل غير موثق؛ استكمل المكتبة أو اختر تدريبًا يدويًا.',
            if (awaitingPopulationReviewCount > 0)
              'تنبيه ملاءمة الفئة: يوجد $awaitingPopulationReviewCount تدريب/تدريبات اجتازت اعتماد المكتبة لكن سجل ملاءمتها العمرية ما زال بانتظار المراجعة العلمية أو اعتماد المدرب. ما يظهر هنا مسودة للمراجعة فقط، ولا يعني أن الملاءمة أو الجرعة قد اعتُمدت.',
            if (notRecommendedPopulationCount > 0)
              'استُبعد $notRecommendedPopulationCount تدريب/تدريبات من التوليد لهذه الفئة لأنها مصنفة «غير موصى به حاليًا»؛ لا يمكن تجاوز هذا الاستبعاد بخفض الشدة أو التكرارات فقط.',
            if (missingPopulationSuitabilityCount > 0)
              'استُبعد $missingPopulationSuitabilityCount تدريب/تدريبات لعدم وجود سجل ملاءمة عمري؛ يلزم استكمال المراجعة قبل التوليد.',
            'راجع ترتيب التدريبات والجرعات والأحمال قبل الاعتماد.',
          ].join('\n\n');
          final ruleNotes = rules.take(2).map((r) => '• ${r['title']}: ${r['rule_text']}').join('\n');
          final sessionId = await db.addTrainingSession(
            programId: programId,
            sessionDate: date.toIso8601String(),
            phase: phase,
            objective: objective,
            durationMinutes: minutes,
            intensity: unitIntensity,
            warmup: warmupSessionText,
            mainContent: content,
            cooldown: cooldownSessionText,
            warmupMinutes: timeDistribution?['warmup'],
            mainMinutes: timeDistribution?['main'],
            cooldownMinutes: timeDistribution?['cooldown'],
            notes: 'مسودة مولدة تنظيميًا. طريقة التدريب التي اختارها المدرب للجزء الرئيسي: $_trainingMethod. تطبق على تدريبات الجزء الرئيسي في جميع الوحدات. $methodologyNote $weeklyMethodologyNote $timingNote $unitMethodologyNote ${weekFocus.isNotEmpty ? 'تركيز الأسبوع ${week + 1}: $weekFocus. ' : ''}تشكيل الحمل الأسبوعي المتموج وفق الفترة التدريبية وعدد الوحدات؛ الشدة المطبقة على هذه الوحدة: $unitIntensity. $unitLoadProfileText $unitCompatibilityText الجرعات المعروضة مقترحات آلية أولية قائمة على قواعد تصنيفية وليست جرعات منشورة أو ناتجة عن نموذج تعلم آلي/لغوي؛ يراجع المدرب ملاءمتها للمصارعين ومحتوى الوحدة. راجع نتائج المصارعين المختارين في وصف البرنامج قبل الاعتماد.\n$ruleNotes',
          );
          createdUnits++;
          for (var i = 0; i < warmupChosen.length; i++) {
            final exercise = warmupChosen[i];
            await db.addExerciseToSession(
              sessionId: sessionId,
              exerciseId: exercise['id'] as int,
              orderIndex: i,
              section: 'الإحماء',
              objectiveLink: 'إحماء عام وديناميكي تدريجي',
              sets: (generatedDoses[exercise['id']]?['sets'] as num?)?.toInt(),
              reps: generatedDoses[exercise['id']]?['reps']?.toString(),
              workSeconds: (generatedDoses[exercise['id']]?['work_seconds'] as num?)?.toInt(),
              restSeconds: (generatedDoses[exercise['id']]?['rest_seconds'] as num?)?.toInt(),
              allocatedSeconds: exercise['allocated_seconds'] as int,
              intensity: exercise['_requires_manual_coach_dose'] == true
                  ? 'يحددها المدرب' : generatedDoses[exercise['id']]?['intensity']?.toString() ?? 'منخفضة',
              coachNotes: exercise['_requires_manual_coach_dose'] == true
                  ? 'جرعة معلقة: يجب على المدرب مراجعة الملاءمة وتحديد الشدة والحجم والكثافة واعتمادها قبل التنفيذ. الزمن المخصص: ${exercise['allocated_seconds']} ثانية.'
                  : generatedDoses[exercise['id']] == null
                  ? 'تعذر توليد مقترح جرعة للإحماء ضمن الزمن المخصص؛ يلزم مراجعة المدرب.'
                  : 'مقترح إحماء منخفض الشدة. الجرعة الفعلية منفصلة عن زمن التنظيم والانتقال. الأساس: rule_based_generated_proposal؛ يراجع المدرب ملاءمتها.',
            );
            attachedExercises++;
          }
          for (var i = 0; i < chosen.length; i++) {
            final exercise = chosen[i];
            final sessionExerciseId = await db.addExerciseToSession(
              sessionId: sessionId,
              exerciseId: exercise['id'] as int,
              orderIndex: i,
              objectiveLink: [
                if ((exercise['_unit_block_category']?.toString().isNotEmpty ?? false))
                  'جزء الوحدة: ${exercise['_unit_block_category']}',
                if ((exercise['_unit_block_purpose']?.toString().trim().isNotEmpty ?? false))
                  'غرض الجزء: ${exercise['_unit_block_purpose']}',
                'تصنيف الإعداد: ${exercise['_preparation_type'] ?? 'الإعداد المهاري'}',
                exercise['wrestling_situation']?.toString() ?? '',
                exercise['technical_focus']?.toString() ?? '',
              ].where((value) => value.trim().isNotEmpty).join(' • '),
              sets: (generatedDoses[exercise['id']]?['sets'] as num?)?.toInt(),
              reps: generatedDoses[exercise['id']]?['reps']?.toString(),
              workSeconds: (generatedDoses[exercise['id']]?['work_seconds'] as num?)?.toInt(),
              restSeconds: (generatedDoses[exercise['id']]?['rest_seconds'] as num?)?.toInt(),
              allocatedSeconds: exercise['allocated_seconds'] as int?,
              intensity: exercise['_requires_manual_coach_dose'] == true
                  ? 'يحددها المدرب' : generatedDoses[exercise['id']]?['intensity']?.toString() ?? unitIntensity,
              coachNotes: [
                if (exercise['_requires_manual_coach_dose'] == true)
                  'جرعة معلقة لاعتماد المدرب: يجب إدخال الشدة والحجم والكثافة ومراجعة الملاءمة قبل التنفيذ. السبب: ${exercise['_manual_dose_reason'] ?? 'مراجعة مطلوبة'}. الزمن المخصص: ${exercise['allocated_seconds']} ثانية.',
                'اختيار من مكتبة التدريبات؛ راجع ارتباط التدريب بهدف الوحدة والموقف المصارعي.',
                if (generatedDoses[exercise['id']] != null)
                  'مقترح جرعة آلي قائم على قواعد تصنيفية داخل التطبيق، وليس نموذج تعلم آلي/لغوي ولا جرعة منشورة أو مثبتة علميًا. الأساس: ${generatedDoses[exercise['id']]!['dose_basis']}. الكثافة: ${generatedDoses[exercise['id']]!['density']}. إجمالي الزمن المحسوب: ${generatedDoses[exercise['id']]!['total_seconds']} ثانية. مصدر الشدة: ${generatedDoses[exercise['id']]!['dose_intensity_source_note']}. ${generatedDoses[exercise['id']]!['assessment_context']} يعتمد التنفيذ النهائي على مراجعة المدرب.',
                if (generatedDoses[exercise['id']] == null)
                  'لم تتوفر حصة زمنية كافية لتوليد جرعة آلية؛ لا تُستخدم أرقام بديلة تلقائيًا.',
                if (chosenPrioritySkills.isNotEmpty)
                  'تطابق نصي صريح مع مهارة مشتركة تحتاج متابعة: ${chosenPrioritySkills.join('، ')}. هذه قرينة تنظيمية أولية وليست إثباتًا لفاعلية التدريب.',
                if (exercise['_individual_objectives_by_athlete'] is Map)
                  'التخصيص الفردي تنظيمي وفق تطابق اسم الهدف مع الهدف المسجل للمصارع؛ يراجع المدرب ملاءمة التدريب ولا يعد ذلك إثباتًا للفاعلية.',
              ].join(' '),
            );
            final individualObjectives = exercise['_individual_objectives_by_athlete'];
            if (individualObjectives is Map) {
              final assignments = <int, String>{};
              for (final entry in individualObjectives.entries) {
                final athleteId = entry.key;
                final objectiveName = entry.value?.toString().trim() ?? '';
                if (athleteId is int && objectiveName.isNotEmpty) {
                  assignments[athleteId] = objectiveName;
                }
              }
              if (assignments.isNotEmpty) {
                await db.setSessionExerciseAthleteAssignments(
                  sessionExerciseId,
                  assignments,
                );
                final doseEvidenceRecords = await db.getExerciseDoseEvidence(
                  exerciseId: (exercise['id'] as num).toInt(),
                );
                final individualDoses = IndividualExerciseDosePlanner.generate(
                  exercise: exercise,
                  athletes: selectedAthletes,
                  objectivesByAthlete: assignments,
                  ageGroup: _effectiveAgeGroup,
                  unitIntensity: unitIntensity,
                  section: 'الجزء الرئيسي',
                  timeBudgetSeconds: (exercise['allocated_seconds'] as int?) ?? 0,
                  trainingMethod: _trainingMethod,
                  sharedDose: generatedDoses[exercise['id']],
                  doseEvidenceRecords: doseEvidenceRecords,
                );
                if (individualDoses.isNotEmpty) {
                  await db.setSessionExerciseAthleteDoses(
                    sessionExerciseId,
                    individualDoses,
                  );
                }
              }
            }
            attachedExercises++;
          }
          for (var i = 0; i < cooldownChosen.length; i++) {
            final exercise = cooldownChosen[i];
            await db.addExerciseToSession(
              sessionId: sessionId,
              exerciseId: exercise['id'] as int,
              orderIndex: i,
              section: 'التهدئة',
              objectiveLink: 'تهدئة واستشفاء تدريجي',
              sets: (generatedDoses[exercise['id']]?['sets'] as num?)?.toInt(),
              reps: generatedDoses[exercise['id']]?['reps']?.toString(),
              workSeconds: (generatedDoses[exercise['id']]?['work_seconds'] as num?)?.toInt(),
              restSeconds: (generatedDoses[exercise['id']]?['rest_seconds'] as num?)?.toInt(),
              allocatedSeconds: exercise['allocated_seconds'] as int,
              intensity: exercise['_requires_manual_coach_dose'] == true
                  ? 'يحددها المدرب' : generatedDoses[exercise['id']]?['intensity']?.toString() ?? 'منخفضة جدًا',
              coachNotes: exercise['_requires_manual_coach_dose'] == true
                  ? 'جرعة التهدئة معلقة: يراجع المدرب ملاءمة التدريب ويحدد الشدة والحجم والكثافة (العمل والراحة) ويعتمدها قبل التنفيذ. الزمن المخصص: ${exercise['allocated_seconds']} ثانية.'
                  : generatedDoses[exercise['id']] == null
                  ? 'تعذر توليد مقترح جرعة للتهدئة ضمن الزمن المخصص؛ يلزم مراجعة المدرب.'
                  : 'مقترح تهدئة واستعادة منخفضة جدًا. الجرعة الفعلية منفصلة عن زمن التنظيم والانتقال. الأساس: rule_based_generated_proposal؛ يراجع المدرب ملاءمتها.',
            );
            attachedExercises++;
          }
        }
      }

      final weeklyCoverageLines = List<String>.generate(totalWeeks, (index) {
        final number = index + 1;
        final focus = weeklyFocus.isEmpty ? 'تركيز الأسبوع يحدده المدرب' : weeklyFocus[index % weeklyFocus.length];
        return 'الأسبوع $number — $focus: وحدات ${weeklyUnitCounts[number] ?? 0}، وحدات بلا تدريبات ${weeklyEmptyUnitCounts[number] ?? 0}، أجزاء بلا تدريب مطابق ${weeklyMissingBlocks[number] ?? 0}';
          }).join('\n');
      final weeklyLoadReviewLines = weeklyLoadRecords.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key));
      final weeklyLoadReview = weeklyLoadReviewLines.map((entry) {
        final review = TrainingWeeklyLoadAnalyzer.analyze(units: entry.value);
        return 'الأسبوع ${entry.key + 1}: ${TrainingWeeklyLoadAnalyzer.format(review)}';
      }).join('\n');
      final totalEmptyUnits = weeklyEmptyUnitCounts.values.fold<int>(0, (sum, value) => sum + value);
      final totalMissingBlocks = weeklyMissingBlocks.values.fold<int>(0, (sum, value) => sum + value);
      final totalSeconds = sectionSeconds.values.fold<int>(0, (sum, value) => sum + value);
      final sectionReport = sectionSeconds.entries.map((e) => '${e.key}: ${_minutesText(e.value)} دقيقة (${_percentText(e.value, totalSeconds)})').join('\n');
      final preparationReport = preparationSeconds.entries.map((e) => '${e.key}: ${_minutesText(e.value)} دقيقة (${_percentText(e.value, totalSeconds)})').join('\n');
      final phaseReport = phaseWeeks.keys.map((phase) => '$phase — ${phaseWeeks[phase]} أسبوع: ${_minutesText(phaseSeconds[phase] ?? 0)} دقيقة (${_percentText(phaseSeconds[phase] ?? 0, totalSeconds)})').join('\n');
      final phaseTypeReport = phaseWeeks.keys.map((phase) {
        final rows = phasePreparationSeconds[phase]!.entries.map((e) =>
          '  • ${e.key}: ${_minutesText(e.value)} دقيقة (${_percentText(e.value, phaseSeconds[phase] ?? 0)})').join('\n');
        return '$phase\\n$rows';
      }).join('\n');
      if (sectionSeconds['الإحماء']! + sectionSeconds['الجزء الرئيسي']! + sectionSeconds['التهدئة']! != totalSeconds ||
          preparationSeconds.values.fold<int>(0, (sum, value) => sum + value) != sectionSeconds['الجزء الرئيسي'] ||
          phaseSeconds.values.fold<int>(0, (sum, value) => sum + value) != totalSeconds) {
        throw StateError('فشل التحقق من التطابق الحسابي لأزمنة البرنامج؛ لم تُحفظ المجاميع غير المتطابقة.');
      }
      final timeSummary = '\\n\\nالتوزيع الزمني الإجمالي للبرنامج التدريبي (بالدقائق):'
          '\\nعدد الوحدات التدريبية: $createdUnits وحدة.'
          '\\nإجمالي البرنامج: ${_minutesText(totalSeconds)} دقيقة (${(totalSeconds / 3600).toStringAsFixed(2)} ساعة).'
          '\\nأجزاء الوحدات:\\n$sectionReport'
          '\\nأنواع الإعداد داخل الجزء الرئيسي:\\n$preparationReport'
          '\\nالمراحل التدريبية:\\n$phaseReport'
          '\\nتصنيفات الإعداد داخل كل مرحلة:\\n$phaseTypeReport'
          '\\n\\nمراجعة تموج الأحمال الأسبوعي المرتبطة بجرعات الوحدات:\\n$weeklyLoadReview';
      await db.updateTrainingProgram(programId,
        name: _name.text.trim(),
        season: 'خطة ${_months.text} شهر - $_effectiveAgeGroup - $_style',
        startDate: _start.toIso8601String(),
        endDate: endDate.toIso8601String(),
        objective: '$programObjective$timeSummary');
      if (!mounted) return;
      setState(() { _busy = false; _status = ''; });
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('تم إنشاء المسودة التدريبية'),
          content: Text(
            'تم إنشاء البرنامج «${_name.text.trim()}» مع $createdUnits وحدة تدريبية.\n'
            'التدريبات المرتبطة من مكتبة المصارعة: $attachedExercises.\n'
            'التدريبات المتاحة للتوليد الآلي بعد فحص الملاءمة والسلامة: ${eligibleExercises.length}.\n'
            'تدريبات معلقة لتقنين المدرب: ${coachDoseFallbackExercises.length}؛ لا تُنفذ قبل مراجعة الملاءمة وإدخال الشدة والحجم والكثافة واعتمادها.\n'
            'القواعد العلمية المعتمدة المتاحة: ${rules.length}.\n'
            'عناصر التطوير النشطة المطابقة للفئة والأسلوب: ${applicableCapacities.length}.\n'
            '$methodologyNote\n$weeklyMethodologyNote\n$timingNote\n$unitMethodologyNote\n\n'
            'مراجعة التغطية الأسبوعية (مؤشر تنظيمي للمراجعة):\n$weeklyCoverageLines\n'
            'الإجمالي: وحدات بلا تدريبات $totalEmptyUnits، وأجزاء بلا تدريب مطابق $totalMissingBlocks.\n\n'
            '${suitableExercises.isEmpty ? 'تنبيه: لم توجد تدريبات ملائمة في مكتبة المصارعة للفئة والأسلوب المحددين.' : eligibleExercises.isEmpty ? 'تنبيه: لا توجد تدريبات اجتازت ضوابط الملاءمة والسلامة لهذه الفئة والأسلوب.' : 'استكمل جرعات التدريبات داخل كل وحدة؛ لا يمكن تسجيل تنفيذ الوحدة حتى يساوي مجموع أزمنة العمل والراحة زمنها الكلي.'}\n\n'
            'تُعرض التقييمات المهارية المسجلة بوصفها بيانات وصفية للمراجعة فقط؛ لا يصدر النظام توصيات آلية أو تصنيفًا للمستوى دون سلم تقييم موثق ومعتمد. يطبق النظام ضوابط الملاءمة العمرية والأسلوب والسلامة تلقائيًا؛ ولا يعني إتاحة التدريب للتوليد أن جرعته مثبتة علميًا. تظل الجرعات المقترحة موسومة بحسب أساسها وحدود دليلها، ويمكن للمدرب مراجعة تفاصيل أي تدريب من المكتبة.'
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
                'حدد عناصر التخطيط التي يقررها المدرب. يختار WAC تدريبات من المكتبة وفق الفئة والأسلوب وأهداف التطوير، ويعرض مستوى الدليل. الجرعات غير المنشورة لا تُخترع، وتظل مسؤولية المدرب مراجعة ملاءمة الاختيار والجرعة والسلامة.',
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
          TextField(controller: _warmupMinutes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'زمن الإحماء بالدقائق (12–20)', helperText: 'تدرج من رفع الحرارة إلى الحركة الخاصة بالمصارعة.')),
          const SizedBox(height: 10),
          TextField(controller: _cooldownMinutes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'زمن التهدئة والختام بالدقائق', helperText: 'يحدد المدرب المدة المناسبة؛ خفض تدريجي للنشاط ثم مرونة مريحة وتنفس/استرخاء.')),
          const SizedBox(height: 6),
          Builder(builder: (context) {
            final total = int.tryParse(_minutes.text) ?? 0;
            final warm = int.tryParse(_warmupMinutes.text) ?? 0;
            final cool = int.tryParse(_cooldownMinutes.text) ?? 0;
            final main = total - warm - cool;
            return Text('الجزء الرئيسي المتاح تلقائيًا: ${main > 0 ? main : 0} دقيقة | المعادلة: $warm + ${main > 0 ? main : 0} + $cool = ${warm + (main > 0 ? main : 0) + cool} دقيقة', style: const TextStyle(fontSize: 12, color: Colors.blueGrey));
          }),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _ageGroup,
            decoration: const InputDecoration(labelText: 'الفئة العمرية المستهدفة'),
            items: const ['براعم', 'ناشئين', 'فئة مخصصة'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: _busy ? null : (v) => setState(() => _ageGroup = v ?? _ageGroup),
          ),
          if (_ageGroup == 'فئة مخصصة') ...[
            const SizedBox(height: 8),
            TextField(
              controller: _customAgeGroup,
              enabled: !_busy,
              decoration: const InputDecoration(
                labelText: 'اسم الفئة العمرية',
                hintText: 'مثال: فئة 18–20 سنة',
                helperText: 'يجب تحديد العمر الفعلي لكل لاعب وتسجيل ملاءمة التدريبات لهذا النطاق.',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: TextField(
                  controller: _customAgeMin,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'أقل عمر (سنة)'),
                )),
                const SizedBox(width: 12),
                Expanded(child: TextField(
                  controller: _customAgeMax,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'أقصى عمر (سنة)'),
                )),
              ],
            ),
          ],
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _style,
            decoration: const InputDecoration(labelText: 'أسلوب المصارعة'),
            items: const ['حرة', 'رومانية'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: _busy ? null : (v) => setState(() => _style = v ?? _style),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _intensityMode,
            decoration: const InputDecoration(
              labelText: 'طريقة التحكم في تموج الأحمال',
              helperText: 'الافتراضي هو التموج التلقائي الذكي.',
            ),
            items: const [
              DropdownMenuItem(value: 'تلقائي ذكي', child: Text('تلقائي ذكي — النظام يقترح التوزيع')),
              DropdownMenuItem(value: 'موجّه', child: Text('موجّه — اختيار نمط جاهز')),
              DropdownMenuItem(value: 'يدوي', child: Text('يدوي — تحديد شدة كل وحدة')),
            ],
            onChanged: _busy ? null : (value) => setState(() {
              _intensityMode = value ?? 'تلقائي ذكي';
              _manualIntensityOverrides.clear();
            }),
          ),
          if (_intensityMode == 'موجّه') ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _guidedPattern,
              decoration: const InputDecoration(labelText: 'النمط الإرشادي'),
              items: const [
                DropdownMenuItem(value: '1:1', child: Text('1:1 — وحدة أقل مقابل وحدة مرتفعة')),
                DropdownMenuItem(value: '1:2', child: Text('1:2 — وحدة أقل مقابل وحدتين مرتفعتين')),
                DropdownMenuItem(value: '1:3', child: Text('1:3 — وحدة أقل مقابل ثلاث وحدات مرتفعة')),
                DropdownMenuItem(value: '2:1', child: Text('2:1 — وحدتان أقل مقابل وحدة مرتفعة')),
                DropdownMenuItem(value: 'تموج تلقائي', child: Text('تموج متدرج مع استشفاء')),
                DropdownMenuItem(value: 'مرتفعان منفصلان', child: Text('وحدتان مرتفعتا الحمل يفصل بينهما حمل أقل (عند 5 وحدات فأكثر)')),
              ],
              onChanged: _busy ? null : (value) => setState(() => _guidedPattern = value ?? _guidedPattern),
            ),
            const Padding(
              padding: EdgeInsetsDirectional.only(start: 4, end: 4, top: 6),
              child: Text(
                'النسبة تعني: العدد الأول لوحدات الحمل المتوسط/الأقل، والثاني لوحدات الحمل المرتفع/الأقصى. يوزع النظام النمط داخل أسبوع التدريب؛ وإذا كان عدد الوحدات لا يسمح بالفصل بين كل الوحدات المرتفعة فسيظهر تحذير للمراجعة. في المرحلة الانتقالية تُقدّم أولوية الحمل الخفيف والاستشفاء.',
                style: TextStyle(fontSize: 12, color: Colors.blueGrey),
              ),
            ),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                _intensityMode == 'تلقائي ذكي'
                  ? 'يحدد النظام التموج تلقائيًا حسب عدد الوحدات والفترة التدريبية، مع تجنب تتابع وحدتين مرتفعتي الحمل متى أمكن.'
                  : _intensityMode == 'موجّه'
                    ? 'يعرض النظام نمطًا إرشاديًا جاهزًا، ثم يراجع المدرب المعاينة قبل إنشاء المسودة.'
                    : 'يحدد المدرب شدة كل وحدة في شاشة المعاينة الأسبوعية. يعرض النظام التعارضات المحتملة ولا يغيّر اختيار المدرب تلقائيًا.',
              ),
            ),
          ),
          DropdownButtonFormField<String>(
            value: _higherIntensity,
            decoration: const InputDecoration(labelText: 'شدة مجموعة الوحدات الأعلى'),
            items: const ['أقل من الأقصى', 'أقصى']
                .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                .toList(),
            onChanged: _busy ? null : (v) => setState(() => _higherIntensity = v ?? _higherIntensity),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _lowerIntensity,
            decoration: const InputDecoration(labelText: 'شدة مجموعة الوحدات الأقل'),
            items: const ['متوسط', 'خفيف', 'راحة إيجابية']
                .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                .toList(),
            onChanged: _busy ? null : (v) => setState(() => _lowerIntensity = v ?? _lowerIntensity),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'يُشكّل الحمل أسبوعيًا بصورة متموجة: لا تتوالى وحدتان مرتفعتا الحمل، وتُدرج الراحة الإيجابية في نهاية الأسبوع التدريبي متى سمح عدد الوحدات. يتغير الحجم والشدة والراحة وفق الفترة التدريبية والفئة ومستوى المصارع ونتائج المتابعة. عند اختيار الأقصى، لا يُدرج إلا بعد التدرج وبشرط أهلية اللاعبين ومراجعة المدرب. درجات الكتاب: أقصى 90–100%، أقل من الأقصى 75–90%، متوسط 50–أقل من 75%، خفيف 35–50%، راحة إيجابية أقل من 30%. هذه تصنيفات عامة وليست وصفة جرعات موحدة للمصارعة.',
              style: TextStyle(fontSize: 12, color: Colors.blueGrey),
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _trainingMethod,
            decoration: const InputDecoration(
              labelText: 'طريقة التدريب للجزء الرئيسي',
              helperText: 'يطبق الاختيار على جميع تدريبات الجزء الرئيسي في البرنامج.',
            ),
            items: const [
              'مستمر',
              'فتري منخفض الشدة',
              'فتري مرتفع الشدة',
              'تكراري',
              'تنافسي',
              'مواقف مقيدة',
            ].map((method) => DropdownMenuItem(
              value: method,
              child: Text(method),
            )).toList(),
            onChanged: _busy
                ? null
                : (value) => setState(() {
                    _trainingMethod = value ?? _trainingMethod;
                  }),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _trainingMethod == 'مستمر'
                  ? 'عمل متصل دون فواصل بينية داخل الجرعة.'
                  : _trainingMethod == 'فتري منخفض الشدة'
                      ? 'فترات عمل تتخللها راحة نسبية قصيرة أو مقاربة لزمن العمل.'
                      : _trainingMethod == 'فتري مرتفع الشدة'
                          ? 'فترات عمل مرتفعة الشدة تتخللها راحة أطول نسبيًا.'
                          : _trainingMethod == 'تكراري'
                              ? 'تكرارات قليلة نسبيًا مع راحة أطول لاستعادة القدرة.'
                              : _trainingMethod == 'تنافسي'
                                  ? 'جولات من مواقف تنافسية محددة، مع راحة بين الجولات.'
                                  : 'مهام مصارعة بقيود يحددها المدرب مثل المساحة أو خيارات الهجوم أو وضع البداية.',
              style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('المصارعون المستهدفون بالبرنامج *',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  const Text('اختر المصارعين الذين ستُبنى لهم المسودة. سيُرفق البرنامج أحدث نتائج اختباراتهم المسجلة للرجوع إليها، دون افتراض مستويات معيارية.',
                    style: TextStyle(fontSize: 12)),
                  const SizedBox(height: 8),
                  if (_athletesLoading)
                    const LinearProgressIndicator()
                  else if (_athletes.isEmpty)
                    const Text('لا توجد بيانات مصارعين. أضف المصارعين أولاً من شاشة إدارة المصارعين.')
                  else ...[
                    Text('المحدد: ${_selectedAthleteIds.length} من ${_athletes.length}'),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _busy ? null : () => setState(() {
                          if (_selectedAthleteIds.length == _athletes.length) {
                            _selectedAthleteIds.clear();
                          } else {
                            _selectedAthleteIds
                              ..clear()
                              ..addAll(_athletes.where((a) => a.id != null).map((a) => a.id!));
                          }
                        }),
                        child: Text(_selectedAthleteIds.length == _athletes.length
                          ? 'إلغاء تحديد الكل' : 'تحديد كل المصارعين'),
                      ),
                    ),
                    ..._athletes.map((athlete) => CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: athlete.id != null && _selectedAthleteIds.contains(athlete.id),
                      onChanged: _busy || athlete.id == null ? null : (selected) {
                        setState(() {
                          if (selected == true) {
                            _selectedAthleteIds.add(athlete.id!);
                          } else {
                            _selectedAthleteIds.remove(athlete.id);
                          }
                        });
                      },
                      title: Text(athlete.name),
                      subtitle: Text('${athlete.wrestlingStyle} • ${athlete.teamName ?? 'بدون فريق'}'),
                    )),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (_busy) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(_status),
          ],
          OutlinedButton.icon(
            onPressed: _busy ? null : _createGeneratedExerciseDraft,
            icon: const Icon(Icons.add_circle_outline),
            label: const Text('إنشاء تدريب غير موجود بالمكتبة'),
          ),
          TextButton.icon(
            onPressed: _busy ? null : _showGeneratedExerciseDrafts,
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('عرض ومراجعة مسودات التدريبات المولّدة'),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _busy ? null : _generate,
            icon: const Icon(Icons.auto_awesome),
            label: Text(_busy ? 'جارٍ الإنشاء...' : 'إنشاء البرنامج والوحدات كمسودة'),
          ),
          const SizedBox(height: 8),
          const Text(
            'ملاحظة تخطيطية: يستخدم المولّد النماذج المعتمدة المتاحة فقط. عند غياب نموذج معتمد صالح، يعرض بنية تنظيمية أولية للمراجعة ولا يخترع جرعات أو شدات أو نسبًا تدريبية.',
            style: TextStyle(fontSize: 12, color: Colors.blueGrey),
          ),
        ],
      ),
    );
  }
}
