import 'package:flutter/material.dart';
import '../widgets/wac_brand_mark.dart';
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
import 'reference_library_screen.dart';
import 'knowledge_base_screen.dart';
import 'athlete_assessment_screen.dart';
import 'demo_data_screen.dart';
import 'demo_training_models_screen.dart';
import 'methodology_templates_screen.dart';
import 'training_capacity_catalog_screen.dart';
import 'test_catalog_screen.dart';
import 'test_capacity_mapping_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('WAC'),
          backgroundColor: Colors.white,
          actions: [
            IconButton(
              tooltip: 'تعليمات البرنامج',
              icon: const Icon(Icons.help_outline),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OnboardingScreen(
                    replay: true,
                    showInstructions: true,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    Color(0xFF14243A),
                    Color(0xFF1D4F91),
                    Color(0xFF0D9488),
                  ],
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2563EB).withValues(alpha: .13),
                    blurRadius: 22,
                    offset: const Offset(0, 9),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const WacBrandMark(size: 174),
                  const SizedBox(height: 4),
                  const Text(
                    'WRESTLING AI COACH',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'مرحباً بك في منصة المدرب الذكي',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'إدارة علمية لبيانات المصارعين وقياس تطور الأداء',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFFDCE8F8), height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _EnergyDot(color: Color(0xFFFF5147)),
                      SizedBox(width: 8),
                      Text('TRAIN  •  ANALYZE  •  IMPROVE',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.bold,
                          )),
                      SizedBox(width: 8),
                      _EnergyDot(color: Color(0xFF43E8FF)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Padding(
              padding: EdgeInsetsDirectional.only(start: 4, bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('أدوات المدرب', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFF14243A))),
                  SizedBox(height: 4),
                  Text('اختر القسم الذي تريد العمل عليه', style: TextStyle(fontSize: 12.5, color: Color(0xFF718096))),
                ],
              ),
            ),
            _Menu(
              icon: Icons.groups,
              title: 'إدارة المصارعين',
              sub: 'الملفات الشخصية وسجل الوزن والاختبارات',
              tap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const AthletesScreen())),
            ),
            _Menu(
              icon: Icons.group_work,
              title: 'إدارة الفرق',
              sub: 'إنشاء الفرق ومتابعتها',
              tap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const TeamsScreen())),
            ),
            _Menu(
              icon: Icons.science_outlined,
              title: 'النموذج التجريبي (10 مصارعين)',
              sub: 'بيانات افتراضية لتجربة الاختبارات والتقييمات والتقارير',
              tap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const DemoDataScreen())),
            ),
            _Menu(
              icon: Icons.menu_book_outlined,
              title: 'النماذج التطبيقية والتجريبية',
              sub: 'لاعب افتراضي وأهداف وبرنامج ووحدة وتوزيع زمني ومحاكاة الحمل وإعادة القياس',
              tap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => const DemoTrainingModelsScreen())),
            ),
            _Menu(icon: Icons.fact_check, title: 'ملف التقييم الشامل',
                sub: 'ملخص القياسات البدنية والمهارية لكل مصارع',
                tap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const AthleteAssessmentScreen()))),
            _Menu(icon: Icons.fitness_center, title: 'الاختبارات البدنية',
                sub: 'تسجيل نتائج الاختبارات',
                tap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const TestsScreen()))),
            _Menu(icon: Icons.playlist_add_check_circle, title: 'إدارة الاختبارات المخصصة',
                sub: 'إضافة وتعديل وأرشفة اختبارات جديدة',
                tap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const TestCatalogScreen()))),
            _Menu(icon: Icons.sports_martial_arts, title: 'تقييم المهارات الفنية',
                sub: 'تقييم مهارات الوقوف والأرضي والهجوم والدفاع حسب أسلوب المصارعة',
                tap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const SkillsScreen()))),
            _Menu(icon: Icons.calendar_month, title: 'البرامج والوحدات التدريبية',
                sub: 'إنشاء البرامج وتخطيط الوحدات ومتابعة التنفيذ',
                tap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const TrainingScreen()))),
            _Menu(icon: Icons.library_books, title: 'مكتبة التدريبات',
                sub: 'تنظيم التدريبات ومراجعتها قبل اعتمادها',
                tap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const ExerciseLibraryScreen()))),
            _Menu(icon: Icons.account_tree_outlined, title: 'نماذج المنهجية التدريبية',
                sub: 'إضافة ومراجعة واعتماد نماذج البرامج والوحدات والتوزيع الزمني',
                tap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const MethodologyTemplatesScreen()))),
            _Menu(icon: Icons.menu_book, title: 'المراجع العلمية',
                sub: 'إدارة المصادر العلمية والتحقق منها واعتمادها',
                tap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const ReferenceLibraryScreen()))),
            _Menu(icon: Icons.tune, title: 'إدارة عناصر التطوير',
                sub: 'إضافة وتعديل عناصر اللياقة والمهارات والخطط والقدرات الحركية',
                tap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const TrainingCapacityCatalogScreen()))),
            _Menu(icon: Icons.link, title: 'ربط الاختبارات بعناصر التطوير',
                sub: 'توثيق الصلة ومراجعتها بالمراجع العلمية قبل أي ترشيح آلي',
                tap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const TestCapacityMappingScreen()))),
            _Menu(icon: Icons.account_tree, title: 'قاعدة المعرفة التدريبية',
                sub: 'قواعد علمية مرتبطة بمراجع وصفحات معتمدة',
                tap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const KnowledgeBaseScreen()))),
            _Menu(icon: Icons.monitor_heart, title: 'متابعة الحمل التدريبي',
                sub: 'تسجيل RPE وحساب الحمل الداخلي لكل مصارع',
                tap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const TrainingLoadScreen()))),
            _Menu(icon: Icons.health_and_safety_outlined, title: 'استجابة المصارع والاستشفاء',
                sub: 'تسجيل التعب والاستعداد والنوم والألم قبل الوحدة وبعدها',
                tap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const AthleteResponseScreen()))),
            _Menu(icon: Icons.analytics_outlined, title: 'تحليل الحمل والاستجابة',
                sub: 'تحليل وصفي للحمل والاستجابة والبيانات والمراجع مع دعم قرار المدرب',
                tap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const TrainingMonitoringScreen()))),
            _Menu(icon: Icons.show_chart, title: 'متابعة تطور المصارع',
                sub: 'مقارنة أحدث القياسات بالقياسات السابقة',
                tap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ProgressScreen()))),
            _Menu(icon: Icons.picture_as_pdf, title: 'التقارير PDF',
                sub: 'تقرير المصارع وسجل الوزن والاختبارات',
                tap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ReportsScreen()))),
            _Menu(icon: Icons.summarize, title: 'تقارير الفرق PDF',
                sub: 'ملخص المصارعين والاختبارات والمهارات لكل فريق',
                tap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const TeamReportsScreen()))),
            _Menu(icon: Icons.backup_outlined, title: 'النسخ الاحتياطي والاستعادة',
                sub: 'تصدير بيانات التطبيق واستعادتها',
                tap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const BackupScreen()))),
            const _Menu(icon: Icons.video_camera_back,
                title: 'تحليل الفيديو بالذكاء الاصطناعي',
                sub: 'مرحلة لاحقة', locked: true),
            const SizedBox(height: 18),
            const Text('WAC  •  Wrestling AI Coach',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF8290A3), fontWeight: FontWeight.w600, letterSpacing: .3)),
          ],
        ),
      );
}

class _EnergyDot extends StatelessWidget {
  final Color color;
  const _EnergyDot({required this.color});
  @override
  Widget build(BuildContext context) => Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: color.withValues(alpha: .75), blurRadius: 8)],
        ),
      );
}

class _Menu extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final VoidCallback? tap;
  final bool locked;
  const _Menu({
    required this.icon,
    required this.title,
    required this.sub,
    this.tap,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(13, 12, 12, 12),
            child: Row(
              textDirection: Directionality.of(context),
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: locked ? const Color(0xFFF1F4F8) : const Color(0xFFEAF1FF),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    size: 23,
                    color: locked ? const Color(0xFF8A96A8) : const Color(0xFF2563EB),
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.3,
                          fontWeight: FontWeight.w800,
                          color: locked ? const Color(0xFF718096) : const Color(0xFF14243A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        sub,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: Color(0xFF718096),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  locked ? Icons.lock_outline_rounded : Icons.chevron_left_rounded,
                  size: 21,
                  color: locked ? const Color(0xFF9AA5B4) : const Color(0xFF2563EB),
                ),
              ],
            ),
          ),
        ),
      );
}
