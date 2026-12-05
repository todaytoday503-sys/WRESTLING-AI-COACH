import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/wrestling_load_dosage_engine.dart';

void main() {
  const ageGroup = 'ناشئين';

  Map<String, Object?> exercise(String category, String target) => {
        'category': category,
        'target_capacities': target,
      };

  group('WrestlingLoadDosageEngine section proposals', () {
    test('generates a low-intensity warm-up dose within its allocated time', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('إحماء', 'تهيئة حركية'),
        ageGroup: ageGroup,
        unitIntensity: 'مرتفعة',
        section: 'الإحماء',
        timeBudgetSeconds: 120,
      );

      expect(dose, isNotNull);
      expect(dose!['sets'], 1);
      expect(dose['work_seconds'], 60);
      expect(dose['rest_seconds'], 0);
      expect(dose['intensity'].toString(), contains('منخفضة'));
      expect(dose['total_seconds'], lessThanOrEqualTo(120));
      expect(dose['remaining_schedule_seconds'], 60);
      expect(dose['dose_basis'], 'rule_based_generated_proposal');
    });

    test('generates a very-low-intensity cool-down dose within its allocation', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('استشفاء ووقاية', 'استعادة'),
        ageGroup: ageGroup,
        unitIntensity: 'قصوى',
        section: 'التهدئة',
        timeBudgetSeconds: 90,
      );

      expect(dose, isNotNull);
      expect(dose!['sets'], 1);
      expect(dose['work_seconds'], 40);
      expect(dose['rest_seconds'], 0);
      expect(dose['intensity'].toString(), contains('منخفضة جدًا'));
      expect(dose['total_seconds'], lessThanOrEqualTo(90));
      expect(dose['remaining_schedule_seconds'], 50);
    });

    test('retains main-section load classification and stays within budget', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('قدرات بدنية خاصة', 'قوة عضلية'),
        ageGroup: ageGroup,
        unitIntensity: 'متوسطة',
        section: 'الجزء الرئيسي',
        timeBudgetSeconds: 150,
      );

      expect(dose, isNotNull);
      expect(dose!['sets'], greaterThan(0));
      expect(dose['work_seconds'], greaterThanOrEqualTo(8));
      expect(WrestlingLoadDosageEngine.totalSeconds(dose),
          lessThanOrEqualTo(150));
      expect(dose['dose_basis'], 'rule_based_generated_proposal');
    });

    test('returns no dose when the allocated time is infeasible', () {
      final dose = WrestlingLoadDosageEngine.generate(
        exercise: exercise('إحماء', 'تهيئة'),
        ageGroup: ageGroup,
        unitIntensity: 'متوسطة',
        section: 'الإحماء',
        timeBudgetSeconds: 19,
      );

      expect(dose, isNull);
    });
  });
}
