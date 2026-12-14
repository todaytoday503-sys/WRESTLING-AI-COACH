import 'dart:convert';

/// Builds descriptive, within-athlete assessment profiles.
/// Scores are coach-rated, not normative.
class SkillAssessmentAnalysis {
  static Map<String, Object?> _metadata(Map<String, Object?> row) {
    try {
      final decoded = jsonDecode(row['values_json']?.toString() ?? '');
      if (decoded is Map) return Map<String, Object?>.from(decoded);
    } catch (_) {}
    return <String, Object?>{};
  }

  static Map<String, double> _normalizedRatings(Map<String, Object?> metadata) {
    final ratings = metadata['ratings'];
    if (ratings is! Map) return <String, double>{};
    final scale = metadata['rating_scale']?.toString().toLowerCase() ?? '';
    final isFivePoint = scale.contains('1 إلى 5') ||
        scale.contains('1 الى 5') ||
        scale.contains('1–5') ||
        scale.contains('1-5') ||
        scale.contains('/5');
    final isTenPoint = scale.contains('0 إلى 10') ||
        scale.contains('0 الى 10') ||
        scale.contains('0–10') ||
        scale.contains('0-10') ||
        scale.contains('/10');
    if (!isFivePoint && !isTenPoint) return <String, double>{};

    final result = <String, double>{};
    for (final entry in ratings.entries) {
      final value = entry.value;
      if (value is! num || !value.toDouble().isFinite) continue;
      final normalized = isFivePoint ? value.toDouble() * 2 : value.toDouble();
      result[entry.key.toString()] = normalized;
    }
    return result;
  }

  /// Returns one mean score per skill element, using only its latest
  /// documented assessment and a recognized rating scale.
  static Map<String, double> latestSkillScores(
    Iterable<Map<String, Object?>> rows,
  ) {
    final latestBySkill = <String, Map<String, Object?>>{};
    for (final row in rows) {
      final metadata = _metadata(row);
      if (metadata['record_type'] != 'skill_assessment') continue;
      final skill = (metadata['skill_element'] ?? metadata['skill'])
              ?.toString()
              .trim() ??
          '';
      if (skill.isEmpty) continue;
      final previous = latestBySkill[skill];
      final recordedAt = row['recorded_at']?.toString() ?? '';
      final previousAt = previous?['recorded_at']?.toString() ?? '';
      if (previous == null || recordedAt.compareTo(previousAt) > 0) {
        latestBySkill[skill] = row;
      }
    }

    final scores = <String, double>{};
    for (final entry in latestBySkill.entries) {
      final ratings = _normalizedRatings(_metadata(entry.value));
      if (ratings.isEmpty) continue;
      scores[entry.key] =
          ratings.values.reduce((a, b) => a + b) / ratings.length;
    }
    return scores;
  }

  /// Retained for reports that need criterion-level averages across skills.
  static Map<String, double> latestCriterionProfile(
    Iterable<Map<String, Object?>> rows,
  ) {
    final latestBySkill = <String, Map<String, Object?>>{};
    for (final row in rows) {
      final metadata = _metadata(row);
      if (metadata['record_type'] != 'skill_assessment') continue;
      final skill = (metadata['skill_element'] ?? metadata['skill'])
              ?.toString()
              .trim() ??
          '';
      if (skill.isEmpty) continue;
      final previous = latestBySkill[skill];
      final recordedAt = row['recorded_at']?.toString() ?? '';
      final previousAt = previous?['recorded_at']?.toString() ?? '';
      if (previous == null || recordedAt.compareTo(previousAt) > 0) {
        latestBySkill[skill] = row;
      }
    }

    final totals = <String, double>{};
    final counts = <String, int>{};
    for (final row in latestBySkill.values) {
      for (final entry in _normalizedRatings(_metadata(row)).entries) {
        totals[entry.key] = (totals[entry.key] ?? 0) + entry.value;
        counts[entry.key] = (counts[entry.key] ?? 0) + 1;
      }
    }
    return {
      for (final entry in totals.entries)
        entry.key: entry.value / counts[entry.key]!,
    };
  }
}
