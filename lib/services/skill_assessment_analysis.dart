import 'dart:convert';

/// Builds a descriptive, within-athlete profile from the latest assessment
/// recorded for each skill element. Scores remain coach-rated, not normative.
class SkillAssessmentAnalysis {
  static Map<String, double> latestCriterionProfile(
    Iterable<Map<String, Object?>> rows,
  ) {
    final latestBySkill = <String, Map<String, Object?>>{};

    Map<String, Object?> metadataOf(Map<String, Object?> row) {
      try {
        final decoded = jsonDecode(row['values_json']?.toString() ?? '');
        if (decoded is Map) return Map<String, Object?>.from(decoded);
      } catch (_) {}
      return <String, Object?>{};
    }

    for (final row in rows) {
      final metadata = metadataOf(row);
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
      final metadata = metadataOf(row);
      final ratings = metadata['ratings'];
      if (ratings is! Map) continue;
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
      // Never mix undocumented scales. Legacy demo ratings on 1–5 are
      // normalized to the current 0–10 display scale.
      if (!isFivePoint && !isTenPoint) continue;
      for (final entry in ratings.entries) {
        final value = entry.value;
        if (value is! num || !value.toDouble().isFinite) continue;
        final normalized = isFivePoint ? value.toDouble() * 2 : value.toDouble();
        final key = entry.key.toString();
        totals[key] = (totals[key] ?? 0) + normalized;
        counts[key] = (counts[key] ?? 0) + 1;
      }
    }

    return {
      for (final entry in totals.entries)
        entry.key: entry.value / counts[entry.key]!,
    };
  }
}
