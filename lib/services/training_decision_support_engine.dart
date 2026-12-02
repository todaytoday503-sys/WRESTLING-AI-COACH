import 'dart:convert';

/// Transparent, descriptive decision support for the coach.
/// This is not a predictive model, medical screening tool, or load prescription.
class TrainingDecisionInsight {
  final String category;
  final String title;
  final String detail;
  final String coachPrompt;
  const TrainingDecisionInsight({
    required this.category,
    required this.title,
    required this.detail,
    required this.coachPrompt,
  });
}

class TrainingDecisionSupportEngine {
  static double? _number(Object? value) {
    if (value is num) return value.toDouble();
    if (value == null) return null;
    return double.tryParse(value.toString());
  }

  static String _difference(double current, double previous) {
    final value = current - previous;
    final sign = value > 0 ? '+' : '';
    return '$sign${value.toStringAsFixed(1)}';
  }

  /// Expects weekly rows ordered newest first and source-filtered approved rules.
  /// Every output is a descriptive observation or a prompt for coach review.
  static List<TrainingDecisionInsight> analyze({
    required List<Map<String, Object?>> weeks,
    required List<Map<String, Object?>> latestResponses,
    required List<Map<String, Object?>> approvedRules,
    required Map<int, List<Map<String, Object?>>> ruleSources,
    List<Map<String, Object?>> assessmentRecords = const [],
    List<Map<String, Object?>> approvedMappings = const [],
  }) {
    final insights = <TrainingDecisionInsight>[];
    final latest = weeks.isEmpty ? null : weeks.first;
    final previous = weeks.length < 2 ? null : weeks[1];

    final hasLoad = latest != null &&
        (_number(latest['load_recorded_units']) ?? 0) > 0 &&
        _number(latest['total_load']) != null;
    final hasResponses = latest != null &&
        (_number(latest['response_count']) ?? 0) > 0;

    if (latest == null || !hasLoad || !hasResponses) {
      final missing = <String>[];
      if (latest == null) missing.add('بيانات الأسابيع التدريبية');
      if (!hasLoad) missing.add('تسجيل الحمل الفعلي وRPE');
      if (!hasResponses) missing.add('استجابات المصارع قبل الوحدة وبعدها');
      insights.add(TrainingDecisionInsight(
        category: 'coverage',
        title: 'اكتمال البيانات يحتاج إلى متابعة',
        detail: 'لا تتوافر بعض البيانات اللازمة للقراءة المتكاملة: ${missing.join('، ')}.',
        coachPrompt: 'راجع انتظام التسجيل قبل تفسير التغيرات أو اتخاذ قرار تدريبي.',
      ));
    }

    if (latest != null && previous != null) {
      final comparisons = <String, String>{
        'total_load': 'الحمل الداخلي الأسبوعي',
        'average_rpe': 'متوسط RPE',
        'avg_readiness': 'الاستعداد قبل الوحدة',
        'avg_sleep': 'جودة النوم',
        'avg_mood': 'الحالة المزاجية',
        'avg_post_fatigue': 'تعب ما بعد الوحدة',
        'avg_soreness': 'الألم العضلي',
        'avg_pain': 'الألم الموضعي',
      };
      final observed = <String>[];
      for (final entry in comparisons.entries) {
        final current = _number(latest[entry.key]);
        final prior = _number(previous[entry.key]);
        if (current != null && prior != null) {
          observed.add('${entry.value}: ${_difference(current, prior)}');
        }
      }
      if (observed.isNotEmpty) {
        insights.add(TrainingDecisionInsight(
          category: 'trend',
          title: 'مقارنة وصفية بآخر أسبوع متاح',
          detail: observed.join(' • '),
          coachPrompt: 'افحص هذه الفروق مع سجل التدريبات المنفذة وسياق المصارع؛ لا تفسر الزيادة أو النقصان منفردًا.',
        ));
      }
    }

    final painRows = latestResponses.where((row) =>
      (_number(row['pain_score']) ?? 0) > 0 ||
      (row['symptoms']?.toString().trim().isNotEmpty ?? false)
    ).toList();
    if (painRows.isNotEmpty) {
      final locations = painRows
          .map((row) => row['pain_location']?.toString().trim() ?? '')
          .where((value) => value.isNotEmpty)
          .toSet();
      insights.add(TrainingDecisionInsight(
        category: 'wellbeing',
        title: 'توجد استجابات تتضمن ألمًا أو أعراضًا',
        detail: 'ظهر ذلك في ${painRows.length} من أحدث ${latestResponses.length} سجلات. '
            '${locations.isEmpty ? 'لم يُحدد مكان للألم في السجلات المعروضة.' : 'المواضع المسجلة: ${locations.join('، ')}.'}',
        coachPrompt: 'راجع المصارع مباشرةً، وتحقق من طبيعة الأعراض وسياقها، واطلب تقييمًا صحيًا مختصًا عند الحاجة. لا يصدر التطبيق تشخيصًا أو قرارًا آليًا.',
      ));
    } else if (latestResponses.isNotEmpty) {
      insights.add(const TrainingDecisionInsight(
        category: 'wellbeing',
        title: 'لا يظهر ألم أو وصف أعراض في أحدث السجلات',
        detail: 'هذا وصف للبيانات المدخلة فقط، ولا يثبت غياب الإصابة أو المشكلة الصحية.',
        coachPrompt: 'استمر في سؤال المصارع وتسجيل استجابته بانتظام.',
      ));
    }

    if (assessmentRecords.isNotEmpty) {
      Map<String, Object?> metadataOf(Map<String, Object?> row) {
        try {
          final decoded = jsonDecode(row['values_json']?.toString() ?? '');
          if (decoded is Map) return Map<String, Object?>.from(decoded);
        } catch (_) {}
        return <String, Object?>{};
      }

      bool scopeMatches(Map<String, Object?> mapping, Map<String, Object?> metadata) {
        final mappedAge = mapping['age_group']?.toString() ?? 'براعم وناشئون';
        final recordedAge = (metadata['test_age_group'] ?? metadata['stage'] ?? metadata['age_group'])?.toString();
        final mappedStyle = mapping['wrestling_style']?.toString() ?? 'كلاهما';
        final recordedStyle = (metadata['test_wrestling_style'] ?? metadata['wrestling_style'])?.toString();
        final ageOk = mappedAge == 'براعم وناشئون' || recordedAge == null || recordedAge.isEmpty || mappedAge == recordedAge;
        final styleOk = mappedStyle == 'كلاهما' || recordedStyle == null || recordedStyle.isEmpty || mappedStyle == recordedStyle;
        return ageOk && styleOk;
      }

      final grouped = <String, List<Map<String, Object?>>>{};
      for (final row in assessmentRecords) {
        final name = row['test_name']?.toString().trim() ?? '';
        final unit = row['unit']?.toString().trim() ?? '';
        if (name.isNotEmpty && _number(row['result_value']) != null) {
          grouped.putIfAbsent('$name|$unit', () => []).add(row);
        }
      }
      final interpreted = <String>[];
      var withoutMapping = 0;
      var normativeOnly = 0;
      var descriptiveOnly = 0;
      var protocolMismatch = 0;
      var ambiguousMapping = 0;
      for (final entry in grouped.entries) {
        final history = entry.value
          ..sort((a, b) => (a['recorded_at']?.toString() ?? '')
              .compareTo(b['recorded_at']?.toString() ?? ''));
        final latest = history.last;
        final latestMeta = metadataOf(latest);
        final testName = latest['test_name']?.toString() ?? '';
        final unit = latest['unit']?.toString() ?? '';
        final candidates = approvedMappings.where((mapping) =>
          mapping['test_name']?.toString() == testName &&
          mapping['measurement_unit']?.toString() == unit &&
          scopeMatches(mapping, latestMeta)
        ).toList();
        if (candidates.isEmpty) {
          withoutMapping++;
          continue;
        }
        if (candidates.length != 1) {
          ambiguousMapping++;
          continue;
        }
        final mapping = candidates.single;
        final method = mapping['interpretation_method']?.toString() ?? 'descriptive';
        if (method == 'normative') {
          normativeOnly++;
          continue;
        }
        if (method != 'within_athlete') {
          descriptiveOnly++;
          continue;
        }
        if (history.length < 2) continue;

        final previous = history[history.length - 2];
        final previousMeta = metadataOf(previous);
        final latestProtocol = (latestMeta['protocol'] ?? latestMeta['assessment_context'])?.toString().trim() ?? '';
        final previousProtocol = (previousMeta['protocol'] ?? previousMeta['assessment_context'])?.toString().trim() ?? '';
        final latestConditions = latestMeta['measurement_conditions']?.toString().trim() ?? '';
        final previousConditions = previousMeta['measurement_conditions']?.toString().trim() ?? '';
        final conditionsMatch = (latestConditions.isEmpty && previousConditions.isEmpty) ||
          (latestConditions.isNotEmpty && latestConditions == previousConditions);
        final previousUnit = previous['unit']?.toString().trim() ?? '';
        final sameScope = scopeMatches(mapping, previousMeta) &&
          (latestMeta['stage']?.toString() ?? latestMeta['test_age_group']?.toString() ?? '') ==
            (previousMeta['stage']?.toString() ?? previousMeta['test_age_group']?.toString() ?? '') &&
          (latestMeta['wrestling_style']?.toString() ?? latestMeta['test_wrestling_style']?.toString() ?? '') ==
            (previousMeta['wrestling_style']?.toString() ?? previousMeta['test_wrestling_style']?.toString() ?? '');
        if (latestProtocol.isEmpty || previousProtocol.isEmpty ||
            latestProtocol != previousProtocol || previousUnit != unit || !sameScope || !conditionsMatch) {
          protocolMismatch++;
          continue;
        }

        final current = _number(latest['result_value'])!;
        final previousValue = _number(previous['result_value'])!;
        final delta = current - previousValue;
        final sign = delta > 0 ? '+' : '';
        final capacity = mapping['capacity_name']?.toString() ?? 'عنصر غير محدد';
        interpreted.add('$testName ← $capacity: ${previousValue.toStringAsFixed(2)} إلى ${current.toStringAsFixed(2)} ($sign${delta.toStringAsFixed(2)} $unit)');
      }
      if (interpreted.isNotEmpty) {
        insights.add(TrainingDecisionInsight(
          category: 'assessment',
          title: 'تغيرات وصفية بقياسات متوافقة البروتوكول',
          detail: interpreted.join(' • '),
          coachPrompt: 'عُرض التغير الحسابي داخل المصارع فقط بعد تطابق البروتوكول والوحدة والفئة والأسلوب ووجود ربط واحد معتمد. راجع ظروف القياس وخطأ القياس؛ لا يُعد الفرق وحده دليلًا على تحسن حقيقي أو ضعف.',
        ));
      }
      if (withoutMapping > 0 || normativeOnly > 0 || descriptiveOnly > 0 || protocolMismatch > 0 || ambiguousMapping > 0) {
        insights.add(TrainingDecisionInsight(
          category: 'assessment',
          title: 'قياسات تحتاج استكمال التحقق قبل المقارنة',
          detail: '$withoutMapping اختبار/اختبارات بلا ربط معتمد مطابق، و$normativeOnly ربط معياري بلا معايير مرجعية متاحة، و$descriptiveOnly ربط وصفي لا يسمح بمقارنة تطورية، و$protocolMismatch مقارنة/مقارنات ببروتوكول أو وحدة أو نطاق غير متطابق، و$ambiguousMapping اختبار/اختبارات لها أكثر من ربط معتمد محتمل.',
          coachPrompt: 'راجع تعريف الاختبار وبروتوكوله ونطاق الربط واعتماد المرجع قبل استخدام القياسات في اختيار أهداف التطوير.',
        ));
      }
    }

    final sourceCount = ruleSources.values.fold<int>(
      0, (sum, sources) => sum + sources.length,
    );
    if (approvedRules.isEmpty || sourceCount == 0) {
      insights.add(const TrainingDecisionInsight(
        category: 'evidence',
        title: 'لا توجد إحالات علمية معتمدة كافية للربط',
        detail: 'لم يُعثر على قواعد معتمدة مرتبطة بمصادر وصفحات معتمدة في البيانات المحملة.',
        coachPrompt: 'لا تنشئ توصية تدريبية آلية؛ راجع قاعدة المعرفة وأكمل توثيق المصدر والصفحة ومراجعتها.',
      ));
    } else {
      insights.add(TrainingDecisionInsight(
        category: 'evidence',
        title: 'قاعدة المعرفة المتاحة للمراجعة',
        detail: 'توجد ${approvedRules.length} قاعدة معتمدة و${sourceCount} إحالة مصدرية بصفحات متاحة. لا يعني ذلك أن كل قاعدة تنطبق تلقائيًا على حالة المصارع.',
        coachPrompt: 'افتح القاعدة ومصدرها، ثم تحقق من شروط التطبيق والفئة العمرية قبل الاستفادة منها.',
      ));
    }

    if (insights.isEmpty) {
      insights.add(const TrainingDecisionInsight(
        category: 'coverage',
        title: 'البيانات الحالية لا تكفي لإنتاج ملاحظات',
        detail: 'أضف سجلات حمل واستجابة وقياسات قابلة للمقارنة.',
        coachPrompt: 'استكمل التسجيل ثم أعد التحليل.',
      ));
    }
    return insights;
  }
}
