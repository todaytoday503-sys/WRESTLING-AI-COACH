/// Assembles a complete, traceable single-athlete case-study report.
/// This layer only reports recorded values; it does not invent tests, sessions,
/// approvals, training prescriptions, or causal claims.
class AthleteCaseStudyReport {
  static Map<String, Object?> build({
    required Map<String, Object?> athlete,
    Map<String, Object?> initialMeasurements = const {},
    Map<String, Object?> finalMeasurements = const {},
    List<Map<String, Object?>> baselineTests = const [],
    List<Map<String, Object?>> postTests = const [],
    List<String> approvedGoals = const [],
    Map<String, Object?> program = const {},
    List<Map<String, Object?>> completedSessions = const [],
    List<Map<String, Object?>> loadGuidance = const [],
    List<Map<String, Object?>> actualLoads = const [],
    List<String> conclusions = const [],
    List<String> recommendations = const [],
    bool demoOnly = true,
  }) {
    final comparisons = _compareTests(baselineTests, postTests);
    final measurementComparisons =
        _compareMeasurements(initialMeasurements, finalMeasurements);
    return {
      'demo_only': demoOnly,
      'athlete': Map<String, Object?>.unmodifiable(athlete),
      'initial_measurements':
          Map<String, Object?>.unmodifiable(initialMeasurements),
      'final_measurements':
          Map<String, Object?>.unmodifiable(finalMeasurements),
      'measurement_comparisons': measurementComparisons,
      'baseline_tests': baselineTests
          .map((row) => Map<String, Object?>.unmodifiable(row)).toList(),
      'post_tests': postTests
          .map((row) => Map<String, Object?>.unmodifiable(row)).toList(),
      'test_comparisons': comparisons,
      'approved_goals': List<String>.unmodifiable(approvedGoals),
      'program': Map<String, Object?>.unmodifiable(program),
      'completed_sessions': completedSessions
          .map((row) => Map<String, Object?>.unmodifiable(row)).toList(),
      'load_guidance': loadGuidance
          .map((row) => Map<String, Object?>.unmodifiable(row)).toList(),
      'actual_loads': actualLoads
          .map((row) => Map<String, Object?>.unmodifiable(row)).toList(),
      'conclusions': List<String>.unmodifiable(conclusions),
      'recommendations': List<String>.unmodifiable(recommendations),
      'analysis_note':
          'مقارنات وصفية داخل لاعب واحد؛ لا تستنتج الدلالة الإحصائية أو السببية من حالة فردية.',
    };
  }

  static List<Map<String, Object?>> _compareTests(
    List<Map<String, Object?>> before,
    List<Map<String, Object?>> after,
  ) {
    final beforeByKey = <String, Map<String, Object?>>{};
    for (final row in before) {
      final key = _testKey(row);
      if (key.isNotEmpty && row['result_value'] is num) {
        beforeByKey[key] = row;
      }
    }
    final result = <Map<String, Object?>>[];
    for (final post in after) {
      final key = _testKey(post);
      final pre = beforeByKey[key];
      if (pre == null || post['result_value'] is! num) continue;
      final baseline = (pre['result_value'] as num).toDouble();
      final followUp = (post['result_value'] as num).toDouble();
      final difference = followUp - baseline;
      final direction = post['improvement_direction'] ??
          pre['improvement_direction'] ?? 'higher';
      final improvement = direction == 'lower'
          ? baseline - followUp
          : direction == 'higher'
              ? followUp - baseline
              : null;
      result.add({
        'test_id': post['test_id'] ?? pre['test_id'],
        'test_name': post['test_name'] ?? pre['test_name'],
        'unit': post['unit'] ?? pre['unit'],
        'baseline': baseline,
        'follow_up': followUp,
        'difference': difference,
        'improvement_direction': direction,
        'improvement_value': improvement,
        'percent_change': baseline == 0 ? null : difference / baseline * 100,
        'improvement_percent': improvement == null || baseline == 0
            ? null
            : improvement / baseline.abs() * 100,
      });
    }
    return result;
  }

  static String _testKey(Map<String, Object?> row) {
    final id = row['test_id']?.toString().trim() ?? '';
    final name = row['test_name']?.toString().trim().toLowerCase() ?? '';
    final unit = row['unit']?.toString().trim().toLowerCase() ?? '';
    return id.isNotEmpty ? 'id:$id' : '$name|$unit';
  }

  static List<Map<String, Object?>> _compareMeasurements(
    Map<String, Object?> before,
    Map<String, Object?> after,
  ) {
    final result = <Map<String, Object?>>[];
    for (final entry in after.entries) {
      final oldValue = before[entry.key];
      if (oldValue is! num || entry.value is! num) continue;
      final baseline = oldValue.toDouble();
      final followUp = (entry.value as num).toDouble();
      result.add({
        'measurement': entry.key,
        'baseline': baseline,
        'follow_up': followUp,
        'difference': followUp - baseline,
        'percent_change':
            baseline == 0 ? null : (followUp - baseline) / baseline * 100,
      });
    }
    return result;
  }
}
