import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_screen.dart';
import 'teams_screen.dart';
import 'athletes_screen.dart';
import 'athlete_assessment_screen.dart';
import 'tests_screen.dart';
import 'training_screen.dart';
import 'athlete_response_screen.dart';
import 'training_monitoring_screen.dart';
import 'training_load_screen.dart';
import 'progress_screen.dart';
import 'reports_screen.dart';
import 'team_reports_screen.dart';
import 'guided_workflow_home.dart';

/// واجهتان تشغيليتان فوق التطبيق نفسه وقاعدة البيانات نفسها.
/// لا تنشئ هذه الطبقة أي قاعدة بيانات أو سجلات تدريبية موازية.
class HomeModeShell extends StatefulWidget {
  const HomeModeShell({super.key});

  @override
  State<HomeModeShell> createState() => _HomeModeShellState();
}

class _HomeModeShellState extends State<HomeModeShell> {
  static const _modeKey = 'wac_home_mode';
  static const _guided = 'guided';
  static const _advanced = 'advanced';

  String _mode = _guided;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _restoreMode();
  }

  Future<void> _restoreMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_modeKey);
      if (!mounted) return;
      setState(() {
        _mode = saved == _advanced ? _advanced : _guided;
        _ready = true;
      });
    } catch (_) {
      if (mounted) setState(() => _ready = true);
    }
  }

  Future<void> _setMode(String mode) async {
    setState(() => _mode = mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_modeKey, mode);
    } catch (_) {
      // يظل التبديل الحالي فعالاً حتى إذا تعذر حفظ التفضيل.
    }
  }

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_mode == _advanced) {
      return Stack(
        children: [
          const HomeScreen(),
          Positioned(
            left: 16,
            bottom: 18,
            child: SafeArea(
              child: FloatingActionButton.extended(
                heroTag: 'switch_to_guided',
                onPressed: () => _setMode(_guided),
                backgroundColor: const Color(0xFF0D9488),
                foregroundColor: Colors.white,
                icon: const Icon(Icons.route_rounded),
                label: const Text('الوضع الموجه'),
              ),
            ),
          ),
        ],
      );
    }

    return GuidedWorkflowHome(
      onAdvanced: () => _setMode(_advanced),
      onOpen: _open,
    );
  }
}

class _GuidedHome extends StatelessWidget {
  final VoidCallback onAdvanced;
  final void Function(BuildContext, Widget) onOpen;

  const _GuidedHome({required this.onAdvanced, required this.onOpen});

  static const _navy = Color(0xFF081A35);
  static const _blue = Color(0xFF1677D2);
  static const _teal = Color(0xFF0D9488);

  @override
  Widget build(BuildContext context) {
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
            onPressed: onAdvanced,
            icon: const Icon(Icons.tune_rounded, color: Colors.white),
            label: const Text('متقدم', style: TextStyle(color: Colors.white)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [_navy, Color(0xFF123F72), Color(0xFF126B80)],
              ),
              borderRadius: BorderRadius.circular(23),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'مسار المدرب الموجه',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'اتبع الخطوات بالترتيب لإدارة الفريق والتقييم والتخطيط ومتابعة الحمل. يمكنك الانتقال للوضع المتقدم في أي وقت.',
                  style: TextStyle(
                    color: Color(0xFFE0ECF8),
                    height: 1.7,
                    fontSize: 13,
                  ),
                ),
                SizedBox(height: 13),
                Row(
                  children: [
                    Icon(Icons.storage_rounded, color: Color(0xFF65D8FF), size: 18),
                    SizedBox(width: 7),
                    Text(
                      'جميع الخطوات تستخدم بياناتك الحالية نفسها',
                      style: TextStyle(
                        color: Color(0xFFBFEFE8),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 21),
          const Text(
            'خطوات العمل',
            style: TextStyle(
              color: _navy,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'افتح الخطوة المطلوبة، ثم ارجع إلى هذه الصفحة للانتقال إلى التالية.',
            style: TextStyle(color: Color(0xFF718096), fontSize: 12),
          ),
          const SizedBox(height: 13),
          _StepCard(
            number: '1',
            title: 'اختيار الفريق والمصارعين',
            description: 'إنشاء الفريق أو اختيار الفريق الحالي وإدارة ملفات المصارعين.',
            icon: Icons.groups_rounded,
            color: _blue,
            actionLabel: 'إدارة الفرق',
            onTap: () => onOpen(context, const TeamsScreen()),
            secondaryLabel: 'ملفات المصارعين',
            onSecondary: () => onOpen(context, const AthletesScreen()),
          ),
          _StepCard(
            number: '2',
            title: 'إجراء التقييم والاختبارات',
            description: 'راجع القياسات البدنية والمهارية وسجل نتائج الاختبارات للمصارعين.',
            icon: Icons.fact_check_rounded,
            color: const Color(0xFF7656C8),
            actionLabel: 'التقييم الشامل',
            onTap: () => onOpen(context, const AthleteAssessmentScreen()),
            secondaryLabel: 'تسجيل الاختبارات',
            onSecondary: () => onOpen(context, const TestsScreen()),
          ),
          _StepCard(
            number: '3',
            title: 'مراجعة عناصر التطوير',
            description: 'استخدم نتائج التقييم لتحديد العناصر التي تحتاج إلى تطوير قبل التخطيط.',
            icon: Icons.track_changes_rounded,
            color: const Color(0xFFE18A28),
            actionLabel: 'مراجعة التقييم',
            onTap: () => onOpen(context, const AthleteAssessmentScreen()),
          ),
          _StepCard(
            number: '4',
            title: 'إعداد البرنامج والوحدات',
            description: 'حدد مدة البرنامج وعدد الوحدات وزمن الوحدة، ثم أنشئ الخطة وراجعها.',
            icon: Icons.calendar_month_rounded,
            color: _teal,
            actionLabel: 'فتح التخطيط والتدريب',
            onTap: () => onOpen(context, const TrainingScreen()),
          ),
          _StepCard(
            number: '5',
            title: 'تنفيذ الوحدات وتسجيل الاستجابة',
            description: 'بعد التنفيذ، سجل استجابة المصارع مرة واحدة: الجهد المدرك والتعب والألم والمدة الفعلية.',
            icon: Icons.play_circle_fill_rounded,
            color: const Color(0xFF287A9B),
            actionLabel: 'تسجيل الاستجابة',
            onTap: () => onOpen(context, const AthleteResponseScreen()),
            secondaryLabel: 'متابعة التنفيذ',
            onSecondary: () => onOpen(context, const TrainingMonitoringScreen()),
          ),
          _StepCard(
            number: '6',
            title: 'مراجعة توصية الحمل',
            description: 'اطلع على التوصية وأسبابها، ثم سجل قرارك كمدرب. لا يغير النظام الحمل تلقائياً.',
            icon: Icons.monitor_heart_rounded,
            color: const Color(0xFFCF7A25),
            actionLabel: 'تحليل الحمل والتوصيات',
            onTap: () => onOpen(context, const TrainingLoadScreen()),
          ),
          _StepCard(
            number: '7',
            title: 'متابعة التطور وإصدار التقرير',
            description: 'قارن القياسات قبل البرنامج وبعده، ثم افتح تقارير المصارعين أو الفريق.',
            icon: Icons.insights_rounded,
            color: const Color(0xFF477A69),
            actionLabel: 'متابعة التطور',
            onTap: () => onOpen(context, const ProgressScreen()),
            secondaryLabel: 'تقارير PDF',
            onSecondary: () => onOpen(context, const ReportsScreen()),
          ),
          const SizedBox(height: 7),
          OutlinedButton.icon(
            onPressed: () => onOpen(context, const TeamReportsScreen()),
            icon: const Icon(Icons.summarize_rounded),
            label: const Text('تقارير الفرق'),
          ),
          const SizedBox(height: 13),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF4F7),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFD4E8EC)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lightbulb_outline_rounded, color: _teal),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'لن تحتاج إلى فهم تفاصيل المحرك الضبابي. ستظهر لك التوصية وسببها بلغة واضحة، ويمكنك فتح التفاصيل الفنية من الوضع المتقدم.',
                    style: TextStyle(
                      color: Color(0xFF315568),
                      fontSize: 12,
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

class _StepCard extends StatelessWidget {
  final String number;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final String actionLabel;
  final VoidCallback onTap;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const _StepCard({
    required this.number,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.actionLabel,
    required this.onTap,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE4EAF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  number,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Color(0xFF14243A),
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      description,
                      style: const TextStyle(
                        color: Color(0xFF718096),
                        fontSize: 11.5,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(icon, color: color, size: 22),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: color,
                    minimumSize: const Size(0, 43),
                  ),
                  child: Text(actionLabel, textAlign: TextAlign.center),
                ),
              ),
              if (secondaryLabel != null && onSecondary != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onSecondary,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 43),
                    ),
                    child: Text(
                      secondaryLabel!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
