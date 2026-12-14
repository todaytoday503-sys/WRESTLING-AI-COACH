import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_textbook_load_principles.dart';

void main() {
  group('TrainingTextbookLoadPrinciples', () {
    test('flags endurance guidance without prescribing numeric doses', () {
      final result = TrainingTextbookLoadPrinciples.review(
        objective: 'تحمل خاص',
        category: 'قدرات بدنية خاصة',
        intensity: 'متوسط',
        sets: 3,
        workSeconds: 40,
        restSeconds: 30,
        allocatedSeconds: 180,
        section: 'الجزء الرئيسي',
      );

      expect(result['principle'], contains('التحمل'));
      expect(result['evidence_scope'],
          'general_load_formation_principle_not_drill_specific_dose');
      expect(result['changes_existing_dose'], isFalse);
      expect(result['elapsed_seconds'], 180);
      expect(result['is_time_balanced'], isTrue);
    });

    test('flags time mismatch without changing the proposal', () {
      final result = TrainingTextbookLoadPrinciples.review(
        objective: 'سرعة انتقالية',
        category: 'قدرات بدنية خاصة',
        intensity: 'أقل من الأقصى',
        sets: 3,
        workSeconds: 30,
        restSeconds: 20,
        allocatedSeconds: 120,
        section: 'الجزء الرئيسي',
      );

      expect(result['principle'], contains('القوة/السرعة'));
      expect(result['is_time_balanced'], isFalse);
      expect((result['notes'] as List).join(' '), contains('تحقق زمني مطلوب'));
      expect(result['changes_existing_dose'], isFalse);
    });

    test('does not infer a wrestling-specific dose for an unmatched target', () {
      final result = TrainingTextbookLoadPrinciples.review(
        objective: 'مهارة فنية',
        category: 'مهارات فنية',
        intensity: 'متوسط',
        sets: 2,
        workSeconds: 45,
        restSeconds: 30,
        allocatedSeconds: 120,
        section: 'الجزء الرئيسي',
      );

      expect(result['principle'], 'مراجعة عامة لمكونات الحمل');
      expect((result['notes'] as List).join(' '), contains('لا تُستنتج جرعة منشورة'));
    });
  });
}
