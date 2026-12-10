import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_unit_load_compatibility.dart';

void main() {
  group('TrainingUnitLoadCompatibility', () {
    test('recognizes matching generated dose bands', () {
      final result = TrainingUnitLoadCompatibility.assess(
        targetIntensity: 'أقل من الأقصى',
        exercises: const [
          {'id': 1, 'exercise_name': 'هجوم الرجلين'},
          {'id': 2, 'exercise_name': 'الدفاع من المسك'},
        ],
        doses: const {
          1: {'intensity': 'أقل من الأقصى مقترح (75–90%)', 'dose_intensity_source': 'coach_library_recommendation'},
          2: {'intensity': 'أقل من الأقصى مقترح (75–90%)'},
        },
      );
      expect(result['matched_exercises'], 2);
      expect(result['mismatched_exercises'], 0);
      expect(result['status'], 'متوافق تصنيفيًا وفق المتوسط الموزون للشدات المستقلة');
      expect(result['requires_coach_review'], false);
    });

    test('flags a dose downgraded by eligibility rules', () {
      final result = TrainingUnitLoadCompatibility.assess(
        targetIntensity: 'أقصى',
        exercises: const [{'id': 1, 'exercise_name': 'تدريب قوة مصارعة'}],
        doses: const {
          1: {'intensity': 'أقل من الأقصى مقترح (75–90%)',
            'sets': 2,
            'work_seconds': 30,
            'dose_intensity_source': 'coach_library_recommendation'},
        },
      );
      expect(result['mismatched_exercises'], 1);
      expect(result['requires_coach_review'], true);
      expect(result['status'], 'يحتاج مراجعة — شدة الوحدة المستنتجة تختلف عن المستهدف');
    });

    test('does not report compatibility when all doses inherit the unit target', () {
      final result = TrainingUnitLoadCompatibility.assess(
        targetIntensity: 'متوسط',
        exercises: const [{'id': 3, 'exercise_name': 'تدريب مهاري'}],
        doses: const {
          3: {
            'intensity': 'متوسط مقترح (50–أقل من 75%)',
            'dose_intensity_source': 'unit_target_fallback',
          },
        },
      );
      expect(result['independent_intensity_exercises'], 0);
      expect(result['inherited_intensity_exercises'], 1);
      expect(result['derived_unit_intensity'], isNull);
      expect(result['status'], contains('غير قابل للتحقق المستقل'));
      expect(result['requires_coach_review'], true);
    });

    test('flags missing doses instead of assuming compatibility', () {
      final result = TrainingUnitLoadCompatibility.assess(
        targetIntensity: 'متوسط',
        exercises: const [{'id': 4, 'exercise_name': 'تدريب مهاري'}],
        doses: const {},
      );
      expect(result['missing_doses'], 1);
      expect(result['requires_coach_review'], true);
      expect(result['status'], 'غير مكتمل — توجد جرعات غير متاحة');
    });
  });
}
