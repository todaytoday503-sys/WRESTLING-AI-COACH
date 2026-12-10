import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_unit_load_compatibility.dart';

void main() {
  group('TrainingUnitLoadCompatibility', () {
    test('recognizes matching recorded physical-exercise intensity bands', () {
      final result = TrainingUnitLoadCompatibility.assess(
        targetIntensity: 'أقل من الأقصى',
        exercises: const [
          {'id': 1, 'exercise_name': 'هجوم الرجلين', 'category': 'قدرات بدنية خاصة'},
          {'id': 2, 'exercise_name': 'الدفاع من المسك', 'category': 'قدرات بدنية عامة'},
        ],
        doses: const {
          1: {'sets': 2, 'work_seconds': 30, 'intensity': 'أقل من الأقصى مقترح (75–90%)', 'dose_intensity_source': 'library_recorded_intensity'},
          2: {'sets': 2, 'work_seconds': 30, 'intensity': 'أقل من الأقصى مقترح (75–90%)', 'dose_intensity_source': 'library_recorded_intensity'},
        },
      );
      expect(result['matched_exercises'], 2);
      expect(result['mismatched_exercises'], 0);
      expect(result['status'],
          'تطابق تصنيفي في شدات تدريبات المكون البدني مع المستهدف؛ لا يمثل قياسًا لشدة الوحدة');
      expect(result['derived_unit_intensity'], isNull);
      expect(result['requires_coach_review'], false);
    });

    test('flags a dose downgraded by eligibility rules', () {
      final result = TrainingUnitLoadCompatibility.assess(
        targetIntensity: 'أقصى',
        exercises: const [
          {'id': 1, 'exercise_name': 'تدريب قوة مصارعة', 'category': 'قدرات بدنية خاصة'},
        ],
        doses: const {
          1: {
            'intensity': 'أقل من الأقصى مقترح (75–90%)',
            'sets': 2,
            'work_seconds': 30,
            'dose_intensity_source': 'library_recorded_intensity',
          },
        },
      );
      expect(result['mismatched_exercises'], 1);
      expect(result['requires_coach_review'], true);
      expect(result['status'],
          'تحتاج مراجعة — توجد تدريبات بدنية لا تطابق تصنيف الشدة المستهدف');
    });

    test('does not report compatibility when all doses inherit the unit target', () {
      final result = TrainingUnitLoadCompatibility.assess(
        targetIntensity: 'متوسط',
        exercises: const [
          {'id': 3, 'exercise_name': 'تدريب بدني', 'category': 'قدرات بدنية خاصة'},
        ],
        doses: const {
          3: {
            'intensity': 'متوسط مقترح (50–أقل من 75%)',
            'dose_intensity_source': 'unit_target_fallback',
          },
        },
      );
      expect(result['independent_intensity_exercises'], 0);
      expect(result['inherited_intensity_exercises'], 0);
      expect(result['missing_doses'], 1);
      expect(result['derived_unit_intensity'], isNull);
      expect(result['status'], contains('غير مكتمل'));
      expect(result['requires_coach_review'], true);
    });

    test('does not treat eligibility-adjusted library intensity as independent', () {
      final result = TrainingUnitLoadCompatibility.assess(
        targetIntensity: 'أقصى',
        exercises: const [
          {'id': 5, 'exercise_name': 'قوة خاصة', 'category': 'قدرات بدنية خاصة'},
        ],
        doses: const {
          5: {
            'sets': 2,
            'work_seconds': 30,
            'intensity': 'أقل من الأقصى مقترح (75–90%)',
            'dose_intensity_source': 'eligibility_adjusted_library_intensity',
          },
        },
      );
      expect(result['independent_intensity_exercises'], 0);
      expect(result['inherited_intensity_exercises'], 0);
      expect(result['eligibility_adjusted_intensity_exercises'], 1);
      expect(result['derived_unit_intensity'], isNull);
      expect(result['requires_coach_review'], true);
    });

    test('does not compare mixed physical and skill content as one percentage scale', () {
      final result = TrainingUnitLoadCompatibility.assess(
        targetIntensity: 'متوسط',
        exercises: const [
          {'id': 1, 'exercise_name': 'قوة خاصة', 'category': 'قدرات بدنية خاصة'},
          {'id': 2, 'exercise_name': 'هجوم فني', 'category': 'مهارات فنية'},
        ],
        doses: const {
          1: {
            'sets': 2,
            'work_seconds': 30,
            'intensity': 'متوسط مقترح (50–أقل من 75%)',
            'dose_intensity_source': 'library_recorded_intensity',
          },
          2: {
            'sets': 2,
            'work_seconds': 30,
            'intensity': 'متوسط مقترح (50–أقل من 75%)',
            'dose_intensity_source': 'library_recorded_intensity',
          },
        },
      );
      expect(result['derived_physical_component_intensity'], isNull);
      expect(result['derived_unit_intensity'], isNull);
      expect(result['non_comparable_intensity_exercises'], 1);
      expect(result['status'], contains('لا يمكن اختزالها'));
      expect(result['requires_coach_review'], true);
    });

    test('flags missing doses instead of assuming compatibility', () {
      final result = TrainingUnitLoadCompatibility.assess(
        targetIntensity: 'متوسط',
        exercises: const [
          {'id': 4, 'exercise_name': 'تدريب بدني', 'category': 'قدرات بدنية خاصة'},
        ],
        doses: const {},
      );
      expect(result['missing_doses'], 1);
      expect(result['requires_coach_review'], true);
      expect(result['status'], 'غير مكتمل — توجد جرعات بدنية غير متاحة');
    });

    test('requires an explicit unit target before comparing exercise bands', () {
      final result = TrainingUnitLoadCompatibility.assess(
        targetIntensity: 'غير محدد',
        exercises: const [
          {'id': 7, 'exercise_name': 'قوة خاصة', 'category': 'قدرات بدنية خاصة'},
        ],
        doses: const {
          7: {
            'sets': 2,
            'work_seconds': 30,
            'intensity': 'متوسط مقترح (50–أقل من 75%)',
            'dose_intensity_source': 'library_recorded_intensity',
          },
        },
      );
      expect(result['matched_exercises'], 0);
      expect(result['status'], contains('شدة الوحدة المستهدفة غير محددة'));
      expect(result['requires_coach_review'], true);
    });
  });
}
