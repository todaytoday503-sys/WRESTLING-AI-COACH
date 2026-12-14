import 'package:flutter/material.dart';
import 'athletes_screen.dart';
import 'onboarding_screen.dart';
import 'tests_screen.dart';
import 'teams_screen.dart';
import 'reports_screen.dart';
import 'team_reports_screen.dart';
import 'backup_screen.dart';
import 'skills_screen.dart';
import 'progress_screen.dart';
import 'training_screen.dart';
import 'training_load_screen.dart';
import 'athlete_response_screen.dart';
import 'training_monitoring_screen.dart';
import 'exercise_library_screen.dart';
import 'exercise_population_review_screen.dart';
import 'reference_library_screen.dart';
import 'knowledge_base_screen.dart';
import 'athlete_assessment_screen.dart';
import 'demo_data_screen.dart';
import 'demo_training_models_screen.dart';
import 'methodology_templates_screen.dart';
import 'training_capacity_catalog_screen.dart';
import 'test_catalog_screen.dart';
import 'test_capacity_mapping_screen.dart';
import 'test_exercise_suggestions_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF081A35);
    const blue = Color(0xFF1677D2);
    const muted = Color(0xFF718096);
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FB),
      appBar: AppBar(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 20,
        title: const Row(children: [
          Icon(Icons.auto_awesome, color: Color(0xFFFFC247), size: 21),
          SizedBox(width: 9),
          Text('WAC HYBRID', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .6)),
        ]),
        actions: [
          IconButton(
            tooltip: 'تعليمات البرنامج',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => _open(context, const OnboardingScreen(replay: true, showInstructions: true)),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topRight, end: Alignment.bottomLeft,
                colors: [navy, Color(0xFF123F72), Color(0xFF126B80)],
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: navy.withValues(alpha: .18), blurRadius: 22, offset: const Offset(0, 10))],
            ),
            child: Row(
              children: [
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text('منصة المدرب الذكي', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
                    SizedBox(height: 7),
                    Text('إدارة المصارعين • التحليل • التخطيط • متابعة الحمل', style: TextStyle(color: Color(0xFFD8E8FA), fontSize: 12, height: 1.6)),
                    SizedBox(height: 13),
                    Row(children: [
                      _StatusChip(label: 'EXPERT SYSTEM', color: Color(0xFF42D6C4)),
                      SizedBox(width: 7),
                      _StatusChip(label: 'HYBRID', color: Color(0xFFFFC247)),
                    ]),
                  ],
                )),
                const SizedBox(width: 8),
                Container(
                  width: 88, height: 88,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: .10),
                    border: Border.all(color: const Color(0xFFFFC247), width: 1.5),
                  ),
                  child: const Stack(alignment: Alignment.center, children: [
                    Icon(Icons.psychology_alt_rounded, color: Color(0xFF65D8FF), size: 54),
                    Positioned(bottom: 7, child: Icon(Icons.sports_mma_rounded, color: Color(0xFFFFC247), size: 25)),
                  ]),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const _SectionHeading(title: 'الوصول السريع', subtitle: 'المهام الأساسية للمدرب'),
          const SizedBox(height: 11),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.52,
            children: [
              _QuickCard(icon: Icons.groups_rounded, title: 'المصارعون', subtitle: 'الملفات وسجل الوزن', color: const Color(0xFF1677D2), onTap: () => _open(context, const AthletesScreen())),
              _QuickCard(icon: Icons.calendar_month_rounded, title: 'التدريب', subtitle: 'البرامج والوحدات', color: const Color(0xFF0D9488), onTap: () => _open(context, const TrainingScreen())),
              _QuickCard(icon: Icons.fact_check_rounded, title: 'التقييم الشامل', subtitle: 'القياسات والمهارات', color: const Color(0xFF7656C8), onTap: () => _open(context, const AthleteAssessmentScreen())),
              _QuickCard(icon: Icons.monitor_heart_rounded, title: 'الحمل والاستجابة', subtitle: 'RPE والتعب والاستشفاء', color: const Color(0xFFE18A28), onTap: () => _open(context, const TrainingMonitoringScreen())),
            ],
          ),
          const SizedBox(height: 23),
          const _SectionHeading(title: 'مركز العمل', subtitle: 'الأقسام مرتبة حسب مراحل عمل المدرب'),
          const SizedBox(height: 10),
          _FeatureGroup(
            icon: Icons.people_alt_rounded, color: const Color(0xFF1677D2),
            title: 'إدارة الفريق والمصارعين',
            subtitle: 'الملفات الشخصية والفرق والبيانات التجريبية',
            items: [
              _NavItem('إدارة المصارعين', 'إضافة وتحديث ملفات المصارعين', Icons.groups, () => _open(context, const AthletesScreen())),
              _NavItem('إدارة الفرق', 'إنشاء الفرق ومتابعتها', Icons.group_work, () => _open(context, const TeamsScreen())),
              _NavItem('النموذج التجريبي – 10 مصارعين', 'بيانات افتراضية للتجربة', Icons.science_outlined, () => _open(context, const DemoDataScreen())),
            ],
          ),
          _FeatureGroup(
            icon: Icons.assessment_rounded, color: const Color(0xFF7656C8),
            title: 'الاختبارات والتقييم',
            subtitle: 'القياسات البدنية والمهارية وتحديد عناصر التطوير',
            items: [
              _NavItem('ملف التقييم الشامل', 'ملخص القياسات لكل مصارع', Icons.fact_check, () => _open(context, const AthleteAssessmentScreen())),
              _NavItem('الاختبارات البدنية', 'تسجيل نتائج الاختبارات', Icons.fitness_center, () => _open(context, const TestsScreen())),
              _NavItem('إدارة الاختبارات المخصصة', 'إضافة وتعديل وأرشفة الاختبارات', Icons.playlist_add_check_circle, () => _open(context, const TestCatalogScreen())),
              _NavItem('تقييم المهارات الفنية', 'تقييم الهجوم والدفاع والمهارات', Icons.sports_martial_arts, () => _open(context, const SkillsScreen())),
              _NavItem('إدارة عناصر التطوير', 'عناصر اللياقة والمهارات والقدرات', Icons.tune, () => _open(context, const TrainingCapacityCatalogScreen())),
              _NavItem('ربط الاختبارات بعناصر التطوير', 'توثيق الصلات العلمية', Icons.hub, () => _open(context, const TestCapacityMappingScreen())),
              _NavItem('اقتراحات التدريبات من الاختبارات', 'مراجعة الارتباطات المقترحة قبل استخدامها', Icons.fact_check_outlined, () => _open(context, const TestExerciseSuggestionsScreen())),
            ],
          ),
          _FeatureGroup(
            icon: Icons.model_training_rounded, color: const Color(0xFF0D9488),
            title: 'التخطيط والتنفيذ التدريبي',
            subtitle: 'بناء البرنامج والوحدات وإدارة مكتبة التدريبات',
            items: [
              _NavItem('البرامج والوحدات التدريبية', 'إنشاء البرامج وتخطيط الوحدات', Icons.calendar_month, () => _open(context, const TrainingScreen())),
              _NavItem('مكتبة التدريبات', 'تنظيم التدريبات ومراجعتها', Icons.library_books, () => _open(context, const ExerciseLibraryScreen())),
              _NavItem('مراجعة الملاءمة العمرية', 'مراجعة علمية ثم اعتماد المدرب لكل فئة', Icons.fact_check_outlined, () => _open(context, const ExercisePopulationReviewScreen())),
              _NavItem('النماذج التطبيقية والتجريبية', 'محاكاة برنامج ووحدة وتوزيع زمني', Icons.science, () => _open(context, const DemoTrainingModelsScreen())),
              _NavItem('نماذج المنهجية التدريبية', 'إدارة واعتماد نماذج البرامج والوحدات', Icons.account_tree, () => _open(context, const MethodologyTemplatesScreen())),
            ],
          ),
          _FeatureGroup(
            icon: Icons.psychology_alt_rounded, color: const Color(0xFFE18A28),
            title: 'النظام الخبير ومتابعة الحمل',
            subtitle: 'المراجع والقواعد وتقييم استجابة المصارع',
            items: [
              _NavItem('قاعدة المعرفة التدريبية', 'قواعد علمية مرتبطة بالمراجع', Icons.account_tree_outlined, () => _open(context, const KnowledgeBaseScreen())),
              _NavItem('المراجع العلمية', 'إدارة المصادر العلمية والتحقق منها', Icons.menu_book, () => _open(context, const ReferenceLibraryScreen())),
              _NavItem('تحليل الحمل والتوصيات', 'التوصيات الضبابية وسجل قرارات المدرب', Icons.monitor_heart, () => _open(context, const TrainingLoadScreen())),
              _NavItem('استجابة المصارع والاستشفاء', 'التعب والاستعداد والنوم والألم', Icons.health_and_safety_outlined, () => _open(context, const AthleteResponseScreen())),
              _NavItem('تحليل الحمل والاستجابة', 'قراءة البيانات ودعم قرار المدرب', Icons.analytics_outlined, () => _open(context, const TrainingMonitoringScreen())),
            ],
          ),
          _FeatureGroup(
            icon: Icons.insights_rounded, color: const Color(0xFF287A9B),
            title: 'النتائج والتقارير',
            subtitle: 'متابعة التطور واستخراج التقارير',
            items: [
              _NavItem('متابعة تطور المصارع', 'مقارنة القياسات عبر الزمن', Icons.show_chart, () => _open(context, const ProgressScreen())),
              _NavItem('تقارير المصارعين PDF', 'تقارير القياسات والاختبارات', Icons.picture_as_pdf, () => _open(context, const ReportsScreen())),
              _NavItem('تقارير الفرق PDF', 'ملخص بيانات الفريق', Icons.summarize, () => _open(context, const TeamReportsScreen())),
              _NavItem('النسخ الاحتياطي والاستعادة', 'تصدير بيانات التطبيق واستعادتها', Icons.backup_outlined, () => _open(context, const BackupScreen())),
            ],
          ),
          Container(
            margin: const EdgeInsets.only(top: 13),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE4EAF2))),
            child: const Row(children: [
              Icon(Icons.video_camera_back_outlined, color: muted),
              SizedBox(width: 11),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('تحليل الفيديو بالذكاء الاصطناعي', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF526174))),
                SizedBox(height: 3),
                Text('ميزة مخططة لمرحلة تطوير لاحقة', style: TextStyle(fontSize: 11.5, color: muted)),
              ])),
              Icon(Icons.lock_outline, color: Color(0xFF9AA5B4), size: 19),
            ]),
          ),
          const SizedBox(height: 18),
          const Text('WAC HYBRID  •  TRAIN  •  ANALYZE  •  IMPROVE', textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF8290A3), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: .7)),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label; final Color color;
  const _StatusChip({required this.label, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(20), border: Border.all(color: color.withValues(alpha: .65))),
    child: Text(label, style: TextStyle(color: color, fontSize: 8.5, fontWeight: FontWeight.w900, letterSpacing: .5)),
  );
}

class _SectionHeading extends StatelessWidget {
  final String title, subtitle;
  const _SectionHeading({required this.title, required this.subtitle});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF10233F))),
    const SizedBox(height: 3),
    Text(subtitle, style: const TextStyle(fontSize: 11.5, color: Color(0xFF718096))),
  ]);
}

class _QuickCard extends StatelessWidget {
  final IconData icon; final String title, subtitle; final Color color; final VoidCallback onTap;
  const _QuickCard({required this.icon, required this.title, required this.subtitle, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white, borderRadius: BorderRadius.circular(19),
    child: InkWell(
      borderRadius: BorderRadius.circular(19), onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(19), border: Border.all(color: const Color(0xFFE5EAF2))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Container(width: 37, height: 37, decoration: BoxDecoration(color: color.withValues(alpha: .11), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 21)),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF14243A))),
            const SizedBox(height: 3),
            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: Color(0xFF718096))),
          ]),
        ]),
      ),
    ),
  );
}

class _NavItem {
  final String title, subtitle; final IconData icon; final VoidCallback onTap;
  const _NavItem(this.title, this.subtitle, this.icon, this.onTap);
}

class _FeatureGroup extends StatelessWidget {
  final IconData icon; final Color color; final String title, subtitle; final List<_NavItem> items;
  const _FeatureGroup({required this.icon, required this.color, required this.title, required this.subtitle, required this.items});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE4EAF2))),
    child: Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsetsDirectional.fromSTEB(14, 4, 12, 4),
        childrenPadding: const EdgeInsetsDirectional.fromSTEB(10, 0, 10, 9),
        leading: Container(width: 43, height: 43, decoration: BoxDecoration(color: color.withValues(alpha: .11), borderRadius: BorderRadius.circular(13)), child: Icon(icon, color: color)),
        title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF14243A))),
        subtitle: Padding(padding: const EdgeInsets.only(top: 3), child: Text(subtitle, style: const TextStyle(fontSize: 10.5, color: Color(0xFF718096)))),
        children: items.map((item) => ListTile(
          dense: true, visualDensity: const VisualDensity(vertical: -1),
          contentPadding: const EdgeInsetsDirectional.only(start: 8, end: 5),
          leading: Icon(item.icon, size: 20, color: color),
          title: Text(item.title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF25364D))),
          subtitle: Text(item.subtitle, style: const TextStyle(fontSize: 10.5, color: Color(0xFF8491A3))),
          trailing: const Icon(Icons.chevron_left_rounded, size: 19, color: Color(0xFF8290A3)),
          onTap: item.onTap,
        )).toList(),
      ),
    ),
  );
}
