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

  static int methodSuitabilityScore(
    Map<String, Object?> exercise, {
    required String trainingMethod,
  }) {
    final category = exercise['category']?.toString() ?? '';
    final target = exercise['target_capacities']?.toString() ?? '';
    final situation = exercise['wrestling_situation']?.toString() ?? '';
    final focus = exercise['technical_focus']?.toString() ?? '';
    final text = '$target $situation $focus';

    switch (trainingMethod) {
      case 'مستمر':
        if (text.contains('تحمل')) return 5;
        if (category == 'قدرات بدنية عامة' ||
            category == 'استشفاء ووقاية') return 4;
        if (category == 'تدريبات وظيفية') return 3;
        return 1;
      case 'فتري منخفض الشدة':
        if (category == 'قدرات بدنية عامة' ||
            category == 'قدرات بدنية خاصة' ||
            category == 'تدريبات وظيفية') return 5;
        if (category == 'مهارات فنية' ||
            category == 'تدريبات تكتيكية') return 4;
        return 1;
      case 'فتري مرتفع الشدة':
        if (category == 'قدرات بدنية خاصة' ||
            category == 'تدريبات وظيفية') return 5;
        if (category == 'مهارات فنية' ||
            category == 'تدريبات تكتيكية') return 4;
        return 1;
      case 'تكراري':
        if (text.contains('سرعة') || text.contains('قدرة') ||
            text.contains('قوة') || text.contains('انفجارية')) return 5;
        if (category == 'قدرات بدنية خاصة' ||
            category == 'مهارات فنية') return 4;
        return 1;
      case 'تنافسي':
        if (category == 'تدريبات تكتيكية' ||
            category == 'مهارات فنية') return 5;
        if (text.contains('هجوم') || text.contains('دفاع') ||
            text.contains('مباراة') || text.contains('منازلة')) return 4;
        return 1;
      case 'مواقف مقيدة':
        if (category == 'مهارات فنية' ||
            category == 'تدريبات تكتيكية') return 5;
        if (situation.isNotEmpty || focus.isNotEmpty) return 4;
        return 1;
      default:
        return 0;
    }
  }

  static List<Map<String, Object?>> rankCandidates(
    List<Map<String, Object?>> candidates, {
    required String intensity,
    String? trainingMethod,
  }) {
    final indexed = candidates.asMap().entries.toList();
    indexed.sort((a, b) {
      final methodScoreB = trainingMethod == null
          ? 0
          : methodSuitabilityScore(b.value, trainingMethod: trainingMethod) * 10;
      final methodScoreA = trainingMethod == null
          ? 0
          : methodSuitabilityScore(a.value, trainingMethod: trainingMethod) * 10;
      final scoreB = methodScoreB +
          intensitySuitabilityScore(b.value, intensity: intensity);
      final scoreA = methodScoreA +
          intensitySuitabilityScore(a.value, intensity: intensity);
      final byScore = scoreB.compareTo(scoreA);
      return byScore != 0 ? byScore : a.key.compareTo(b.key);
    });
    return indexed.map((entry) => entry.value).toList(growable: false);
  }
}
