import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'teams_screen.dart';
import 'athletes_screen.dart';
import 'athlete_assessment_screen.dart';
import 'tests_screen.dart';
import 'skills_screen.dart';
import 'development_targets_review_screen.dart';
import 'training_screen.dart';
import 'training_plan_builder_screen.dart';
import 'athlete_response_screen.dart';
import 'training_monitoring_screen.dart';
import 'training_load_screen.dart';
import 'progress_screen.dart';
import 'reports_screen.dart';
import 'team_reports_screen.dart';
import 'exercise_population_review_screen.dart';

/// A focused six-step workflow over the app's existing screens and database.
/// The saved index is navigation progress only; it never claims a task is complete.
class GuidedWorkflowHome extends StatefulWidget {
  final VoidCallback onAdvanced;
  final void Function(BuildContext, Widget) onOpen;

  const GuidedWorkflowHome({
    super.key,
    required this.onAdvanced,
    required this.onOpen,
  });

  @override
  State<GuidedWorkflowHome> createState() => _GuidedWorkflowHomeState();
}

class _GuidedWorkflowHomeState extends State<GuidedWorkflowHome> {
  static const _stepKey = 'wac_guided_step';
  static const _navy = Color(0xFF081A35);
  static const _blue = Color(0xFF1677D2);
  static const _teal = Color(0xFF0D9488);

  int _step = 0;
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    _restoreStep();
  }

  Future<void> _restoreStep() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt(_stepKey) ?? 0;
      if (!mounted) return;
      setState(() {
        _step = saved.clamp(0, 5).toInt();
        _restored = true;
      });
    } catch (_) {
      if (mounted) setState(() => _restored = true);
    }
  }

  Future<void> _selectStep(int value) async {
    final next = value.clamp(0, 5).toInt();
    setState(() => _step = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_stepKey, next);
    } catch (_) {
      // Navigation remains usable even if preference storage is unavailable.
    }
  }

  void _open(Widget page) => widget.onOpen(context, page);

  @override
  Widget build(BuildContext context) {
    if (!_restored) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final progress = (_step + 1) / 6;
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FB),
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        title: const Text(
          'WAC HYBRID',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .5),
        ),
        actions: [
          TextButton.icon(
            onPressed: widget.onAdvanced,
            icon: const Icon(Icons.tune_rounded, color: Colors.white),
            label: const Text('متقدم', style: TextStyle(color: Colors.white)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(19),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [_navy, Color(0xFF123F72), Color(0xFF126B80)],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'مسار المدرب الموجّه',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'ستنتقل خطوة بخطوة من إدارة الفريق إلى التقييم والتخطيط والتنفيذ ومراجعة النتائج.',
                  style: TextStyle(
                    color: Color(0xFFE0ECF8),
                    height: 1.65,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 17),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          backgroundColor: Colors.white.withValues(alpha: .18),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF65D8FF),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${_step + 1} من 6',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Row(
                  children: [
                    Icon(Icons.storage_rounded,
                        color: Color(0xFF65D8FF), size: 17),
                    SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'الوضعان الموجّه والمتقدم يستخدمان بياناتك وسجلّك نفسيهما.',
                        style: TextStyle(
                          color: Color(0xFFBFEFE8),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _buildStepSelector(),
          const SizedBox(height: 14),
          _buildCurrentStep(),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _step == 0 ? null : () => _selectStep(_step - 1),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('السابق'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _selectStep(_step == 5 ? 0 : _step + 1),
                  icon: Icon(_step == 5
                      ? Icons.restart_alt_rounded
                      : Icons.arrow_forward_rounded),
                  label: Text(_step == 5 ? 'العودة للبداية' : 'الخطوة التالية'),
                  style: FilledButton.styleFrom(backgroundColor: _teal),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'التقدم هنا يحفظ موضعك في المسار فقط، ولا يسجل أن المهمة اكتملت. تأكد من حفظ بياناتك داخل كل شاشة قبل الانتقال.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF7A8798),
              fontSize: 10.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _open(const TeamReportsScreen()),
            icon: const Icon(Icons.summarize_rounded),
            label: const Text('تقارير الفرق'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _open(const ExercisePopulationReviewScreen()),
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('المراجعة العلمية للملاءمة العمرية'),
          ),
        ],
      ),
    );
  }

  Widget _buildStepSelector() {
    const labels = ['الفريق', 'التقييم', 'التخطيط', 'التنفيذ', 'الحمل', 'النتائج'];
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: List.generate(labels.length, (index) {
        final selected = index == _step;
        return ChoiceChip(
          label: Text('${index + 1}. ${labels[index]}'),
          selected: selected,
          onSelected: (_) => _selectStep(index),
          selectedColor: const Color(0xFFDCEFEF),
          labelStyle: TextStyle(
            color: selected ? _teal : const Color(0xFF526174),
            fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
            fontSize: 11,
          ),
          side: BorderSide(
            color: selected ? _teal : const Color(0xFFE0E7EF),
          ),
          backgroundColor: Colors.white,
        );
      }),
    );
  }

  Widget _buildCurrentStep() {
    switch (_step) {
      case 0:
        return _StepPanel(
          number: '01',
          title: 'الفريق والمصارعون',
          description:
              'ابدأ باختيار الفريق الحالي أو إنشاء فريق، ثم تأكد من وجود ملفات المصارعين وبياناتهم الأساسية.',
          icon: Icons.groups_rounded,
          color: _blue,
          primaryLabel: 'إدارة الفرق',
          onPrimary: () => _open(const TeamsScreen()),
          secondaryLabel: 'ملفات المصارعين',
          onSecondary: () => _open(const AthletesScreen()),
          tip: 'يمكنك العودة إلى هذه الخطوة لتحديث بيانات الفريق أو إضافة مصارع جديد.',
        );
      case 1:
        return _AssessmentWorkflowPanel(
          onOpenAthletes: () => _open(const AthletesScreen()),
          onOpenPhysical: () => _open(const TestsScreen()),
          onOpenSkills: () => _open(const SkillsScreen()),
          onReviewResults: () => _open(const AthleteAssessmentScreen()),
          onReviewTargets: () => _open(const DevelopmentTargetsReviewScreen()),
        );
      case 2:
        return _StepPanel(
          number: '03',
          title: 'إعداد البرنامج والوحدات',
          description:
              'حدد فترة البرنامج وعدد الوحدات أسبوعياً وزمن الوحدة، ثم راجع التدريبات والجرعات والأحمال المقترحة قبل اعتماد البرنامج.',
          icon: Icons.calendar_month_rounded,
          color: _teal,
          primaryLabel: 'بدء تخطيط برنامج تدريبي',
          onPrimary: () => _open(const TrainingPlanBuilderScreen()),
          secondaryLabel: 'إدارة البرامج والوحدات الحالية',
          onSecondary: () => _open(const TrainingScreen()),
          tip: 'ابدأ بإعداد البرنامج من المسار المباشر، أو افتح برامجك الحالية. لا يصبح أي برنامج معتمداً للتنفيذ إلا بعد مراجعته وموافقة المدرب.',
        );
      case 3:
        return _StepPanel(
          number: '04',
          title: 'تنفيذ الوحدات وتسجيل الاستجابة',
          description:
              'نفّذ الوحدة، ثم سجّل استجابة المصارع بعد التنفيذ في مكان موحّد: الجهد المدرك، التعب، الألم، والمدة الفعلية.',
          icon: Icons.play_circle_fill_rounded,
          color: const Color(0xFF287A9B),
          primaryLabel: 'تسجيل استجابة المصارع',
          onPrimary: () => _open(const AthleteResponseScreen()),
          secondaryLabel: 'متابعة التنفيذ',
          onSecondary: () => _open(const TrainingMonitoringScreen()),
          tip: 'تجنّب تسجيل RPE أو الاستجابة نفسها في أكثر من شاشة؛ استخدم سجل الاستجابة الموحد.',
        );
      case 4:
        return _StepPanel(
          number: '05',
          title: 'مراجعة توصية الحمل',
          description:
              'راجع التوصية وأسبابها والبيانات التي بُنيت عليها، ثم سجّل قرارك: قبول أو رفض أو تعديل. النظام لا يغيّر الحمل تلقائياً.',
          icon: Icons.monitor_heart_rounded,
          color: const Color(0xFFE18A28),
          primaryLabel: 'تحليل الحمل والتوصيات',
          onPrimary: () => _open(const TrainingLoadScreen()),
          tip: 'التوصية أداة مساعدة للمدرب وليست بديلاً عن التقييم الفني أو الطبي عند وجود ألم أو أعراض مقلقة.',
        );
      default:
        return _StepPanel(
          number: '06',
          title: 'متابعة التطور والتقارير',
          description:
              'قارن القياسات قبل البرنامج وبعده، وراجع تطور كل مصارع، ثم أصدر تقارير المصارعين أو الفريق.',
          icon: Icons.insights_rounded,
          color: const Color(0xFF477A69),
          primaryLabel: 'متابعة التطور',
          onPrimary: () => _open(const ProgressScreen()),
          secondaryLabel: 'تقارير المصارعين PDF',
          onSecondary: () => _open(const ReportsScreen()),
          tip: 'تعتمد المقارنة على القياسات المسجلة فعلياً؛ لا تُعرض نتائج تحسن غير موجودة في البيانات.',
        );
    }
  }
}

class _StepPanel extends StatelessWidget {
  final String number;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final String tip;

  const _StepPanel({
    required this.number,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    required this.tip,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E9F1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .11),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const Spacer(),
              Text(
                number,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF14243A),
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: const TextStyle(
              color: Color(0xFF66758A),
              fontSize: 12,
              height: 1.7,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onPrimary,
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(primaryLabel),
              style: FilledButton.styleFrom(
                backgroundColor: color,
                minimumSize: const Size(0, 48),
              ),
            ),
          ),
          if (secondaryLabel != null && onSecondary != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onSecondary,
                child: Text(secondaryLabel!),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F7FA),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded,
                    color: Color(0xFF287A9B), size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tip,
                    style: const TextStyle(
                      color: Color(0xFF486174),
                      fontSize: 11,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AssessmentWorkflowPanel extends StatelessWidget {
  final VoidCallback onOpenAthletes;
  final VoidCallback onOpenPhysical;
  final VoidCallback onOpenSkills;
  final VoidCallback onReviewResults;
  final VoidCallback onReviewTargets;

  const _AssessmentWorkflowPanel({
    required this.onOpenAthletes,
    required this.onOpenPhysical,
    required this.onOpenSkills,
    required this.onReviewResults,
    required this.onReviewTargets,
  });

  @override
  Widget build(BuildContext context) {
    const items = <(String, String, IconData, Color)>[
      ('القياسات الجسمية والبيانات الأساسية',
       'العمر، الطول، الوزن، العمر التدريبي، والنضج البيولوجي عند توافره.',
       Icons.straighten_rounded, Color(0xFF287A9B)),
      ('الاختبارات البدنية',
       'القدرات البدنية العامة والخاصة بالمصارعة وفق الاختبارات المتاحة.',
       Icons.fitness_center_rounded, Color(0xFF287A9B)),
      ('الاختبارات والتقييمات المهارية',
       'تقييم القدرات الهجومية والدفاعية والتكتيكية في المصارعة.',
       Icons.sports_martial_arts_rounded, Color(0xFF7656C8)),
      ('مراجعة نتائج التقييم',
       'عرض النتائج المسجلة ومراجعة اكتمالها واتجاه التغير دون إصدار حكم معياري غير موثق.',
       Icons.fact_check_rounded, Color(0xFF477A69)),
      ('مراجعة عناصر التطوير المستهدفة',
       'تُراجع العناصر المقترحة وتُعتمد أو تُعدّل قبل استخدامها في تخطيط البرنامج.',
       Icons.flag_circle_rounded, Color(0xFFE18A28)),
    ];

    final actions = [
      onOpenAthletes,
      onOpenPhysical,
      onOpenSkills,
      onReviewResults,
      onReviewTargets,
    ];

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFE2E9F1)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('02 — التقييم وتحديد عناصر التطوير',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900,
                color: Color(0xFF14243A))),
            const SizedBox(height: 7),
            const Text(
              'اتبع الترتيب التالي. كل شاشة تحفظ في سجل المصارع نفسه، ويمكنك الرجوع إليها من الوضع المتقدم دون إعادة إدخال البيانات.',
              style: TextStyle(color: Color(0xFF66758A), height: 1.65, fontSize: 12),
            ),
            const SizedBox(height: 12),
            ...List.generate(items.length, (index) {
              final item = items[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Material(
                  color: const Color(0xFFF8FAFD),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: actions[index],
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: item.$4.withValues(alpha: .12),
                            child: Text('${index + 1}',
                              style: TextStyle(color: item.$4, fontWeight: FontWeight.w900)),
                          ),
                          const SizedBox(width: 10),
                          Icon(item.$3, color: item.$4, size: 22),
                          const SizedBox(width: 10),
                          Expanded(child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.$1, style: const TextStyle(
                                fontWeight: FontWeight.w800, color: Color(0xFF24364B))),
                              const SizedBox(height: 3),
                              Text(item.$2, style: const TextStyle(
                                color: Color(0xFF718096), fontSize: 11, height: 1.5)),
                            ],
                          )),
                          const Icon(Icons.chevron_left_rounded, color: Color(0xFF8290A2)),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 4),
            const Text(
              'تنبيه: اقتراحات التطوير لا تُعتمد تلقائيًا. تظل بحاجة إلى مراجعة المدرب، ولا ينبغي أن تتحول إلى أهداف برنامج معتمدة قبل موافقته.',
              style: TextStyle(color: Color(0xFF8A5B1A), fontSize: 11, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}
