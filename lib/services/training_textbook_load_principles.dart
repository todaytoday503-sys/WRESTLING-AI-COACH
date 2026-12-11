/// Advisory checks derived from *التدريب الرياضي الحديث بين النظرية والتطبيق*.
/// These checks do not generate or overwrite a dose. The book gives broad
/// load-formation principles, not a universal wrestling drill prescription.
class TrainingTextbookLoadPrinciples {
  static Map<String, Object?> review({
    required String objective,
    required String category,
    required String intensity,
    required int sets,
    required int workSeconds,
    required int restSeconds,
    required int allocatedSeconds,
    required String section,
  }) {
    final target = '$objective $category';
    final isEndurance = target.contains('تحمل') || target.contains('مقاومة التعب');
    final isStrengthSpeed = target.contains('قوة') || target.contains('سرعة') ||
        target.contains('قدرة') || target.contains('انفجارية');
    final isMain = section != 'الإحماء' && section != 'التهدئة';
    final totalWork = sets * workSeconds;
    final totalRest = (sets - 1) * restSeconds;
    final elapsed = totalWork + totalRest;
    final notes = <String>[];
    String principle = 'مراجعة عامة لمكونات الحمل';

    if (isMain && isEndurance) {
      principle = 'التحمل: راجع اتساق الحجم والشدة';
      notes.add('الكتاب يربط تنمية التحمل بالحجم الكبير والشدة المتوسطة؛ هذه قاعدة توجيهية للمراجعة وليست وصفة رقمية لهذا التدريب.');
    } else if (isMain && isStrengthSpeed) {
      principle = 'القوة/السرعة: راجع الشدة والحجم';
      notes.add('الكتاب يربط تنمية السرعة أو القوة بالشدة العالية والحجم المتوسط؛ لا يحدد ذلك وحده عدد المجموعات أو التكرارات المناسبة لهذا التدريب.');
    } else {
      notes.add('لم يحدد الكتاب لهذه الفئة من التدريبات علاقة جرعة رقمية مباشرة؛ لا تُستنتج جرعة منشورة من المبدأ العام.');
    }

    notes.add('مكونات المراجعة: الشدة، زمن المثير، التكرارات، والراحة البينية.');
    if (allocatedSeconds > 0 && elapsed != allocatedSeconds) {
      notes.add('تحقق زمني مطلوب: مجموع العمل والراحة المحسوب ($elapsed ثانية) لا يساوي الزمن المخصص ($allocatedSeconds ثانية).');
    }
    if (isMain && intensity.trim().isEmpty) {
      notes.add('الشدة غير محددة؛ يلزم استكمالها قبل اعتماد الجرعة.');
    }

    return <String, Object?>{
      'principle': principle,
      'notes': notes,
      'work_seconds_total': totalWork,
      'rest_seconds_total': totalRest,
      'elapsed_seconds': elapsed,
      'allocated_seconds': allocatedSeconds,
      'is_time_balanced': allocatedSeconds <= 0 || elapsed == allocatedSeconds,
      'source_title': 'التدريب الرياضي الحديث بين النظرية والتطبيق',
      'source_pages': <int>[202, 203, 211, 213, 214],
      'evidence_scope': 'general_load_formation_principle_not_drill_specific_dose',
      'changes_existing_dose': false,
    };
  }
}
