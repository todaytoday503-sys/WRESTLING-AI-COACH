import '../database/app_database.dart';
import 'fuzzy_training_load_engine.dart';

/// Builds a provisional fuzzy assessment from the latest completed session
/// that has both a saved internal-load record and a post-session response.
class FuzzyRecordedAssessment {
  const FuzzyRecordedAssessment({
    required this.sessionId,
    required this.sessionDate,
    required this.objective,
    required this.rpe,
    required this.durationMinutes,
    required this.fatigue,
    required this.recovery,
    required this.readinessWasRecorded,
    required this.painScore,
    required this.result,
  });

  final int sessionId;
  final String sessionDate;
  final String objective;
  final double rpe;
  final int durationMinutes;
  final double fatigue;
  final double recovery;
  final bool readinessWasRecorded;
  final int painScore;
  final FuzzyLoadResult result;
}

class FuzzyTrainingLoadAssessmentService {
  const FuzzyTrainingLoadAssessmentService();

  /// Maps the stored 1..5 response scale linearly to the engine's 0..10 scale.
  /// The mapping is a software normalization, not a validated clinical scale.
  static double scaleFivePointToTen(int value) {
    if (value < 1 || value > 5) {
      throw ArgumentError.value(value, 'value', 'Must be between 1 and 5');
    }
    return (value - 1) * 2.5;
  }

  /// Any non-zero pain report triggers a conservative hold. No severity
  /// threshold is inferred from the score.
  static PainLevel painLevelForScore(int score) {
    if (score < 0 || score > 10) {
      throw ArgumentError.value(score, 'score', 'Must be between 0 and 10');
    }
    return score == 0 ? PainLevel.none : PainLevel.reported;
  }

  /// Missing pre-session readiness must never produce an increase suggestion.
  static FuzzyLoadResult applyReadinessCompletenessGuard(
    FuzzyLoadResult result, {
    required bool readinessWasRecorded,
  }) {
    if (!readinessWasRecorded &&
        !result.isSafetyHold &&
        result.recommendation == LoadRecommendation.increaseSlightly) {
      return FuzzyLoadResult(
        recommendation: LoadRecommendation.maintain,
        outputScore: result.outputScore > 0.54 ? 0.54 : result.outputScore,
        explanation: 'لم يُسجل الاستعداد قبل الوحدة؛ حُجبت زيادة الحمل حتى تتوفر البيانات.',
        isSafetyHold: true,
      );
    }
    return result;
  }

  Future<FuzzyRecordedAssessment?> assessLatestCompletedSession(
    int athleteId, {int? sessionId}
  ) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT
        l.session_id,
        l.rpe,
        l.actual_duration_minutes,
        s.session_date,
        s.objective,
        post.fatigue_level AS post_fatigue_level,
        post.pain_score AS post_pain_score,
        pre.readiness_level AS pre_readiness_level,
        pre.pain_score AS pre_pain_score
      FROM training_load_records l
      INNER JOIN training_sessions s ON s.id = l.session_id
      INNER JOIN training_program_athletes pa
        ON pa.program_id = s.program_id
        AND pa.athlete_id = l.athlete_id
      INNER JOIN athlete_response_records post
        ON post.athlete_id = l.athlete_id
        AND post.session_id = l.session_id
        AND post.response_stage = 'post'
      LEFT JOIN athlete_response_records pre
        ON pre.athlete_id = l.athlete_id
        AND pre.session_id = l.session_id
        AND pre.response_stage = 'pre'
      WHERE l.athlete_id = ? AND s.completed = 1
        AND (? IS NULL OR s.id = ?)
      ORDER BY l.recorded_at DESC, l.id DESC
      LIMIT 1
    ''', [athleteId, sessionId, sessionId]);

    if (rows.isEmpty) return null;
    final row = rows.first;
    final postFatigue = row['post_fatigue_level'] as num?;
    if (postFatigue == null) return null;

    final readiness = row['pre_readiness_level'] as num?;
    final prePain = (row['pre_pain_score'] as num?)?.toInt() ?? 0;
    final postPain = (row['post_pain_score'] as num?)?.toInt() ?? 0;
    final painScore = prePain > postPain ? prePain : postPain;

    final rpeValue = (row['rpe'] as num).toDouble();
    final fatigueValue = scaleFivePointToTen(postFatigue.toInt());
    // Missing readiness is represented by a neutral midpoint, and explicitly
    // flagged for the UI; it is never presented as a recorded measurement.
    final recoveryValue = readiness == null
        ? 5.0
        : scaleFivePointToTen(readiness.toInt());

    var result = const FuzzyTrainingLoadEngine().assess(FuzzyLoadInput(
      rpe: rpeValue,
      fatigue: fatigueValue,
      recovery: recoveryValue,
      pain: painLevelForScore(painScore),
    ));
    result = applyReadinessCompletenessGuard(
      result,
      readinessWasRecorded: readiness != null,
    );

    return FuzzyRecordedAssessment(
      sessionId: (row['session_id'] as num).toInt(),
      sessionDate: row['session_date']?.toString() ?? '',
      objective: row['objective']?.toString() ?? 'وحدة تدريبية',
      rpe: rpeValue,
      durationMinutes: (row['actual_duration_minutes'] as num).toInt(),
      fatigue: fatigueValue,
      recovery: recoveryValue,
      readinessWasRecorded: readiness != null,
      painScore: painScore,
      result: result,
    );
  }
}
