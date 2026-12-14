/// Fallback policy for a requested drill when no safe alternative can be found.
///
/// This policy does not make an unknown exercise safe. It preserves the
/// requested drill for explicit coach review and manual dose entry, while
/// retaining hard safety stops as non-overridable.
enum ExerciseFallbackSafety { cleared, conditional, unknown, hardStop }

enum ExerciseFallbackAction {
  useSafeAlternative,
  includeForCoachDose,
  includeForCoachReview,
  blockForSafety,
}

class ExerciseFallbackDecision {
  const ExerciseFallbackDecision({
    required this.action,
    required this.requiresManualIntensity,
    required this.requiresManualVolume,
    required this.requiresManualDensity,
    required this.requiresCoachApproval,
    required this.message,
  });

  final ExerciseFallbackAction action;
  final bool requiresManualIntensity;
  final bool requiresManualVolume;
  final bool requiresManualDensity;
  final bool requiresCoachApproval;
  final String message;
}

class ExerciseFallbackPolicy {
  const ExerciseFallbackPolicy();

  ExerciseFallbackDecision decide({
    required bool safeAlternativeFound,
    required ExerciseFallbackSafety safety,
    required bool doseIsCompleteAndContextMatched,
    bool prerequisitesConfirmed = false,
  }) {
    if (safeAlternativeFound) {
      return const ExerciseFallbackDecision(
        action: ExerciseFallbackAction.useSafeAlternative,
        requiresManualIntensity: false,
        requiresManualVolume: false,
        requiresManualDensity: false,
        requiresCoachApproval: false,
        message: 'يوجد بديل آمن؛ يُستخدم البديل بدلًا من تجاوز قيود التدريب الأصلي.',
      );
    }

    if (safety == ExerciseFallbackSafety.hardStop) {
      return const ExerciseFallbackDecision(
        action: ExerciseFallbackAction.blockForSafety,
        requiresManualIntensity: false,
        requiresManualVolume: false,
        requiresManualDensity: false,
        requiresCoachApproval: true,
        message: 'مانع سلامة يستوجب إيقاف هذا التدريب؛ لا يمكن تجاوزه بإدخال جرعة يدوية.',
      );
    }

    if (safety == ExerciseFallbackSafety.conditional && !prerequisitesConfirmed) {
      return const ExerciseFallbackDecision(
        action: ExerciseFallbackAction.includeForCoachReview,
        requiresManualIntensity: true,
        requiresManualVolume: true,
        requiresManualDensity: true,
        requiresCoachApproval: true,
        message: 'لا يوجد بديل آمن مطابق. أُدرج التدريب للمراجعة فقط؛ يجب على المدرب التحقق من الاشتراطات وتحديد الشدة والحجم والكثافة واعتمادها قبل التنفيذ.',
      );
    }

    if (safety == ExerciseFallbackSafety.unknown || !doseIsCompleteAndContextMatched) {
      return const ExerciseFallbackDecision(
        action: ExerciseFallbackAction.includeForCoachDose,
        requiresManualIntensity: true,
        requiresManualVolume: true,
        requiresManualDensity: true,
        requiresCoachApproval: true,
        message: 'لا يوجد بديل آمن مطابق، ولا تتوافر بيانات كافية لجرعة آلية موثوقة. أُدرج التدريب معلقًا؛ يحدد المدرب الشدة والحجم والكثافة ويعتمدها قبل التنفيذ.',
      );
    }

    return const ExerciseFallbackDecision(
      action: ExerciseFallbackAction.includeForCoachDose,
      requiresManualIntensity: true,
      requiresManualVolume: true,
      requiresManualDensity: true,
      requiresCoachApproval: true,
      message: 'لا يوجد بديل آمن مطابق. تُترك الشدة والحجم والكثافة للمدرب مع ضرورة الاعتماد قبل التنفيذ.',
    );
  }
}
