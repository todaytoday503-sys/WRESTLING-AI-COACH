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
