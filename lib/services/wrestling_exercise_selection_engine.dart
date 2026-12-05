/// Rule-based exercise ranking for the coach-selected unit intensity.
/// This ranks exercise types; it does not prescribe a scientific dose.
class WrestlingExerciseSelectionEngine {
  static int intensitySuitabilityScore(
    Map<String, Object?> exercise, {
    required String intensity,
  }) {
    final category = exercise['category']?.toString() ?? '';
    final target = exercise['target_capacities']?.toString() ?? '';
    final isMobilityOrControl = target.contains('المرونة') ||
        target.contains('التوافق') ||
        target.contains('الاتزان');
    final isPowerOrSpeed = target.contains('القدرة') ||
        target.contains('السرعة') ||
        target.contains('الرشاقة');
    switch (intensity) {
      case 'منخفضة':
        if (category == 'استشفاء ووقاية') return 5;
        if (isMobilityOrControl) return 5;
        if (category == 'قدرات بدنية عامة') return 4;
        if (category == 'مهارات فنية') return 3;
        if (category == 'تدريبات وظيفية') return 2;
        return 1;
      case 'متوسطة':
        if (category == 'قدرات بدنية عامة' || category == 'تدريبات وظيفية') return 5;
        if (category == 'مهارات فنية') return 4;
        if (category == 'قدرات بدنية خاصة' || category == 'تدريبات تكتيكية') return 3;
        return 1;
      case 'مرتفعة':
        if (category == 'قدرات بدنية خاصة') return isPowerOrSpeed ? 5 : 4;
        if (category == 'تدريبات وظيفية' || category == 'مهارات فنية' ||
            category == 'تدريبات تكتيكية') return 4;
        if (category == 'قدرات بدنية عامة') return isPowerOrSpeed ? 4 : 3;
        return 0;
      case 'قصوى':
        if (category == 'استشفاء ووقاية') return 0;
        if (category == 'قدرات بدنية خاصة' && isPowerOrSpeed) return 5;
        if (category == 'قدرات بدنية عامة' && isPowerOrSpeed) return 4;
        if (category == 'مهارات فنية' && (target.contains('الهجوم') ||
            target.contains('الإسقاط') || target.contains('الانتقال'))) return 3;
        if (category == 'تدريبات تكتيكية') return 2;
        return 1;
      default:
        return 0;
    }
  }

  static List<Map<String, Object?>> rankCandidates(
    List<Map<String, Object?>> candidates, {
    required String intensity,
  }) {
    final indexed = candidates.asMap().entries.toList();
    indexed.sort((a, b) {
      final scoreB = intensitySuitabilityScore(b.value, intensity: intensity);
      final scoreA = intensitySuitabilityScore(a.value, intensity: intensity);
      final byScore = scoreB.compareTo(scoreA);
      return byScore != 0 ? byScore : a.key.compareTo(b.key);
    });
    return indexed.map((entry) => entry.value).toList(growable: false);
  }
}
