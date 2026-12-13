/// Population gate and coach dose-edit guard for the existing exercise library.
///
/// This service deliberately does not invent age-based numerical multipliers.
/// It separates suitability, evidence review, and coach-controlled dose edits.
class ExercisePopulationDecision {
  final bool mayAutoGenerate;
  final bool mayCoachReview;
  final String status;
  final List<String> reasons;
  const ExercisePopulationDecision({
    required this.mayAutoGenerate,
    required this.mayCoachReview,
    required this.status,
    required this.reasons,
  });
}

class ExercisePopulationAdaptationEngine {
  static bool _isApproved(Object? value, Set<String> accepted) =>
      accepted.contains(value?.toString().trim().toLowerCase());

  /// Builds a transparent provisional suitability record only for the two
  /// built-in youth bands when the catalogue itself explicitly declares that
  /// same band (or both bands). It is not a scientific age-validation claim.
  /// Custom age ranges still require an exact, reviewed suitability record.
  static Map<String, Object?>? inferCatalogSuitability({
    required Map<String, Object?> exercise,
    required String ageGroup,
  }) {
    if (ageGroup != 'براعم' && ageGroup != 'ناشئين') return null;
    final declaredAge = exercise['age_group']?.toString().trim() ?? '';
    if (declaredAge != ageGroup && declaredAge != 'براعم وناشئون') {
      return null;
    }
    final notes = <String>[
      if ((exercise['safety_notes']?.toString().trim() ?? '').isNotEmpty)
        'السلامة: ${exercise['safety_notes']}',
      if ((exercise['contraindications']?.toString().trim() ?? '').isNotEmpty)
        'موانع/قيود: ${exercise['contraindications']}',
      if ((exercise['regression']?.toString().trim() ?? '').isNotEmpty)
        'التبسيط: ${exercise['regression']}',
    ];
    return <String, Object?>{
      'age_group': ageGroup,
      'suitability_status': notes.isEmpty ? 'مناسب' : 'مناسب بشروط',
      'review_status': 'catalog_scope_inferred_not_scientifically_reviewed',
      'coach_approval_status': 'catalog_scope_inferred_not_coach_reviewed',
      'evidence_basis': 'catalog_age_scope_inference',
      'prerequisites': notes.join('؛ '),
      'regression_guidance': exercise['regression']?.toString() ?? '',
      'progression_guidance': exercise['progression']?.toString() ?? '',
      'rationale': 'استدلال تشغيلي مؤقت من نطاق العمر المسجل في بطاقة التدريب؛ لا يمثل دراسة تحقق عمري أو اعتمادًا علميًا للجرعة.',
    };
  }

  static ExercisePopulationDecision assess({
    required Map<String, Object?> exercise,
    required String ageGroup,
    required String wrestlingStyle,
    required Map<String, Object?>? suitability,
  }) {
    final reasons = <String>[];
    if (ageGroup.trim().isEmpty) {
      return const ExercisePopulationDecision(
        mayAutoGenerate: false,
        mayCoachReview: true,
        status: 'missing_age_group',
        reasons: ['حدد الفئة أو النطاق العمري بدقة قبل تقييم ملاءمة التدريب.'],
      );
    }
    final exerciseStyle = (exercise['wrestling_style'] ?? 'غير محدد').toString().trim();
    final requestedStyle = wrestlingStyle.trim();
    final styleMatches = exerciseStyle.isEmpty ||
        exerciseStyle == 'كلاهما' ||
        exerciseStyle == 'حرة ورومانية' ||
        exerciseStyle == requestedStyle;
    if (!styleMatches) {
      return ExercisePopulationDecision(
        mayAutoGenerate: false,
        mayCoachReview: false,
        status: 'style_mismatch',
        reasons: ['التدريب مسجل لأسلوب $exerciseStyle ولا يطابق الأسلوب المختار $requestedStyle.'],
      );
    }
    if (suitability == null) {
      return const ExercisePopulationDecision(
        mayAutoGenerate: false,
        mayCoachReview: true,
        status: 'suitability_record_missing',
        reasons: ['لا يوجد سجل ملاءمة عمري؛ يلزم تقييم المدرب والمراجعة العلمية قبل إدراجه آليًا.'],
      );
    }
    if (suitability['age_group']?.toString() != ageGroup) {
      return ExercisePopulationDecision(
        mayAutoGenerate: false,
        mayCoachReview: false,
        status: 'age_group_mismatch',
        reasons: ['سجل الملاءمة لا يخص الفئة العمرية المختارة ($ageGroup).'],
      );
    }
    final suitabilityStatus = suitability['suitability_status']?.toString() ?? '';
    if (suitabilityStatus == 'غير موصى به حاليًا') {
      return ExercisePopulationDecision(
        mayAutoGenerate: false,
        mayCoachReview: false,
        status: 'not_recommended',
        reasons: [
          'التدريب غير موصى به حاليًا لهذه الفئة؛ لا يسمح بتجاوزه لمجرد خفض الشدة أو التكرارات.',
          if ((suitability['regression_guidance']?.toString() ?? '').isNotEmpty)
            'بديل/تراجع مسجل: ${suitability['regression_guidance']}',
        ],
      );
    }
    final scientificApproved = _isApproved(
      suitability['review_status'],
      {'approved', 'scientifically_approved', 'مراجع علميًا', 'معتمد علميًا'},
    );
    final coachApproved = _isApproved(
      suitability['coach_approval_status'],
      {'approved', 'coach_approved', 'معتمد من المدرب', 'معتمد'},
    );
    final isCustomAgeBand = suitability.containsKey('age_min') ||
        suitability.containsKey('age_max') ||
        suitability['evidence_basis']?.toString() == 'custom_age_band';
    if (isCustomAgeBand && (!scientificApproved || !coachApproved)) {
      return const ExercisePopulationDecision(
        mayAutoGenerate: false,
        mayCoachReview: true,
        status: 'awaiting_required_review',
        reasons: ['ملاءمة هذا النطاق العمري المخصص تحتاج مراجعة علمية واعتماد المدرب معًا قبل التوليد التنفيذي.'],
      );
    }
    // Manual scientific/coach review is optional for routine generation when
    // the explicit age/style suitability decision is already "suitable".
    // This is an operational eligibility decision, NOT a claim that the
    // exercise or its dose has been scientifically approved.
    final requiresCurriculumReview =
        suitability['evidence_basis']?.toString() == 'curriculum_pending_review';
    if (requiresCurriculumReview && (!scientificApproved || !coachApproved)) {
      return const ExercisePopulationDecision(
        mayAutoGenerate: false,
        mayCoachReview: true,
        status: 'awaiting_required_review',
        reasons: ['هذا التدريب مستخرج من دليل منهجي لا يحدد العمر أو الجنس؛ يلزم اجتياز المراجعة العلمية واعتماد المدرب معًا قبل إدراجه في برنامج آلي.'],
      );
    }
    if (!scientificApproved || !coachApproved) {
      reasons.add('متاح للتوليد وفق ضوابط الملاءمة والسلامة؛ المراجعة اليدوية اختيارية ولا تعني اعتماد الجرعة.');
    }
    if ((suitability['prerequisites']?.toString() ?? '').isNotEmpty) {
      reasons.add('اشتراطات التنفيذ: ${suitability['prerequisites']}');
    }
    if (suitabilityStatus != 'مناسب' && suitabilityStatus != 'مناسب بشروط') {
      return const ExercisePopulationDecision(
        mayAutoGenerate: false,
        mayCoachReview: true,
        status: 'unknown_suitability_status',
        reasons: ['حالة الملاءمة غير معروفة؛ لا تُستخدم في التوليد الآلي.'],
      );
    }
    if (suitabilityStatus == 'مناسب بشروط') {
      reasons.add('التدريب مناسب بشروط؛ يجب استيفاء الاشتراطات المسجلة.');
      if ((suitability['prerequisites']?.toString() ?? '').isNotEmpty) {
        reasons.add('اشتراطات التنفيذ: ${suitability['prerequisites']}');
      }
    }
    return ExercisePopulationDecision(
      mayAutoGenerate: true,
      mayCoachReview: true,
      status: suitabilityStatus == 'مناسب بشروط'
          ? 'auto_eligible_conditional'
          : (!scientificApproved || !coachApproved
              ? 'auto_eligible_optional_review'
              : 'approved'),
      reasons: reasons,
    );
  }

  /// Applies only coach-entered changes to an existing proposal.
  /// It does not claim the edited dose is directly evidence-based.
  static Map<String, Object?> adjustDose({
    required Map<String, Object?> baseDose,
    int? sets,
    String? reps,
    int? workSeconds,
    int? restBetweenSetsSeconds,
    String? intensity,
    int? allocatedSeconds,
  }) {
    final next = Map<String, Object?>.from(baseDose);
    final changes = <String, Object?>{};
    void apply(String key, Object? value) {
      if (value != null && value != next[key]) {
        next[key] = value;
        changes[key] = value;
      }
    }
    apply('sets', sets);
    apply('reps', reps);
    apply('work_seconds', workSeconds);
    apply('rest_between_sets_seconds', restBetweenSetsSeconds);
    apply('intensity', intensity);

    final finalSets = (next['sets'] as num?)?.toInt() ?? 0;
    final finalWork = (next['work_seconds'] as num?)?.toInt() ?? 0;
    final finalRest = (next['rest_between_sets_seconds'] as num?)?.toInt() ??
        (next['rest_seconds'] as num?)?.toInt() ?? 0;
    final finalReps = next['reps']?.toString().trim() ?? '';
    final finalIntensity = next['intensity']?.toString().trim() ?? '';
    if (finalSets < 1 || finalWork < 1 || finalRest < 0 ||
        finalReps.isEmpty || finalIntensity.isEmpty) {
      throw ArgumentError('جرعة التدريب غير مكتملة أو تحتوي قيمًا غير صالحة.');
    }
    final total = finalSets * finalWork + (finalSets - 1) * finalRest;
    if (allocatedSeconds != null && total != allocatedSeconds) {
      throw ArgumentError('الزمن الناتج ($total ثانية) لا يساوي الزمن المخصص ($allocatedSeconds ثانية).');
    }
    next['total_seconds'] = total;
    next['dose_basis'] = 'coach_adjusted_proposal';
    next['dose_evidence_class'] = baseDose['dose_evidence_class'] ?? 'experimental_proposed';
    next['coach_adjustments'] = changes;
    next['requires_coach_approval'] = true;
    next['dose_adjustment_note'] =
        'عدّل المدرب الشدة أو الجرعة؛ لا يغيّر ذلك تصنيف الدليل ولا يحوّل الجرعة إلى بروتوكول منشور. راجع ملاءمتها للفئة والخبرة والهدف.';
    return next;
  }
}
