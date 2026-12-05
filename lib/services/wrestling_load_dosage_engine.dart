/// Generates transparent, rule-based exercise-dose proposals.
/// The proposal is not a published or scientifically validated prescription.
/// Every dose exactly consumes its allocated section time through work and rest.
class WrestlingLoadDosageEngine {
  static Map<String, Object?>? generate({
    required Map<String, Object?> exercise,
    required String ageGroup,
    required String unitIntensity,
    required int timeBudgetSeconds,
    String section = 'الجزء الرئيسي',
    String trainingLevel = 'غير محدد',
    double? averageExperienceYears,
    bool hasAssessmentData = false,
  }) {
    if (timeBudgetSeconds < 8) return null;

    final category = exercise['category']?.toString() ?? '';
    final target = exercise['target_capacities']?.toString() ?? '';
    final text = '$category $target';
    final isBeginners = ageGroup.contains('براعم');
    final isYouth = isBeginners || ageGroup.contains('ناشئين');
    final isSkill = category == 'مهارات فنية' ||
        text.contains('مهاري') || text.contains('مهارة');
    final isTactical = category == 'تدريبات تكتيكية' ||
        text.contains('تكتيك') || text.contains('قرار');
    final isSpeedPower = text.contains('سرعة') || text.contains('قدرة') ||
        text.contains('انفجارية') || text.contains('قوة مميزة بالسرعة');
    final isStrength = text.contains('قوة') && !isSpeedPower;
    final isEndurance = text.contains('تحمل') || text.contains('مقاومة التعب');
    final isAgility = text.contains('رشاقة') || text.contains('توافق') ||
        text.contains('اتزان') || text.contains('مرونة');

    var preferredSets = 3;
    var preferredReps = 6;
    var preferredRest = 60;
    var intensity = unitIntensity;
    if (isSkill || isTactical) {
      preferredSets = 3;
      preferredReps = isTactical ? 4 : 5;
      preferredRest = 40;
    } else if (isSpeedPower) {
      preferredSets = 3;
      preferredReps = 4;
      preferredRest = 70;
    } else if (isStrength) {
      preferredSets = 3;
      preferredReps = 6;
      preferredRest = 75;
    } else if (isEndurance) {
      preferredSets = 3;
      preferredReps = 6;
      preferredRest = 45;
    } else if (isAgility) {
      preferredSets = 3;
      preferredReps = 5;
      preferredRest = 45;
    }

    if (isBeginners || (averageExperienceYears != null && averageExperienceYears < 1)) {
      preferredSets = preferredSets.clamp(1, 2).toInt();
      if (isSpeedPower) preferredRest = preferredRest < 60 ? 60 : preferredRest;
    }
    if (unitIntensity == 'قصوى' && isYouth &&
        (averageExperienceYears == null || averageExperienceYears < 3)) {
      intensity = 'مرتفعة (خفض تلقائي لعدم كفاية بيانات الخبرة/الجاهزية)';
    } else if (unitIntensity == 'قصوى') {
      intensity = isYouth ? 'مرتفعة (مقيدة للفئة السنية)' : 'قصوى مقترحة';
    } else if (unitIntensity == 'مرتفعة') {
      intensity = isYouth ? 'متوسطة إلى مرتفعة' : 'مرتفعة مقترحة';
    } else if (unitIntensity == 'متوسطة') {
      intensity = 'متوسطة مقترحة';
    } else {
      intensity = 'منخفضة مقترحة';
    }

    final isWarmup = section == 'الإحماء';
    final isCooldown = section == 'التهدئة';
    if (isWarmup) {
      preferredSets = 2;
      preferredReps = 6;
      preferredRest = 15;
      intensity = 'منخفضة إلى منخفضة-متوسطة؛ تدرج إحمائي';
    } else if (isCooldown) {
      preferredSets = 1;
      preferredReps = 6;
      preferredRest = 0;
      intensity = 'منخفضة جدًا؛ استشفاء وعودة تدريجية للهدوء';
    }

    // Find an exact integer-second prescription. Rest between sets is counted
    // only between sets (sets - 1). Inter-repetition rest is explicitly zero
    // in this proposal; it is not silently omitted from the arithmetic.
    final restOptions = isCooldown
        ? <int>[0]
        : isWarmup
            ? <int>[preferredRest, 10, 5, 0]
            : <int>[preferredRest, 60, 45, 30, 20, 10, 0];
    for (var sets = preferredSets; sets >= 1; sets--) {
      final rests = sets == 1 ? <int>[0] : restOptions;
      for (final restBetweenSets in rests.toSet()) {
        final activeBudget = timeBudgetSeconds -
            ((sets - 1) * restBetweenSets);
        if (activeBudget <= 0 || activeBudget % sets != 0) continue;
        final workPerSet = activeBudget ~/ sets;
        if (workPerSet < 8) continue;

        final repOptions = <int>[
          preferredReps, 6, 5, 4, 3, 2, 1,
        ].toSet().toList();
        for (final repsCount in repOptions) {
          if (repsCount < 1 || workPerSet % repsCount != 0) continue;
          final repWorkSeconds = workPerSet ~/ repsCount;
          if (repWorkSeconds < 2) continue;
          final total = sets * workPerSet +
              (sets - 1) * restBetweenSets;
          if (total != timeBudgetSeconds) continue;

          final repsLabel = '$repsCount تكرارات × $repWorkSeconds ثانية'
              ' (راحة بين التكرارات: 0 ثانية)';
          return <String, Object?>{
            'sets': sets,
            'reps': repsLabel,
            'reps_count': repsCount,
            'rep_work_seconds': repWorkSeconds,
            'work_seconds': workPerSet,
            'rest_seconds': restBetweenSets,
            'rest_between_sets_seconds': restBetweenSets,
            'rest_between_reps_seconds': 0,
            'intensity': intensity,
            'density': 'عمل $workPerSet ثانية لكل مجموعة مقابل راحة $restBetweenSets ثانية بين المجموعات',
            'total_seconds': total,
            'dose_basis': 'rule_based_generated_proposal',
            'dose_label': 'مقترح آلي قائم على قواعد تصنيفية؛ غير مستند إلى جرعة منشورة',
            'section': section,
            'training_level_context': trainingLevel,
            'average_experience_years': averageExperienceYears,
            'assessment_context': hasAssessmentData
                ? 'توجد بيانات تقييم مسجلة؛ لم تُستخدم كمعيار رقمي لغياب ربط معياري معتمد مطابق لهذا التدريب.'
                : 'لا توجد بيانات تقييم كافية لتخصيص الجرعة رقميًا.',
            'time_budget_seconds': timeBudgetSeconds,
            'remaining_schedule_seconds': 0,
          };
        }
      }
    }
    return null;
  }

  static int totalSeconds(Map<String, Object?> dose) {
    final sets = (dose['sets'] as num?)?.toInt() ?? 0;
    final work = (dose['work_seconds'] as num?)?.toInt() ?? 0;
    final rest = (dose['rest_between_sets_seconds'] as num?)?.toInt() ??
        (dose['rest_seconds'] as num?)?.toInt() ?? 0;
    if (sets < 1 || work < 1 || rest < 0) return 0;
    return sets * work + (sets - 1) * rest;
  }
}
