/// Builds a clearly labelled draft when no approved library exercise matches.

/// This is a deterministic rule-based blueprint generator, not a claim that an
/// LLM or a published wrestling protocol has validated the new exercise.
/// Generated drafts are never silently inserted into the approved catalogue.
class GeneratedExerciseRequest {
  final String name;
  final String objective;
  final String category;
  final String targetCapacity;
  final String ageGroup;
  final String experienceLevel;
  final String wrestlingStyle;
  final String taskDescription;
  final String availableEquipment;
  final bool partnerAvailable;
  final bool painOrInjuryReported;
  final int allocatedSeconds;

  const GeneratedExerciseRequest({
    required this.name,
    required this.objective,
    required this.category,
    required this.targetCapacity,
    required this.ageGroup,
    required this.experienceLevel,
    required this.wrestlingStyle,
    required this.taskDescription,
    required this.availableEquipment,
    required this.partnerAvailable,
    required this.painOrInjuryReported,
    required this.allocatedSeconds,
  });
}

class GeneratedExerciseProposal {
  final String status;
  final Map<String, Object?>? exercise;
  final List<String> missingInformation;
  final List<String> warnings;

  const GeneratedExerciseProposal({
    required this.status,
    required this.exercise,
    required this.missingInformation,
    required this.warnings,
  });

  bool get isReadyForCoachReview =>
      status == 'generated_draft' && exercise != null;
}

class GeneratedExerciseProposalEngine {
  static const _allowedAgeGroups = {'براعم', 'ناشئين'};
  static const _allowedLevels = {'مبتدئ', 'متوسط', 'متقدم'};
  static const _allowedStyles = {'حرة', 'رومانية', 'حرة ورومانية'};

  static GeneratedExerciseProposal generate(GeneratedExerciseRequest request) {
    final missing = <String>[];
    final warnings = <String>[];

    if (!_allowedAgeGroups.contains(request.ageGroup)) {
      missing.add('حدد الفئة العمرية: براعم أو ناشئين.');
    }
    if (!_allowedLevels.contains(request.experienceLevel)) {
      missing.add('حدد مستوى الخبرة: مبتدئ أو متوسط أو متقدم.');
    }
    if (!_allowedStyles.contains(request.wrestlingStyle)) {
      missing.add('حدد أسلوب المصارعة: حرة أو رومانية أو كلاهما.');
    }
    if (request.objective.trim().isEmpty) missing.add('حدد الهدف التدريبي.');
    if (request.category.trim().isEmpty) missing.add('حدد تصنيف التدريب.');
    if (request.targetCapacity.trim().isEmpty) missing.add('حدد القدرة أو المهارة المستهدفة.');
    if (request.taskDescription.trim().isEmpty) missing.add('اشرح المهمة الحركية المطلوبة.');
    if (request.allocatedSeconds < 30) missing.add('خصص زمنًا لا يقل عن 30 ثانية للمهمة حتى يمكن إعداد مسودة قابلة للمراجعة.');

    if (request.painOrInjuryReported) {
      return const GeneratedExerciseProposal(
        status: 'safety_review_required',
        exercise: null,
        missingInformation: [],
        warnings: ['أُوقف إنشاء التدريب تلقائيًا لوجود ألم أو إصابة مُبلغ عنها. يلزم تقييم الحالة وتحديد القيود قبل اقتراح مهمة بدنية.'],
      );
    }
    if (missing.isNotEmpty) {
      return GeneratedExerciseProposal(
        status: 'needs_information',
        exercise: null,
        missingInformation: missing,
        warnings: warnings,
      );
    }

    if (request.ageGroup == 'براعم' && request.experienceLevel == 'متقدم') {
      warnings.add('مستوى الخبرة لا يلغي ضوابط فئة البراعم؛ لا تُمنح شدة قصوى أو مهام عالية الخطورة تلقائيًا.');
    }
    if (request.experienceLevel == 'متقدم') {
      warnings.add('اختيار «متقدم» يصف الخبرة ولا يمثل تصريحًا تلقائيًا باستخدام الشدة القصوى أو المهارات عالية الخطورة.');
    }
    if (!request.partnerAvailable &&
        (request.category.contains('مهار') || request.category.contains('تكتيك'))) {
      warnings.add('لا يتوفر شريك؛ يجب أن تكون المهمة فردية أو يُعاد تصميمها قبل اعتمادها كتدريب مهاري/تكتيكي ثنائي.');
    }
    if (request.availableEquipment.trim().isEmpty) {
      warnings.add('لم تُحدد الأدوات المتاحة؛ افترض النظام عدم استخدام أدوات ولا يجوز إضافة أداة غير متاحة.');
    }

    final exercise = <String, Object?>{
      'name': request.name.trim().isEmpty ? 'تدريب مولّد: ${request.targetCapacity.trim()}' : request.name.trim(),
      'category': request.category.trim(),
      'target_capacities': request.targetCapacity.trim(),
      'objective': request.objective.trim(),
      'age_group': request.ageGroup,
      'training_level': request.experienceLevel,
      'wrestling_style': request.wrestlingStyle,
      'task_description': request.taskDescription.trim(),
      'equipment': request.availableEquipment.trim().isEmpty ? 'بدون أدوات' : request.availableEquipment.trim(),
      'partner_available': request.partnerAvailable,
      'allocated_seconds': request.allocatedSeconds,
      'generation_origin': 'ai_generated_draft',
      'evidence_class': 'experimental_proposed',
      'dose_basis': 'not_established',
      'dose_status': 'requires_scientific_calibration',
      'scientific_review_status': 'pending',
      'coach_approval_status': 'pending',
      'catalog_status': 'draft_not_in_catalog',
      'requires_coach_approval': true,
      'requires_scientific_review': true,
      'dose_note': 'لم يُعثر على بروتوكول مباشر لهذا التدريب المولّد. لا تُعرض جرعة رقمية باعتبارها منشورة؛ تُحدد بعد مراجعة المهمة ومصدر قريب أو تقنين علمي معلل.',
      'safety_note': 'راجع وصف المهمة، ملاءمتها للفئة ومستوى الخبرة، الأدوات والشريك، التدرج والتراجع، وموانع التنفيذ قبل الاعتماد.',
    };

    return GeneratedExerciseProposal(
      status: 'generated_draft',
      exercise: exercise,
      missingInformation: const [],
      warnings: warnings,
    );
  }
}
