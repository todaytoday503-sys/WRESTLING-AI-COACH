import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/fuzzy_training_load_engine.dart';

void main() {
  const engine = FuzzyTrainingLoadEngine();
  test('severe pain activates safety hold', () {
    final r=engine.assess(const FuzzyLoadInput(rpe:5,fatigue:5,recovery:5,pain: PainLevel.severe));
    expect(r.isSafetyHold,isTrue);
    expect(r.recommendation,LoadRecommendation.reduceGreatly);
  });
  test('moderate pain blocks automatic increase', () {
    final r=engine.assess(const FuzzyLoadInput(rpe:1,fatigue:1,recovery:10,pain: PainLevel.moderate));
    expect(r.isSafetyHold,isTrue);
    expect(r.recommendation,LoadRecommendation.reduce);
  });
  test('no-pain assessment returns finite centroid', () {
    final r=engine.assess(const FuzzyLoadInput(rpe:6,fatigue:6,recovery:4));
    expect(r.isSafetyHold,isFalse);
    expect(r.outputScore.isFinite,isTrue);
    expect(r.outputScore,greaterThanOrEqualTo(-2));
    expect(r.outputScore,lessThanOrEqualTo(1));
  });
  test('out-of-range input is rejected', () {
    expect(()=>engine.assess(const FuzzyLoadInput(rpe:11,fatigue:4,recovery:5)),throwsArgumentError);
  });
}