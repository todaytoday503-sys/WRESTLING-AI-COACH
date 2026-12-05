/// Generates transparent, non-reference exercise-dose proposals.
/// Every returned value is explicitly labelled as an AI-generated proposal,
/// not as a published or validated scientific prescription.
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
    if (timeBudgetSeconds < 20) return null;

    // Warm-up and cool-down receive light, low-fatigue activity proposals.
    // Allocated schedule time is a ceiling, not a target dose.
    if (section == 'الإحماء' || section == 'التهدئة') {
      final isWarmup = section == 'الإحماء';
      final cap = isWarmup ? 60 : 40;
      final work = timeBudgetSeconds < cap ? timeBudgetSeconds : cap;
      return <String, Object?>{
        'sets': 1,
        'reps': isWarmup
            ? 'حركة مستمرة تدريجية ومريحة دون إجهاد'
            : 'حركة استشفائية هادئة مع تنفس منتظم',
        'work_seconds': work,
        'rest_seconds': 0,
        'intensity': isWarmup
            ? 'منخفضة إلى منخفضة-متوسطة؛ تدرج إحمائي'
            : 'منخفضة جدًا؛ استشفاء وعودة تدريجية للهدوء',
        'density': 'نشاط مستمر خفيف دون راحة بين المجموعات',
        'total_seconds': work,
        'dose_basis': 'rule_based_generated_proposal',
        'dose_label': 'مقترح آلي أولي منخفض الشدة؛ غير مستند إلى جرعة منشورة',
        'section': section,
        'training_level_context': trainingLevel,
        'average_experience_years': averageExperienceYears,
        'assessment_context': 'لم تُستخدم القياسات لتحديد جرعة الإحماء أو التهدئة؛ يراجع المدرب استجابة المصارع.',
        'time_budget_seconds': timeBudgetSeconds,
        'remaining_schedule_seconds': timeBudgetSeconds - work,
      };
    }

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

    var sets = 3;
    var reps = '6–8 تكرارات';
    var work = 25;
    var rest = 60;
    if (isSkill || isTactical) {
      sets = 3;
      reps = isTactical ? '3–4 مواقف تكتيكية' : '4–6 محاولات فنية';
      work = isTactical ? 25 : 20;
      rest = 40;
    } else if (isSpeedPower) {
      sets = 3;
      reps = '3–5 تكرارات عالية الجودة';
      work = 10;
      rest = 70;
    } else if (isStrength) {
      sets = 3;
      reps = '6–8 تكرارات';
      work = 25;
      rest = 75;
    } else if (isEndurance) {
      sets = 3;
      reps = '20–30 ثانية عمل متصل';
      work = 30;
      rest = 45;
    } else if (isAgility) {
      sets = 3;
      reps = '4–6 محاولات';
      work = 18;
      rest = 45;
    } else {
      sets = 2;
      reps = '6–8 تكرارات/محاولات';
      work = 20;
      rest = 45;
    }

    var intensity = unitIntensity;
    if (unitIntensity == 'قصوى') {
      intensity = isYouth ? 'مرتفعة (مقيدة للفئة السنية)' : 'قصوى مقترحة';
    } else if (unitIntensity == 'مرتفعة') {
      intensity = isYouth ? 'متوسطة إلى مرتفعة' : 'مرتفعة مقترحة';
    } else if (unitIntensity == 'متوسطة') {
      intensity = 'متوسطة مقترحة';
    } else {
      intensity = 'منخفضة مقترحة';
    }

    // Younger athletes receive a conservative ceiling; the coach remains
    // responsible for technique, readiness, supervision and final approval.
    if (isBeginners || (averageExperienceYears != null && averageExperienceYears < 1)) {
      sets = sets.clamp(1, 2).toInt();
      if (isSpeedPower) {
        work = work.clamp(6, 10).toInt();
        rest = rest < 60 ? 60 : rest;
      }
      if (intensity.contains('قصوى') &&
          (isBeginners || averageExperienceYears == null || averageExperienceYears < 3)) {
        intensity = 'مرتفعة (خفض تلقائي لعدم كفاية بيانات الخبرة/الجاهزية)';
      }
    } else if (isYouth && intensity.contains('قصوى') &&
        (averageExperienceYears == null || averageExperienceYears < 3)) {
      intensity = 'مرتفعة (خفض تلقائي لعدم كفاية بيانات الخبرة/الجاهزية)';
    }

    // Fit each exercise into its allocated share of the unit. Reduce sets
    // first, then work time; never silently exceed the available time.
    for (var candidateSets = sets; candidateSets >= 1; candidateSets--) {
      final candidateRest = candidateSets == 1 ? 0 : rest;
      final availableWork = (timeBudgetSeconds -
              ((candidateSets - 1) * candidateRest)) ~/
          candidateSets;
      final candidateWork = availableWork < work ? availableWork : work;
      if (candidateWork >= 8) {
        final total = candidateSets * candidateWork +
            (candidateSets - 1) * candidateRest;
        if (total <= timeBudgetSeconds) {
          return <String, Object?>{
            'sets': candidateSets,
            'reps': reps,
            'work_seconds': candidateWork,
            'rest_seconds': candidateRest,
            'intensity': intensity,
            'density': candidateRest == 0 ? 'عمل مستمر دون راحة بين المجموعات' : 'عمل $candidateWork ثانية مقابل راحة $candidateRest ثانية',
            'total_seconds': total,
            'dose_basis': 'rule_based_generated_proposal',
            'dose_label': 'مقترح آلي قائم على قواعد تصنيفية؛ غير مستند إلى جرعة منشورة',
            'training_level_context': trainingLevel,
            'average_experience_years': averageExperienceYears,
            'assessment_context': hasAssessmentData
                ? 'توجد بيانات تقييم مسجلة؛ لم تُستخدم كمعيار رقمي لغياب ربط معياري معتمد مطابق لهذا التدريب.'
                : 'لا توجد بيانات تقييم كافية لتخصيص الجرعة رقميًا.',
            'time_budget_seconds': timeBudgetSeconds,
            'remaining_schedule_seconds': timeBudgetSeconds - total,
          };
        }
      }
    }
    return null;
  }

  static int totalSeconds(Map<String, Object?> dose) {
    final sets = (dose['sets'] as num?)?.toInt() ?? 0;
    final work = (dose['work_seconds'] as num?)?.toInt() ?? 0;
    final rest = (dose['rest_seconds'] as num?)?.toInt() ?? 0;
    if (sets < 1 || work < 1 || rest < 0) return 0;
    return sets * work + (sets - 1) * rest;
  }
}
