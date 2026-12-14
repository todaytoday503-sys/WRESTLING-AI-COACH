import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/exercise_fallback_policy.dart';

void main() {
  const policy = ExerciseFallbackPolicy();

  test('uses a safe alternative instead of falling back to the original drill', () {
    final result = policy.decide(
      safeAlternativeFound: true,
      safety: ExerciseFallbackSafety.unknown,
      doseIsCompleteAndContextMatched: false,
    );
    expect(result.action, ExerciseFallbackAction.useSafeAlternative);
    expect(result.requiresCoachApproval, isFalse);
  });

  test('hard safety stop cannot be bypassed by manual dose entry', () {
    final result = policy.decide(
      safeAlternativeFound: false,
      safety: ExerciseFallbackSafety.hardStop,
      doseIsCompleteAndContextMatched: true,
    );
    expect(result.action, ExerciseFallbackAction.blockForSafety);
    expect(result.requiresManualIntensity, isFalse);
    expect(result.requiresCoachApproval, isTrue);
  });

  test('unknown suitability falls back to coach-entered intensity volume and density', () {
    final result = policy.decide(
      safeAlternativeFound: false,
      safety: ExerciseFallbackSafety.unknown,
      doseIsCompleteAndContextMatched: false,
    );
    expect(result.action, ExerciseFallbackAction.includeForCoachDose);
    expect(result.requiresManualIntensity, isTrue);
    expect(result.requiresManualVolume, isTrue);
    expect(result.requiresManualDensity, isTrue);
    expect(result.requiresCoachApproval, isTrue);
    expect(result.message, contains('الشدة والحجم والكثافة'));
  });

  test('conditional drill remains review-only until prerequisites are confirmed', () {
    final pending = policy.decide(
      safeAlternativeFound: false,
      safety: ExerciseFallbackSafety.conditional,
      doseIsCompleteAndContextMatched: false,
    );
    expect(pending.action, ExerciseFallbackAction.includeForCoachReview);

    final confirmed = policy.decide(
      safeAlternativeFound: false,
      safety: ExerciseFallbackSafety.conditional,
      doseIsCompleteAndContextMatched: false,
      prerequisitesConfirmed: true,
    );
    expect(confirmed.action, ExerciseFallbackAction.includeForCoachDose);
  });

  test('incomplete or unmatched dose data requires all three coach dose fields', () {
    final result = policy.decide(
      safeAlternativeFound: false,
      safety: ExerciseFallbackSafety.cleared,
      doseIsCompleteAndContextMatched: false,
    );
    expect(result.requiresManualIntensity, isTrue);
    expect(result.requiresManualVolume, isTrue);
    expect(result.requiresManualDensity, isTrue);
  });
}
