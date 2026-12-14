import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/fuzzy_training_load_engine.dart';
import 'package:wrestling_ai_coach/services/fuzzy_training_load_assessment_service.dart';

void main() {
  const engine = FuzzyTrainingLoadEngine();

  group('FuzzyTrainingLoadEngine input validation', () {
    test('accepts the complete 0..10 input boundaries', () {
      for (final value in [0.0, 10.0]) {
        final result = engine.assess(FuzzyLoadInput(
          rpe: value,
          fatigue: value,
          recovery: value,
        ));
        expect(result.outputScore.isFinite, isTrue);
      }
    });

    test('rejects values outside the 0..10 range', () {
      for (final value in [-0.01, 10.01]) {
        expect(
          () => engine.assess(FuzzyLoadInput(
            rpe: value,
            fatigue: 5,
            recovery: 5,
          )),
          throwsArgumentError,
        );
      }
    });

    test('rejects NaN and infinite values for every input axis', () {
      for (final invalid in [double.nan, double.infinity, double.negativeInfinity]) {
        expect(
          () => engine.assess(FuzzyLoadInput(
            rpe: invalid,
            fatigue: 5,
            recovery: 5,
          )),
          throwsArgumentError,
        );
        expect(
          () => engine.assess(FuzzyLoadInput(
            rpe: 5,
            fatigue: invalid,
            recovery: 5,
          )),
          throwsArgumentError,
        );
        expect(
          () => engine.assess(FuzzyLoadInput(
            rpe: 5,
            fatigue: 5,
            recovery: invalid,
          )),
          throwsArgumentError,
        );
      }
    });
  });

  group('Zero-order Sugeno inference output', () {
    test('returns a finite weighted-average output within the defined range', () {
      for (var rpe = 0.0; rpe <= 10; rpe += 1) {
        for (var fatigue = 0.0; fatigue <= 10; fatigue += 1) {
          for (var recovery = 0.0; recovery <= 10; recovery += 1) {
            final result = engine.assess(FuzzyLoadInput(
              rpe: rpe,
              fatigue: fatigue,
              recovery: recovery,
            ));
            expect(result.outputScore.isFinite, isTrue);
            expect(result.outputScore, greaterThanOrEqualTo(-2));
            expect(result.outputScore, lessThanOrEqualTo(1));
            expect(result.isSafetyHold, isFalse);
          }
        }
      }
    });

    test('assessment is deterministic for identical inputs', () {
      const input = FuzzyLoadInput(rpe: 7, fatigue: 6, recovery: 4);
      final first = engine.assess(input);
      final second = engine.assess(input);
      expect(second.outputScore, first.outputScore);
      expect(second.recommendation, first.recommendation);
    });

    test('returns a valid recommendation for a neutral profile', () {
      final result = engine.assess(
        const FuzzyLoadInput(rpe: 5, fatigue: 5, recovery: 5),
      );
      expect(LoadRecommendation.values, contains(result.recommendation));
      expect(result.explanation, isNotEmpty);
    });

    test('returns a ranked and inspectable trace of activated rules', () {
      final result = engine.assess(
        const FuzzyLoadInput(rpe: 7, fatigue: 8, recovery: 3),
      );
      expect(result.ruleTrace, isNotEmpty);
      expect(result.ruleTrace.every((rule) =>
        rule.activation > 0 && rule.activation <= 1), isTrue);
      expect(result.ruleTrace.every((rule) =>
        rule.ruleLabel.isNotEmpty && rule.consequent.isNotEmpty), isTrue);
      for (var i = 1; i < result.ruleTrace.length; i++) {
        expect(result.ruleTrace[i - 1].activation,
            greaterThanOrEqualTo(result.ruleTrace[i].activation));
      }
    });

    test('pain safety override has no ordinary fuzzy rule trace', () {
      final result = engine.assess(const FuzzyLoadInput(
        rpe: 7, fatigue: 8, recovery: 3, pain: PainLevel.reported,
      ));
      expect(result.isSafetyHold, isTrue);
      expect(result.ruleTrace, isEmpty);
    });
  });

  group('Ordinal monotonicity on the 0.25 input lattice', () {
    int rank(LoadRecommendation value) => switch (value) {
      LoadRecommendation.reduceGreatly => 0,
      LoadRecommendation.reduce => 1,
      LoadRecommendation.maintain => 2,
      LoadRecommendation.increaseSlightly => 3,
    };

    test('higher RPE/fatigue never improves and higher recovery never worsens the suggestion', () {
      final values = List<double>.generate(41, (i) => i * 0.25);
      for (final rpe in values) {
        for (final fatigue in values) {
          for (final recovery in values) {
            final current = rank(engine.assess(FuzzyLoadInput(
              rpe: rpe, fatigue: fatigue, recovery: recovery,
            )).recommendation);

            if (rpe < 10) {
              final higherRpe = rank(engine.assess(FuzzyLoadInput(
                rpe: rpe + 0.25, fatigue: fatigue, recovery: recovery,
              )).recommendation);
              expect(higherRpe, lessThanOrEqualTo(current),
                  reason: 'RPE increase reversed at $rpe/$fatigue/$recovery');
            }
            if (fatigue < 10) {
              final higherFatigue = rank(engine.assess(FuzzyLoadInput(
                rpe: rpe, fatigue: fatigue + 0.25, recovery: recovery,
              )).recommendation);
              expect(higherFatigue, lessThanOrEqualTo(current),
                  reason: 'Fatigue increase reversed at $rpe/$fatigue/$recovery');
            }
            if (recovery < 10) {
              final higherRecovery = rank(engine.assess(FuzzyLoadInput(
                rpe: rpe, fatigue: fatigue, recovery: recovery + 0.25,
              )).recommendation);
              expect(higherRecovery, greaterThanOrEqualTo(current),
                  reason: 'Recovery increase worsened at $rpe/$fatigue/$recovery');
            }
          }
        }
      }
    });
  });

  group('Pain safety override', () {
    test('any reported pain prevents an increase recommendation', () {
      for (final pain in PainLevel.values.where((p) => p != PainLevel.none)) {
        final result = engine.assess(FuzzyLoadInput(
          rpe: 1,
          fatigue: 1,
          recovery: 10,
          pain: pain,
        ));
        expect(result.isSafetyHold, isTrue, reason: 'Pain level: $pain');
        expect(result.recommendation, isNot(LoadRecommendation.increaseSlightly));
      }
    });

    test('severe pain activates the strongest conservative hold', () {
      final result = engine.assess(
        const FuzzyLoadInput(
          rpe: 5,
          fatigue: 5,
          recovery: 5,
          pain: PainLevel.severe,
        ),
      );
      expect(result.isSafetyHold, isTrue);
      expect(result.recommendation, LoadRecommendation.reduceGreatly);
    });

    test('moderate pain blocks an automatic increase', () {
      final result = engine.assess(
        const FuzzyLoadInput(
          rpe: 1,
          fatigue: 1,
          recovery: 10,
          pain: PainLevel.moderate,
        ),
      );
      expect(result.isSafetyHold, isTrue);
      expect(result.recommendation, LoadRecommendation.reduce);
    });
  });

  group('Recorded assessment normalization and guards', () {
    test('maps the 1..5 readiness scale to 0..10', () {
      expect(FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(1), 0);
      expect(FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(2), 2.5);
      expect(FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(3), 5);
      expect(FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(4), 7.5);
      expect(FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(5), 10);
    });

    test('rejects readiness values outside 1..5', () {
      expect(
        () => FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(0),
        throwsArgumentError,
      );
      expect(
        () => FuzzyTrainingLoadAssessmentService.scaleFivePointToTen(6),
        throwsArgumentError,
      );
    });

    test('any non-zero pain score activates the conservative pain state', () {
      expect(
        FuzzyTrainingLoadAssessmentService.painLevelForScore(0),
        PainLevel.none,
      );
      for (var score = 1; score <= 10; score++) {
        expect(
          FuzzyTrainingLoadAssessmentService.painLevelForScore(score),
          PainLevel.reported,
        );
      }
    });

    test('rejects pain scores outside 0..10', () {
      expect(
        () => FuzzyTrainingLoadAssessmentService.painLevelForScore(-1),
        throwsArgumentError,
      );
      expect(
        () => FuzzyTrainingLoadAssessmentService.painLevelForScore(11),
        throwsArgumentError,
      );
    });

    test('missing readiness blocks an increase suggestion', () {
      const proposedIncrease = FuzzyLoadResult(
        recommendation: LoadRecommendation.increaseSlightly,
        outputScore: 0.8,
        explanation: 'increase',
        isSafetyHold: false,
      );
      final guarded =
          FuzzyTrainingLoadAssessmentService.applyReadinessCompletenessGuard(
        proposedIncrease,
        readinessWasRecorded: false,
      );
      expect(guarded.recommendation, LoadRecommendation.maintain);
      expect(guarded.isSafetyHold, isTrue);
      expect(guarded.outputScore, lessThanOrEqualTo(0.54));
    });

    test('recorded readiness preserves the original assessment', () {
      const result = FuzzyLoadResult(
        recommendation: LoadRecommendation.increaseSlightly,
        outputScore: 0.8,
        explanation: 'increase',
        isSafetyHold: false,
      );
      final checked =
          FuzzyTrainingLoadAssessmentService.applyReadinessCompletenessGuard(
        result,
        readinessWasRecorded: true,
      );
      expect(checked.recommendation, result.recommendation);
      expect(checked.outputScore, result.outputScore);
      expect(checked.isSafetyHold, isFalse);
    });
  });
}
