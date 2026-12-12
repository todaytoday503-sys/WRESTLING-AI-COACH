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
    String trainingMethod = 'فتري منخفض الشدة',
    String trainingLevel = 'غير محدد',
    double? averageExperienceYears,
    String experienceContextNote = 'بيانات الخبرة التدريبية غير متاحة.',
    bool hasAssessmentData = false,
  }) {
    if (timeBudgetSeconds < 8) return null;

    final category = exercise['category']?.toString() ?? '';
    final target = exercise['target_capacities']?.toString() ?? '';
    final technicalFocus = exercise['technical_focus']?.toString() ?? '';
    final text = '$category $target $technicalFocus';
    final isBeginners = ageGroup.contains('براعم');
    final isYouth = isBeginners || ageGroup.contains('ناشئين');
    // Functional wrestling tasks are routed by their existing technical-focus
    // metadata; the category alone is not enough to prescribe a task model.
    final isTactical = category == 'تدريبات تكتيكية' ||
        text.contains('تكتيك') || text.contains('قرار') ||
        (category == 'تدريبات وظيفية' &&
            (technicalFocus.contains('إدارة المسافة') ||
             technicalFocus.contains('سرعة الاستجابة')));
    final isSkill = category == 'مهارات فنية' ||
        text.contains('مهاري') || text.contains('مهارة') ||
        (category == 'تدريبات وظيفية' &&
            technicalFocus.trim().isNotEmpty && !isTactical);
    final isSpeedPower = text.contains('سرعة') || text.contains('قدرة') ||
        text.contains('انفجارية') || text.contains('قوة مميزة بالسرعة');
    final isStrength = text.contains('قوة') && !isSpeedPower;
    final isEndurance = text.contains('تحمل') || text.contains('مقاومة التعب');
    final isAgility = text.contains('رشاقة') || text.contains('توافق') ||
        text.contains('اتزان') || text.contains('مرونة');

    // A coach-entered exercise-library intensity takes precedence over the
    // weekly unit target. If it is absent, the unit target is only a fallback
    // proposal and must not be counted as independent evidence of unit load.
    final libraryIntensity = exercise['recommended_intensity']?.toString().trim();
    final libraryRequestsMaximum = libraryIntensity == 'قصوى';
    // A library entry must never bypass the planner's age, level and
    // period-based maximum-load gate. The planner only passes "أقصى" after
    // that gate has been satisfied for this unit.
    final maximumAllowedForThisUnit =
        unitIntensity == 'أقصى' || unitIntensity == 'قصوى';
    final hasLibraryIntensity = libraryIntensity != null &&
        libraryIntensity.isNotEmpty &&
        libraryIntensity != 'اختر الشدة' &&
        (!libraryRequestsMaximum || maximumAllowedForThisUnit);
    final effectiveIntensity = hasLibraryIntensity
        ? switch (libraryIntensity) {
            'قصوى' => 'أقصى',
            'مرتفعة' => 'أقل من الأقصى',
            'متوسطة' => 'متوسط',
            'منخفضة' => 'خفيف',
            _ => unitIntensity,
          }
        : unitIntensity;

    var preferredSets = 3;
    var preferredReps = 6;
    var preferredRest = 60;
    var intensity = effectiveIntensity;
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

    final noviceExperience = trainingLevel == 'مبتدئ' ||
        (averageExperienceYears != null && averageExperienceYears < 1);
    if (isBeginners || noviceExperience) {
      preferredSets = preferredSets.clamp(1, 2).toInt();
      // Conservative youth resistance starting point. The repetition range
      // follows general youth resistance guidance; it is not a wrestling-
      // specific dose and remains a proposal pending review.
      if (isStrength) preferredReps = 8;
      if (isSpeedPower) preferredRest = preferredRest < 60 ? 60 : preferredRest;
    }
    if (effectiveIntensity == 'أقصى' || effectiveIntensity == 'قصوى') {
      intensity = isBeginners
          ? 'أقصى غير معتمد تلقائيًا للبراعم؛ يلزم تعديل الحمل'
          : trainingLevel == 'متقدم'
              ? 'أقصى مقترح (90–100%)؛ اعتماد المدرب ومراجعة الجاهزية مطلوبان'
              : 'أقل من الأقصى مقترح بدلًا من الأقصى لعدم اختيار مستوى متقدم';
    } else if (effectiveIntensity == 'أقل من الأقصى' ||
        effectiveIntensity == 'عالي' || effectiveIntensity == 'مرتفعة') {
      intensity = 'أقل من الأقصى مقترح (75–90%)';
    } else if (effectiveIntensity == 'متوسط' || effectiveIntensity == 'متوسطة') {
      intensity = 'متوسط مقترح (50–أقل من 75%)';
    } else if (effectiveIntensity == 'خفيف' || effectiveIntensity == 'منخفض' ||
        effectiveIntensity == 'منخفضة') {
      intensity = 'خفيف مقترح (35–50%)';
    } else if (effectiveIntensity == 'راحة إيجابية') {
      intensity = 'راحة إيجابية (<30%)';
    } else {
      intensity = 'راحة إيجابية (<30%)';
    }

    final isWarmup = section == 'الإحماء';
    final isCooldown = section == 'التهدئة';
    final isPercentageBasedExercise = const {
      'قدرات بدنية عامة',
      'قدرات بدنية خاصة',
    }.contains(category);
    if (!isWarmup && !isCooldown && !isPercentageBasedExercise) {
      intensity = _qualitativeIntensityLabel(effectiveIntensity);
    }
    // The coach-selected method governs the main section only. Warm-up and
    // cool-down retain their own low-load physiological purpose.
    if (!isWarmup && !isCooldown) {
      switch (trainingMethod) {
        case 'مستمر':
          preferredSets = 1;
          preferredReps = 1;
          preferredRest = 0;
          break;
        case 'فتري منخفض الشدة':
          preferredSets = 3;
          preferredReps = 1;
          preferredRest = 30;
          break;
        case 'فتري مرتفع الشدة':
          preferredSets = 4;
          preferredReps = 1;
          preferredRest = 60;
          break;
        case 'تكراري':
          preferredSets = 3;
          preferredReps = 3;
          preferredRest = 90;
          break;
        case 'تنافسي':
          preferredSets = 3;
          preferredReps = 1;
          preferredRest = 45;
          break;
        case 'مواقف مقيدة':
          preferredSets = 3;
          preferredReps = 1;
          preferredRest = 45;
          break;
      }
    }
    final isLightLoad = effectiveIntensity == 'خفيف' ||
        effectiveIntensity == 'منخفض' || effectiveIntensity == 'منخفضة';
    final isActiveRecovery = effectiveIntensity == 'راحة إيجابية';
    if (!isWarmup && !isCooldown && trainingMethod != 'مستمر' &&
        (isBeginners || (averageExperienceYears != null && averageExperienceYears < 1))) {
      preferredSets = 2;
    }
    // Reduce the dose during the lower grades of the planned recovery wave.
    // These are transparent scheduling adjustments, not published wrestling doses.
    if (!isWarmup && !isCooldown && isLightLoad) {
      preferredSets = 2;
      preferredReps = 1;
      preferredRest = 45;
    }
    if (!isWarmup && !isCooldown && isActiveRecovery) {
      preferredSets = 1;
      preferredReps = 1;
      preferredRest = 0;
    }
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

    // Re-apply the youth/novice set ceiling after training-method and wave
    // overrides, which may otherwise restore a generic three-set template.
    if (!isWarmup && !isCooldown && isYouth &&
        (isBeginners || noviceExperience)) {
      preferredSets = preferredSets.clamp(1, 2).toInt();
    }

    // Find an exact integer-second prescription. Rest between sets is counted
    // only between sets (sets - 1). Inter-repetition rest is explicitly zero
    // in this proposal; it is not silently omitted from the arithmetic.
    final restOptions = (isCooldown || isActiveRecovery)
        ? <int>[0]
        : isWarmup
            ? <int>[preferredRest, 10, 5, 0]
            : <int>[preferredRest, 60, 45, 30, 20, 10, 0];
    final minimumSets = !isWarmup && !isCooldown && !isActiveRecovery &&
            trainingMethod != 'مستمر'
        ? 2
        : 1;
    for (var sets = preferredSets; sets >= minimumSets; sets--) {
      List<int> rests;
      if (isWarmup || isCooldown || isActiveRecovery || trainingMethod == 'مستمر') {
        rests = sets == 1 ? <int>[0] : restOptions;
      } else {
        final maxRest = (timeBudgetSeconds / (sets - 1)).floor();
        rests = List<int>.generate(
          maxRest.clamp(0, 180).toInt() + 1,
          (index) => index,
        );
        final targetRatio = switch (trainingMethod) {
          'فتري منخفض الشدة' => 0.75,
          'فتري مرتفع الشدة' => 1.5,
          'تكراري' => 3.0,
          'تنافسي' => 1.0,
          'مواقف مقيدة' => 1.0,
          _ => 1.0,
        };
        rests.sort((a, b) {
          final activeA = timeBudgetSeconds - ((sets - 1) * a);
          final activeB = timeBudgetSeconds - ((sets - 1) * b);
          final workA = activeA > 0 && activeA % sets == 0
              ? activeA ~/ sets
              : 0;
          final workB = activeB > 0 && activeB % sets == 0
              ? activeB ~/ sets
              : 0;
          final ratioA = workA == 0 ? 999.0 : a / workA;
          final ratioB = workB == 0 ? 999.0 : b / workB;
          return (ratioA - targetRatio).abs()
              .compareTo((ratioB - targetRatio).abs());
        });
      }
      for (final restBetweenSets in rests.toSet()) {
        final activeBudget = timeBudgetSeconds -
            ((sets - 1) * restBetweenSets);
        if (activeBudget <= 0 || activeBudget % sets != 0) continue;
        final workPerSet = activeBudget ~/ sets;
        if (workPerSet < 8) continue;
        if (!isWarmup && !isCooldown && !isLightLoad && !isActiveRecovery && trainingMethod != 'مستمر') {
          final ratio = restBetweenSets / workPerSet;
          final validRatio = switch (trainingMethod) {
            'فتري منخفض الشدة' => ratio >= 0.5 && ratio <= 1.0,
            'فتري مرتفع الشدة' => ratio >= 1.0 && ratio <= 2.0,
            'تكراري' => ratio >= 2.0 && ratio <= 5.0,
            'تنافسي' => ratio >= 0.5 && ratio <= 1.5,
            'مواقف مقيدة' => ratio >= 0.5 && ratio <= 1.5,
            _ => false,
          };
          if (!validRatio) continue;
        }

            final usesRepetitionCount = isStrength || isSpeedPower ||
            isAgility || isEndurance || trainingMethod == 'تكراري';
        final repOptions = (!isWarmup && !isCooldown && usesRepetitionCount)
            ? <int>[
                preferredReps, 12, 10, 8, 6, 5, 4, 3, 2, 1,
              ].toSet().toList()
            : <int>[1];
        for (final repsCount in repOptions) {
          if (repsCount < 1 || workPerSet % repsCount != 0) continue;
          final repWorkSeconds = workPerSet ~/ repsCount;
          if (repWorkSeconds < 2) continue;
          final total = sets * workPerSet +
              (sets - 1) * restBetweenSets;
          if (total != timeBudgetSeconds) continue;

          final taskModel = isSkill
              ? (trainingMethod == 'تنافسي' ? 'live_wrestling' : 'technical_skill')
              : isTactical
                  ? (trainingMethod == 'تنافسي' ? 'live_wrestling' : 'tactical_scenario')
                  : null;
          final repsLabel = taskModel != null
              ? trainingMethod == 'تنافسي'
                  ? 'جولة مصارعة موقفية لمدة $workPerSet ثانية؛ تُسجل المحاولات والقرارات وجودة التنفيذ منفصلة'
                  : trainingMethod == 'مواقف مقيدة'
                      ? 'مهمة فنية/تكتيكية مقيدة لمدة $workPerSet ثانية؛ لا يُفترض عدد محاولات مسبق'
                      : 'فترة ممارسة فنية/تكتيكية لمدة $workPerSet ثانية؛ عدد المحاولات الفعلية يُسجل أثناء التنفيذ'
              : trainingMethod == 'مستمر' && !isWarmup && !isCooldown
                  ? 'أداء مستمر لمدة $workPerSet ثانية'
                  : trainingMethod == 'تنافسي' && !isWarmup && !isCooldown
                      ? 'جولة موقف تنافسي لمدة $repWorkSeconds ثانية'
                      : trainingMethod == 'مواقف مقيدة' && !isWarmup && !isCooldown
                          ? 'مهمة مقيدة لمدة $repWorkSeconds ثانية'
                          : '$repsCount تكرارات × $repWorkSeconds ثانية'
                              ' (راحة بين التكرارات: 0 ثانية)';
          return <String, Object?>{
            'sets': sets,
            'reps': repsLabel,
            'reps_count': taskModel == null ? repsCount : null,
            'rep_work_seconds': taskModel == null ? repWorkSeconds : null,
            'dose_model': taskModel,
            'task_attempts_planned': null,
            'task_attempts_completed': null,
            'task_successful_attempts': null,
            'task_quality_score': null,
            'task_decision_opportunities': null,
            'task_appropriate_decisions': null,
            'task_successful_actions': null,
            'task_quality_criteria': null,
            'task_partner_resistance': null,
            'task_variability': null,
            'task_constraints': null,
            'task_feedback_frequency': null,
            'live_bout_duration_seconds': null,
            'live_bout_count': null,
            'live_bout_recovery_seconds': null,
            'task_progression_criteria': null,
            'task_regression_criteria': null,
            'task_dose_note': taskModel == 'technical_skill'
                ? 'تُقاس الجرعة بالمحاولات المكتملة وجودة التنفيذ ومقاومة الشريك. عدد المحاولات المستهدف غير محدد ما لم يقرره المدرب أو يثبته بروتوكول مطابق.'
                : taskModel == 'tactical_scenario'
                    ? 'تُقاس الجرعة بفرص اتخاذ القرار ودقته ونجاح التصرف والقيود المستخدمة. لا تُعاملها كتكرارات بدنية تلقائيًا.'
                    : taskModel == 'live_wrestling'
                        ? 'تُقاس الجرعة بالتعرض للمنازلات الموقفية وزمنها والراحة والمقاومة. هذه ليست جرعة مباراة معيارية مثبتة.'
                        : null,
            'work_seconds': workPerSet,
            'rest_seconds': restBetweenSets,
            'rest_between_sets_seconds': restBetweenSets,
            'rest_between_reps_seconds': 0,
            'intensity': intensity,
            'dose_intensity_source': isWarmup || isCooldown
                ? 'section_default'
                : hasLibraryIntensity && !(libraryRequestsMaximum &&
                    (isBeginners || trainingLevel != 'متقدم'))
                    ? 'library_recorded_intensity'
                    : libraryRequestsMaximum && hasLibraryIntensity
                        ? 'eligibility_adjusted_library_intensity'
                        : 'unit_target_fallback',
            'dose_intensity_source_note': isWarmup || isCooldown
                ? 'شدة الإحماء أو التهدئة محددة بطبيعة الجزء، ولا تستند إلى شدة الجزء الرئيسي.'
                : libraryRequestsMaximum && !maximumAllowedForThisUnit
                    ? 'لم تُطبق الشدة القصوى المسجلة في المكتبة لأن تخطيط هذه الوحدة لا يسمح بالحمل الأقصى؛ استُخدم هدف شدة الوحدة بدلًا منها.'
                    : libraryRequestsMaximum && (isBeginners || trainingLevel != 'متقدم')
                        ? 'عُدلت الشدة القصوى المسجلة وفق قيد أهلية الفئة أو المستوى؛ لا تُعامل القيمة المعدلة كشدة مستقلة مسجلة.'
                        : hasLibraryIntensity
                            ? 'استُخدمت الشدة المسجلة في بطاقة التدريب؛ تسجيلها لا يعني أنها موثقة علميًا، ويلزم مراجعة المدرب ودليل الجرعة وملاءمتها للسياق.'
                            : 'لم تُسجل شدة مستقلة لهذا التدريب؛ استُخدم هدف شدة الوحدة كقيمة احتياطية، لذلك لا تُعد هذه الجرعة دليلًا مستقلًا على شدة الوحدة.',
            'density': 'عمل $workPerSet ثانية لكل مجموعة مقابل راحة $restBetweenSets ثانية بين المجموعات',
            'total_seconds': total,
            'dose_basis': 'rule_based_generated_proposal',
            'age_group_context': ageGroup,
            'dose_age_adjustment_note': isBeginners
                ? 'تم تقييد المجموعات إلى 1–2، واستخدام 8 تكرارات مبدئيًا في تدريبات القوة؛ هذا تكييف عام محافظ وليس بروتوكولًا خاصًا بالمصارعة أو حكمًا نهائيًا على النضج.'
                : noviceExperience
                    ? 'تم تقييد المجموعات إلى 1–2 بسبب مستوى/خبرة التدريب المبتدئة، مع 8 تكرارات مبدئيًا في تدريبات القوة؛ الخبرة الفنية أهم من العمر وحده.'
                    : 'جرعة الناشئين تتحدد أيضًا بمستوى الخبرة والكفاءة الفنية؛ لا تُرفع الجرعة لمجرد الفئة العمرية.' ,
            'dose_evidence_class': 'experimental_proposed',
            'dose_has_direct_source_protocol': false,
            'dose_label': 'جرعة تجريبية مقترحة آليًا؛ لم يُعثر على بروتوكول منشور مطابق لهذا التدريب والجرعة.',
            'dose_evidence_note': 'قد تدعم المراجع المرتبطة مبادئ عامة أو نوع التدريب، لكنها لا تثبت هذه المجموعات والتكرارات والراحة بوصفها جرعة مباشرة لهذا التدريب. يلزم تقييم المدرب والتحقق التطبيقي.',
            'exercise_evidence_class': exercise['evidence_class']?.toString() ?? 'unverified',
            'exercise_evidence_note': exercise['evidence_note']?.toString() ?? 'لا توجد ملاحظة دليل مرتبطة بهذا المدخل.',
            'source_title': exercise['source_title'],
            'source_author': exercise['source_author'],
            'source_year': exercise['source_year'],
            'source_page': exercise['source_page'],
            'source_url': exercise['source_url'],
            'section': section,
            'training_method': isWarmup
                ? 'إحماء تدريجي'
                : isCooldown
                    ? 'تهدئة واستشفاء'
                    : trainingMethod,
            'training_method_note': isWarmup || isCooldown
                ? 'الطريقة المختارة لا تغيّر طبيعة الإحماء أو التهدئة.'
                : _methodNote(trainingMethod),
            'training_level_context': trainingLevel,
            'average_experience_years': averageExperienceYears,
            'experience_context_note': experienceContextNote,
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

  static String _qualitativeIntensityLabel(String intensity) {
    if (intensity == 'أقصى' || intensity == 'قصوى') {
      return 'جهد تنفيذ مرتفع جدًا مقترح نوعيًا؛ لا يُحوّل إلى نسبة مئوية';
    }
    if (intensity == 'أقل من الأقصى' || intensity == 'عالي' ||
        intensity == 'مرتفعة') {
      return 'جهد تنفيذ مرتفع مقترح نوعيًا؛ لا يُحوّل إلى نسبة مئوية';
    }
    if (intensity == 'متوسط' || intensity == 'متوسطة') {
      return 'جهد تنفيذ متوسط مقترح نوعيًا؛ لا يُحوّل إلى نسبة مئوية';
    }
    if (intensity == 'خفيف' || intensity == 'منخفض' ||
        intensity == 'منخفضة') {
      return 'جهد تنفيذ منخفض مقترح نوعيًا؛ لا يُحوّل إلى نسبة مئوية';
    }
    return 'جهد استشفائي منخفض جدًا مقترح نوعيًا؛ لا يُحوّل إلى نسبة مئوية';
  }

  static String _methodNote(String method) {
    switch (method) {
      case 'مستمر':
        return 'أداء متصل دون فواصل عمل/راحة داخلية.';
      case 'فتري منخفض الشدة':
        return 'فترات عمل متوسطة/منخفضة تتخللها راحة نسبية أقصر أو مقاربة للعمل.';
      case 'فتري مرتفع الشدة':
        return 'فترات عمل مرتفعة الشدة تتخللها راحة أطول نسبيًا لضبط جودة الأداء.';
      case 'تكراري':
        return 'تكرارات قليلة نسبيًا مع راحة أطول لاستعادة القدرة على الأداء.';
      case 'تنافسي':
        return 'جولات موقف تنافسي قصيرة نسبيًا مع راحة محددة بين الجولات.';
      case 'مواقف مقيدة':
        return 'مهام مصارعة ذات قيود محددة على المساحة أو الخيارات أو شروط بدء الموقف؛ يحدد المدرب القيد الفني.';
      default:
        return 'تنظيم جرعة قائم على اختيار المدرب.';
    }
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
