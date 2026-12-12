import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/wrestling_load_dosage_engine.dart';

void main() {
  const ageGroup = 'ناشئين';

  Map<String, Object?> exercise(String category, String target) => {
        'category': category,
        'target_capacities': target,
      };

  group('WrestlingLoadDosageEngine exact section-time accounting', () {
    test('warm-up dose exactly consumes allocation and counts inter-set rest', () {
      const budget = 300;
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('إحماء', 'تهيئة حركية'),
        ageGroup: ageGroup,
        unitIntensity: 'مرتفعة',
        section: 'الإحماء',
        timeBudgetSeconds: budget,
      );

      expect(dose, isNotNull);
      expect(dose!['intensity'].toString(), contains('منخفضة'));
      expect(dose['rest_between_reps_seconds'], 0);
      expect(dose['total_seconds'], budget);
      expect(dose['remaining_schedule_seconds'], 0);
      expect(WrestlingLoadDosageEngine.totalSeconds(dose), budget);
      if ((dose['sets'] as int) > 1) {
        expect(dose['rest_between_sets_seconds'], greaterThan(0));
      }
    });

    test('cool-down dose exactly consumes its allocation as low-intensity recovery', () {
      const budget = 300;
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('استشفاء ووقاية', 'استعادة'),
        ageGroup: ageGroup,
        unitIntensity: 'قصوى',
        section: 'التهدئة',
        timeBudgetSeconds: budget,
      );

      expect(dose, isNotNull);
      expect(dose!['sets'], 1);
      expect(dose['rest_seconds'], 0);
      expect(dose['intensity'].toString(), contains('منخفضة جدًا'));
      expect(dose['total_seconds'], budget);
      expect(WrestlingLoadDosageEngine.totalSeconds(dose), budget);
    });

    test('main-section dose exactly consumes work plus inter-set rest', () {
      const budget = 150;
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('قدرات بدنية خاصة', 'قوة عضلية'),
        ageGroup: ageGroup,
        unitIntensity: 'متوسطة',
        section: 'الجزء الرئيسي',
        timeBudgetSeconds: budget,
      );

      expect(dose, isNotNull);
      expect(dose!['sets'], greaterThan(0));
      expect(dose['work_seconds'], greaterThanOrEqualTo(8));
      expect(dose['total_seconds'], budget);
      expect(WrestlingLoadDosageEngine.totalSeconds(dose), budget);
      expect(dose['remaining_schedule_seconds'], 0);
      expect(dose['dose_evidence_class'], 'experimental_proposed');
      expect(dose['dose_has_direct_source_protocol'], isFalse);
      expect(dose['dose_label'].toString(), contains('تجريبية'));
      expect(dose['experience_context_note'], 'بيانات الخبرة التدريبية غير متاحة.');
    });

    test('coach-selected methods change the main-section structure and preserve exact time', () {
      const budget = 120;
      Map<String, Object?>? generate(String method) =>
          WrestlingLoadDosageEngine.generate(
            exercise: exercise('قدرات بدنية خاصة', 'تحمل خاص'),
            ageGroup: ageGroup,
            unitIntensity: 'متوسطة',
            trainingMethod: method,
            timeBudgetSeconds: budget,
          );

      final continuous = generate('مستمر');
      final interval = generate('فتري منخفض الشدة');
      final repetition = generate('تكراري');

      expect(continuous, isNotNull);
      expect(interval, isNotNull);
      expect(repetition, isNotNull);
      expect(continuous!['sets'], 1);
      expect(continuous['rest_between_sets_seconds'], 0);
      expect(interval!['sets'], greaterThanOrEqualTo(2));
      expect(repetition!['sets'], greaterThanOrEqualTo(2));
      expect(continuous['training_method'], 'مستمر');
      expect(interval['training_method'], 'فتري منخفض الشدة');
      expect(repetition['training_method'], 'تكراري');
      for (final dose in [continuous, interval, repetition]) {
        expect(WrestlingLoadDosageEngine.totalSeconds(dose), budget);
        expect(dose['remaining_schedule_seconds'], 0);
      }
      expect(
        repetition['rest_between_sets_seconds'],
        greaterThan(interval['rest_between_sets_seconds'] as int),
      );
    });

    test('selected main method does not change warm-up or cool-down rules', () {
      final warmup = WrestlingLoadDosageEngine.generate(
        exercise: exercise('إحماء', 'تهيئة حركية'),
        ageGroup: ageGroup,
        unitIntensity: 'مرتفعة',
        section: 'الإحماء',
        trainingMethod: 'تكراري',
        timeBudgetSeconds: 300,
      );
      final cooldown = WrestlingLoadDosageEngine.generate(
        exercise: exercise('استشفاء ووقاية', 'استعادة'),
        ageGroup: ageGroup,
        unitIntensity: 'مرتفعة',
        section: 'التهدئة',
        trainingMethod: 'فتري مرتفع الشدة',
        timeBudgetSeconds: 300,
      );
      expect(warmup, isNotNull);
      expect(cooldown, isNotNull);
      expect(warmup!['training_method'], 'إحماء تدريجي');
      expect(cooldown!['training_method'], 'تهدئة واستشفاء');
      expect(warmup['intensity'].toString(), contains('منخفضة'));
      expect(cooldown['intensity'].toString(), contains('منخفضة جدًا'));
    });

    test('coach-recorded exercise intensity takes precedence over unit target', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: {
          ...exercise('قدرات بدنية خاصة', 'قوة عضلية'),
          'recommended_intensity': 'متوسطة',
        },
        ageGroup: ageGroup,
        unitIntensity: 'أقل من الأقصى',
        section: 'الجزء الرئيسي',
        trainingMethod: 'مستمر',
        trainingLevel: 'متقدم',
        timeBudgetSeconds: 120,
      );
      expect(dose, isNotNull);
      expect(dose!['intensity'].toString(), contains('50–أقل من 75%'));
      expect(dose['dose_intensity_source'], 'library_recorded_intensity');
    });

    test('skill and tactical intensity labels remain qualitative, not percentage bands', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('مهارات فنية', 'تنفيذ مهارة هجومية'),
        ageGroup: ageGroup,
        unitIntensity: 'متوسطة',
        section: 'الجزء الرئيسي',
        trainingMethod: 'مواقف مقيدة',
        timeBudgetSeconds: 120,
      );
      expect(dose, isNotNull);
      expect(dose!['intensity'].toString(), contains('نوعيًا'));
      expect(dose['intensity'].toString(), contains('لا يُحوّل إلى نسبة مئوية'));
      expect(dose['intensity'].toString(), isNot(contains('%')));
    });

    test('library maximum intensity cannot bypass the unit maximum-load gate', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: {
          ...exercise('قدرات بدنية خاصة', 'قوة عضلية'),
          'recommended_intensity': 'قصوى',
        },
        ageGroup: ageGroup,
        unitIntensity: 'متوسط',
        section: 'الجزء الرئيسي',
        trainingMethod: 'مستمر',
        trainingLevel: 'متقدم',
        timeBudgetSeconds: 120,
      );
      expect(dose, isNotNull);
      expect(dose!['intensity'].toString(), contains('50–أقل من 75%'));
      expect(dose['dose_intensity_source'], 'unit_target_fallback');
      expect(dose['dose_intensity_source_note'].toString(), contains('لا يسمح بالحمل الأقصى'));
    });

    test('maximum library intensity adjusted for non-advanced level is not treated as independent', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: {
          ...exercise('قدرات بدنية خاصة', 'قوة عضلية'),
          'recommended_intensity': 'قصوى',
        },
        ageGroup: ageGroup,
        unitIntensity: 'أقصى',
        section: 'الجزء الرئيسي',
        trainingMethod: 'مستمر',
        trainingLevel: 'متوسط',
        timeBudgetSeconds: 120,
      );
      expect(dose, isNotNull);
      expect(dose!['intensity'].toString(), contains('بدلًا من الأقصى'));
      expect(dose['dose_intensity_source'], 'eligibility_adjusted_library_intensity');
      expect(dose['dose_intensity_source_note'].toString(), contains('قيد أهلية'));
    });

    test('technical-skill intensity stays qualitative rather than using physical percentage bands', () {
      final advanced = WrestlingLoadDosageEngine.generate(
        exercise: exercise('مهارات فنية', 'تنفيذ مهارة'),
        ageGroup: ageGroup,
        unitIntensity: 'أقصى',
        section: 'الجزء الرئيسي',
        trainingMethod: 'مستمر',
        trainingLevel: 'متقدم',
        timeBudgetSeconds: 120,
      );
      final intermediate = WrestlingLoadDosageEngine.generate(
        exercise: exercise('مهارات فنية', 'تنفيذ مهارة'),
        ageGroup: ageGroup,
        unitIntensity: 'أقصى',
        section: 'الجزء الرئيسي',
        trainingMethod: 'مستمر',
        trainingLevel: 'متوسط',
        timeBudgetSeconds: 120,
      );
      expect(advanced, isNotNull);
      expect(intermediate, isNotNull);
      expect(advanced!['intensity'].toString(), contains('نوعيًا'));
      expect(intermediate!['intensity'].toString(), contains('نوعيًا'));
      expect(advanced['intensity'].toString(), isNot(contains('%')));
      expect(intermediate['intensity'].toString(), isNot(contains('%')));
    });

    test('active recovery uses a single set and exact time allocation', () {
      const budget = 120;
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('مهارات فنية', 'مراجعة فنية'),
        ageGroup: ageGroup,
        unitIntensity: 'راحة إيجابية',
        section: 'الجزء الرئيسي',
        trainingMethod: 'فتري مرتفع الشدة',
        timeBudgetSeconds: budget,
      );
      expect(dose, isNotNull);
      expect(dose!['sets'], 1);
      expect(dose['intensity'].toString(), contains('جهد استشفائي منخفض جدًا مقترح نوعيًا'));
      expect(WrestlingLoadDosageEngine.totalSeconds(dose), budget);
    });

    test('light grade uses reduced sets and preserves exact time allocation', () {
      const budget = 120;
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('مهارات فنية', 'مراجعة فنية'),
        ageGroup: ageGroup,
        unitIntensity: 'خفيف',
        section: 'الجزء الرئيسي',
        trainingMethod: 'فتري مرتفع الشدة',
        timeBudgetSeconds: budget,
      );
      expect(dose, isNotNull);
      expect(dose!['sets'], 2);
      expect(dose['intensity'].toString(), contains('جهد تنفيذ منخفض مقترح نوعيًا'));
      expect(WrestlingLoadDosageEngine.totalSeconds(dose), budget);
    });


    test('youth resistance proposal adapts repetitions to age and training experience', () {
      final noviceTeen = WrestlingLoadDosageEngine.generate(
        exercise: exercise('قدرات بدنية عامة', 'قوة عضلية'),
        ageGroup: 'ناشئين',
        unitIntensity: 'متوسطة',
        section: 'الجزء الرئيسي',
        trainingMethod: 'فتري منخفض الشدة',
        trainingLevel: 'مبتدئ',
        timeBudgetSeconds: 240,
      );
      final experiencedTeen = WrestlingLoadDosageEngine.generate(
        exercise: exercise('قدرات بدنية عامة', 'قوة عضلية'),
        ageGroup: 'ناشئين',
        unitIntensity: 'متوسطة',
        section: 'الجزء الرئيسي',
        trainingMethod: 'فتري منخفض الشدة',
        trainingLevel: 'متقدم',
        averageExperienceYears: 4,
        timeBudgetSeconds: 240,
      );
      expect(noviceTeen, isNotNull);
      expect(experiencedTeen, isNotNull);
      expect(noviceTeen!['sets'], lessThanOrEqualTo(2));
      expect(experiencedTeen!['sets'], greaterThan(noviceTeen['sets'] as int));
      expect(noviceTeen['age_group_context'], 'ناشئين');
      expect(noviceTeen['dose_age_adjustment_note'].toString(), contains('مبتدئة'));
      expect(WrestlingLoadDosageEngine.totalSeconds(noviceTeen), 240);
      expect(WrestlingLoadDosageEngine.totalSeconds(experiencedTeen), 240);
      expect(noviceTeen['dose_evidence_class'], 'experimental_proposed');
      expect(experiencedTeen['dose_evidence_class'], 'experimental_proposed');
    });

    test('buds resistance proposal stays within conservative set cap and exposes its age context', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('قدرات بدنية عامة', 'قوة عضلية'),
        ageGroup: 'براعم',
        unitIntensity: 'متوسطة',
        section: 'الجزء الرئيسي',
        trainingMethod: 'فتري منخفض الشدة',
        trainingLevel: 'متقدم',
        averageExperienceYears: 3,
        timeBudgetSeconds: 240,
      );
      expect(dose, isNotNull);
      expect(dose!['sets'], lessThanOrEqualTo(2));
      expect(dose['age_group_context'], 'براعم');
      expect(dose['dose_age_adjustment_note'].toString(), contains('1–2'));
      expect(dose['dose_evidence_class'], 'experimental_proposed');
      expect(WrestlingLoadDosageEngine.totalSeconds(dose), 240);
    });

    test('technical skill dose tracks practice exposure without inventing repetitions', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('مهارات فنية', 'تنفيذ مهارة هجومية'),
        ageGroup: ageGroup,
        unitIntensity: 'متوسطة',
        section: 'الجزء الرئيسي',
        trainingMethod: 'مواقف مقيدة',
        timeBudgetSeconds: 120,
      );
      expect(dose, isNotNull);
      expect(dose!['dose_model'], 'technical_skill');
      expect(dose['reps_count'], isNull);
      expect(dose['task_attempts_planned'], isNull);
      expect(dose['task_successful_attempts'], isNull);
      expect(dose['task_quality_criteria'], isNull);
      expect(dose['task_partner_resistance'], isNull);
      expect(dose['task_variability'], isNull);
      expect(dose['reps'].toString(), contains('لا يُفترض عدد محاولات مسبق'));
      expect(dose['task_dose_note'].toString(), contains('جودة التنفيذ'));
      expect(WrestlingLoadDosageEngine.totalSeconds(dose), 120);
    });

    test('tactical scenarios measure decision opportunities rather than physical repetitions', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('تدريبات تكتيكية', 'اتخاذ القرار الخططي'),
        ageGroup: ageGroup,
        unitIntensity: 'متوسطة',
        section: 'الجزء الرئيسي',
        trainingMethod: 'مواقف مقيدة',
        timeBudgetSeconds: 120,
      );
      expect(dose, isNotNull);
      expect(dose!['dose_model'], 'tactical_scenario');
      expect(dose['reps_count'], isNull);
      expect(dose['task_decision_opportunities'], isNull);
      expect(dose['task_appropriate_decisions'], isNull);
      expect(dose['task_constraints'], isNull);
      expect(dose['task_feedback_frequency'], isNull);
      expect(dose['task_dose_note'].toString(), contains('فرص اتخاذ القرار'));
      expect(WrestlingLoadDosageEngine.totalSeconds(dose), 120);
    });

    test('competitive technical tasks are identified as live-wrestling exposure', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('مهارات فنية', 'تنفيذ مهارة هجومية'),
        ageGroup: ageGroup,
        unitIntensity: 'متوسطة',
        section: 'الجزء الرئيسي',
        trainingMethod: 'تنافسي',
        timeBudgetSeconds: 120,
      );
      expect(dose, isNotNull);
      expect(dose!['dose_model'], 'live_wrestling');
      expect(dose['reps_count'], isNull);
      expect(dose['task_dose_note'].toString(), contains('زمنها والراحة'));
      expect(dose['live_bout_duration_seconds'], isNull);
      expect(dose['live_bout_count'], isNull);
      expect(dose['live_bout_recovery_seconds'], isNull);
      expect(WrestlingLoadDosageEngine.totalSeconds(dose), 120);
    });

    test('functional wrestling stance tasks use their recorded technical focus', () {
      final task = exercise('تدريبات وظيفية', 'الوقفة والتحرك المصارعي')
        ..['technical_focus'] = 'الوقفة والتحرك المصارعي';
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: task,
        ageGroup: ageGroup,
        unitIntensity: 'متوسطة',
        section: 'الجزء الرئيسي',
        trainingMethod: 'مواقف مقيدة',
        timeBudgetSeconds: 120,
      );
      expect(dose, isNotNull);
      expect(dose!['dose_model'], 'technical_skill');
      expect(dose['reps_count'], isNull);
      expect(WrestlingLoadDosageEngine.totalSeconds(dose), 120);
    });

    test('functional distance and reaction tasks use a tactical scenario model', () {
      final task = exercise('تدريبات وظيفية', 'سرعة الاستجابة الحركية')
        ..['technical_focus'] = 'سرعة الاستجابة الحركية';
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: task,
        ageGroup: ageGroup,
        unitIntensity: 'متوسطة',
        section: 'الجزء الرئيسي',
        trainingMethod: 'مواقف مقيدة',
        timeBudgetSeconds: 120,
      );
      expect(dose, isNotNull);
      expect(dose!['dose_model'], 'tactical_scenario');
      expect(dose['task_decision_opportunities'], isNull);
      expect(WrestlingLoadDosageEngine.totalSeconds(dose), 120);
    });

    test('physical conditioning dose is not mislabeled as a technical or tactical task', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('قدرات بدنية عامة', 'قوة عضلية'),
        ageGroup: ageGroup,
        unitIntensity: 'متوسطة',
        section: 'الجزء الرئيسي',
        trainingMethod: 'فتري منخفض الشدة',
        timeBudgetSeconds: 240,
      );
      expect(dose, isNotNull);
      expect(dose!['dose_model'], isNull);
      expect(dose['task_attempts_planned'], isNull);
      expect(dose['live_bout_count'], isNull);
      expect(WrestlingLoadDosageEngine.totalSeconds(dose), 240);
    });

    test('inter-set rest is counted as sets minus one', () {
      final dose = <String, Object?>{
        'sets': 3,
        'work_seconds': 80,
        'rest_between_sets_seconds': 60,
      };
      expect(WrestlingLoadDosageEngine.totalSeconds(dose), 360);
    });

    test('returns no dose when the allocated time cannot form a valid work bout', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('إحماء', 'تهيئة'),
        ageGroup: ageGroup,
        unitIntensity: 'متوسطة',
        section: 'الإحماء',
        timeBudgetSeconds: 7,
      );
      expect(dose, isNull);
    });
  });
}
