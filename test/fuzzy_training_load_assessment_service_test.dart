import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/fuzzy_training_load_assessment_service.dart';
import 'package:wrestling_ai_coach/services/fuzzy_training_load_engine.dart';

void main() {
  group('Recorded response normalization', () {
    test('maps the full five-point range to zero through ten', () {
      expect(FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(1), 0);
      expect(FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(2), 2.5);
      expect(FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(3), 5);
      expect(FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(4), 7.5);
      expect(FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(5), 10);
    });

    test('rejects values outside the stored response scale', () {
      expect(() => FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(0),
          throwsArgumentError);
      expect(() => FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(6),
          throwsArgumentError);
    });

    test('missing readiness prevents an increase recommendation', () {
      const increase = FuzzyLoadResult(
        recommendation: LoadRecommendation.increaseSlightly,
        outputScore: 0.8,
        explanation: 'provisional',
        isSafetyHold: false,
      );
      final guarded = FuzzyTrainingLoadAssessmentService.applyReadinessCompletenessGuard(
        increase,
        readinessWasRecorded: false,
      );
      expect(guarded.recommendation, LoadRecommendation.maintain);
      expect(guarded.isSafetyHold, isTrue);
    });

    test('recorded readiness preserves the engine result', () {
      const increase = FuzzyLoadResult(
        recommendation: LoadRecommendation.increaseSlightly,
        outputScore: 0.8,
        explanation: 'provisional',
        isSafetyHold: false,
      );
      final unchanged = FuzzyTrainingLoadAssessmentService.applyReadinessCompletenessGuard(
        increase,
        readinessWasRecorded: true,
      );
      expect(unchanged.recommendation, LoadRecommendation.increaseSlightly);
    });

    test('any reported pain blocks automated load-change advice', () {
      expect(FuzzyTrainingLoadAssessmentService.painLevelForScore(0),
          PainLevel.none);
      for (var score = 1; score <= 10; score++) {
        expect(FuzzyTrainingLoadAssessmentService.painLevelForScore(score),
            PainLevel.reported);
      }
      const engine = FuzzyTrainingLoadEngine();
      final result = engine.assess(const FuzzyLoadInput(
        rpe: 1, fatigue: 1, recovery: 10, pain: PainLevel.reported,
      ));
      expect(result.isSafetyHold, isTrue);
      expect(result.recommendation, LoadRecommendation.maintain);
    });
  });
}
