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
          1: {'intensity': 'أقل من الأقصى مقترح (75–90%)'},
          2: {'intensity': 'أقل من الأقصى مقترح (75–90%)'},
        },
      );
      expect(result['matched_exercises'], 2);
      expect(result['mismatched_exercises'], 0);
      expect(result['status'], 'متوافق تصنيفيًا مع الشدة المستهدفة');
      expect(result['requires_coach_review'], false);
    });

    test('flags a dose downgraded by eligibility rules', () {
      final result = TrainingUnitLoadCompatibility.assess(
        targetIntensity: 'أقصى',
        exercises: const [{'id': 1, 'exercise_name': 'تدريب قوة مصارعة'}],
        doses: const {
          1: {'intensity': 'أقصى غير معتمد تلقائيًا للبراعم؛ يلزم تعديل الحمل'},
        },
      );
      expect(result['mismatched_exercises'], 1);
      expect(result['requires_coach_review'], true);
      expect(result['status'], 'يحتاج مراجعة — اختلاف تصنيفي');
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
