/// Rule-based exercise ranking for the coach-selected unit intensity.
/// This ranks exercise types; it does not prescribe a scientific dose.
class WrestlingExerciseSelectionEngine {
  /// Rotates the starting candidate across units and separately generated
  /// programs, avoiding the previous step-size pattern that repeated the
  /// same exercises when desiredPerBlock matched the candidate-pool size.
  static List<Map<String, Object?>> rotateCandidates(
    List<Map<String, Object?>> candidates, {
    required int startIndex,
    required int count,
  }) {
    if (candidates.isEmpty || count <= 0) return <Map<String, Object?>>[];
    final take = count < candidates.length ? count : candidates.length;
    return List<Map<String, Object?>>.generate(
      take,
      (index) => candidates[(startIndex + index) % candidates.length],
      growable: false,
    );
  }

  static int rotatingCandidateIndex({
    required int programSeed,
    required int unitIndex,
    required int blockIndex,
    required int withinBlockIndex,
    required int candidateCount,
  }) {
    if (candidateCount <= 0) throw ArgumentError.value(candidateCount, 'candidateCount');
    return (programSeed + unitIndex + blockIndex + withinBlockIndex) % candidateCount;
  }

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
      case 'منخفض':
      case 'منخفضة':
        if (category == 'استشفاء ووقاية') return 5;
        if (isMobilityOrControl) return 5;
        if (category == 'قدرات بدنية عامة') return 4;
        if (category == 'مهارات فنية') return 3;
        if (category == 'تدريبات وظيفية') return 2;
        return 1;
      case 'متوسط':
      case 'متوسطة':
        if (category == 'قدرات بدنية عامة' || category == 'تدريبات وظيفية') return 5;
        if (category == 'مهارات فنية') return 4;
        if (category == 'قدرات بدنية خاصة' || category == 'تدريبات تكتيكية') return 3;
        return 1;
      case 'عالي':
      case 'مرتفعة':
        if (category == 'قدرات بدنية خاصة') return isPowerOrSpeed ? 5 : 4;
        if (category == 'تدريبات وظيفية' || category == 'مهارات فنية' ||
            category == 'تدريبات تكتيكية') return 4;
        if (category == 'قدرات بدنية عامة') return isPowerOrSpeed ? 4 : 3;
        return 0;
      case 'أقصى':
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

  /// Phase fit is a separate ranking dimension; it does not imply that
  /// every category must appear in every individual unit.
  static int phaseSuitabilityScore(
    Map<String, Object?> exercise, {
    required String phase,
  }) {
    final category = exercise['category']?.toString() ?? '';
    final target = exercise['target_capacities']?.toString() ?? '';
    final situation = exercise['wrestling_situation']?.toString() ?? '';
    final focus = exercise['technical_focus']?.toString() ?? '';
    final text = '$target $situation $focus';
    final isRecovery = category == 'استشفاء ووقاية';
    final isGeneral = category == 'قدرات بدنية عامة';
    final isSpecific = category == 'قدرات بدنية خاصة' ||
        category == 'تدريبات وظيفية';
    final isSkill = category == 'مهارات فنية';
    final isTactical = category == 'تدريبات تكتيكية';
    switch (phase) {
      case 'الإعداد العام':
        if (isGeneral) return 6;
        if (isSpecific || isSkill) return 4;
        if (isTactical) return 2;
        if (isRecovery) return 3;
        return 1;
      case 'الإعداد الخاص':
        if (isSpecific) return 6;
        if (isSkill) return 5;
        if (isTactical) return 4;
        if (isGeneral) return 3;
        if (isRecovery) return 2;
        return 1;
      case 'ما قبل المنافسات':
        if (isTactical) return 6;
        if (isSkill) return 6;
        if (isSpecific) return 5;
        if (text.contains('مباراة') || text.contains('منازلة') ||
            text.contains('هجوم') || text.contains('دفاع')) return 5;
        if (isGeneral) return 2;
        if (isRecovery) return 3;
        return 1;
      case 'المنافسات':
        if (isTactical || isSkill) return 6;
        if (isRecovery) return 5;
        if (isSpecific) return 4;
        if (isGeneral) return 2;
        return 1;
      case 'المرحلة الانتقالية':
        if (isRecovery || isGeneral) return 6;
        if (isSkill) return 3;
        if (isSpecific) return 2;
        if (isTactical) return 1;
        return 1;
      default:
        return 1;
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
    String? phase,
  }) {
    final indexed = candidates.asMap().entries.toList();
    indexed.sort((a, b) {
      final phaseScoreB = phase == null
          ? 0
          : phaseSuitabilityScore(b.value, phase: phase) * 10;
      final phaseScoreA = phase == null
          ? 0
          : phaseSuitabilityScore(a.value, phase: phase) * 10;
      final methodScoreB = trainingMethod == null
          ? 0
          : methodSuitabilityScore(b.value, trainingMethod: trainingMethod) * 5;
      final methodScoreA = trainingMethod == null
          ? 0
          : methodSuitabilityScore(a.value, trainingMethod: trainingMethod) * 5;
      final scoreB = phaseScoreB + methodScoreB +
          intensitySuitabilityScore(b.value, intensity: intensity);
      final scoreA = phaseScoreA + methodScoreA +
          intensitySuitabilityScore(a.value, intensity: intensity);
      final byScore = scoreB.compareTo(scoreA);
      return byScore != 0 ? byScore : a.key.compareTo(b.key);
    });
    return indexed.map((entry) => entry.value).toList(growable: false);
  }
}
