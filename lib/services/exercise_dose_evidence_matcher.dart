import '../models/athlete.dart';

/// Strictly screens published exercise-dose records for contextual fit.
/// It never converts a study dose into a prescription or relaxes missing
/// population fields. Only doubly approved direct protocols can be eligible.
class ExerciseDoseEvidenceMatcher {
  static Map<String, Object?> assess({
    required Athlete athlete,
    required int exerciseId,
    required List<Map<String, Object?>> records,
    DateTime? referenceDate,
  }) {
    final age = _ageOn(athlete.birthDate, referenceDate ?? DateTime.now());
    final linked = records.where((r) =>
        (r['exercise_id'] as num?)?.toInt() == exerciseId).toList();

    final eligible = <Map<String, Object?>>[];
    final excluded = <Map<String, Object?>>[];

    for (final record in linked) {
      final reasons = <String>[];
      final doseClass = record['dose_class']?.toString() ?? '';
      if (doseClass != 'direct_protocol') {
        reasons.add('السجل ليس جرعة مباشرة منشورة لهذا التدريب.');
      }
      final scientificStatus = record['review_status']?.toString();
      if (!{'approved', 'scientifically_reviewed'}.contains(scientificStatus)) {
        reasons.add('المراجعة العلمية لم تعتمد السجل بعد.');
      }
      final coachStatus = record['coach_approval_status']?.toString();
      if (!{'approved', 'coach_approved'}.contains(coachStatus)) {
        reasons.add('اعتماد المدرب لم يكتمل.');
      }

      final minAge = (record['age_min'] as num?)?.toDouble();
      final maxAge = (record['age_max'] as num?)?.toDouble();
      if (age == null) {
        reasons.add('تاريخ ميلاد اللاعب غير متاح؛ تعذر التحقق من العمر الفعلي.');
      } else if ((minAge != null && age < minAge) ||
          (maxAge != null && age > maxAge)) {
        reasons.add('عمر اللاعب خارج نطاق العينة المنشور.');
      } else if (minAge == null || maxAge == null) {
        reasons.add('نطاق العمر المنشور غير مكتمل؛ لا يمكن إثبات المطابقة العمرية.');
      }

      final sourceSex = _sexKey(record['sex']);
      final athleteSex = _sexKey(athlete.sex);
      if (sourceSex != null && athleteSex == null) {
        reasons.add('جنس العينة محدد، بينما جنس اللاعب غير مسجل في ملفه.');
      } else if (sourceSex != null && athleteSex != null && sourceSex != athleteSex) {
        reasons.add('جنس عينة الدراسة لا يطابق جنس اللاعب.');
      }

      final sourceStyle = _styleKey(record['wrestling_style']);
      final athleteStyle = _styleKey(athlete.wrestlingStyle);
      if (sourceStyle == null) {
        reasons.add('أسلوب المصارعة في الدراسة غير محدد؛ لا تُنسب الجرعة لأسلوب اللاعب.');
      } else if (sourceStyle != 'both' && sourceStyle != athleteStyle) {
        reasons.add('أسلوب المصارعة في الدراسة لا يطابق أسلوب اللاعب.');
      }

      final sourceLevel = _normal(record['training_level']);
      if (sourceLevel.isNotEmpty && sourceLevel != 'غير محدد' &&
          sourceLevel != 'غير مذكور' &&
          sourceLevel != athlete.trainingLevel) {
        reasons.add('تصنيف مستوى العينة لا يطابق تصنيف مستوى اللاعب؛ لا تتم ترجمة التصنيفات تلقائيًا.');
      }

      final minExperience =
          (record['training_age_years_min'] as num?)?.toDouble();
      final maxExperience =
          (record['training_age_years_max'] as num?)?.toDouble();
      if (minExperience != null || maxExperience != null) {
        final experience = athlete.trainingExperienceYears;
        if (experience == null) {
          reasons.add('سنوات الخبرة التدريبية غير مسجلة؛ تعذر التحقق من نطاق خبرة العينة.');
        } else if ((minExperience != null && experience < minExperience) ||
            (maxExperience != null && experience > maxExperience)) {
          reasons.add('خبرة اللاعب خارج نطاق الخبرة المنشور للعينة.');
        }
      }

      final result = <String, Object?>{
        ...record,
        'athlete_age_years': age,
        'match_status': reasons.isEmpty ? 'eligible_context_only' : 'not_matched',
        'match_reasons': reasons,
        'dose_is_prescription': false,
      };
      if (reasons.isEmpty) {
        eligible.add(result);
      } else {
        excluded.add(result);
      }
    }

    return {
      'eligible_records': eligible,
      'excluded_records': excluded,
      'linked_record_count': linked.length,
      'athlete_age_years': age,
      'sex_match_available': athlete.sex != null && athlete.sex!.trim().isNotEmpty,
      'note': 'المطابقة السياقية لا تعني اعتماد الجرعة أو نقلها تلقائيًا؛ يلزم فحص المصدر وحدود التطبيق واعتماد المدرب.',
    };
  }

  static String _normal(Object? value) => value?.toString().trim() ?? '';

  /// Normalize only explicit style synonyms. Unknown labels remain unknown;
  /// a source marked for both styles can match either athlete style.
  static String? _styleKey(Object? value) {
    final normalized = _normal(value).toLowerCase().replaceAll(' ', '');
    if (normalized.isEmpty ||
        ['غيرمحدد', 'غيرمذكور', 'notreported', 'unspecified'].contains(normalized)) {
      return null;
    }
    if (['حرة', 'المصارعةالحرة', 'freestyle', 'free-style'].contains(normalized)) {
      return 'freestyle';
    }
    if (['رومانية', 'المصارعةالرومانية', 'greco-roman', 'grecoroman'].contains(normalized)) {
      return 'greco_roman';
    }
    if (['كلاهما', 'الحرةوالرومانية', 'both', 'freestyleandgreco-roman'].contains(normalized)) {
      return 'both';
    }
    return 'unknown:$normalized';
  }

  static String? _sexKey(Object? value) {
    final normalized = _normal(value).toLowerCase();
    if (normalized.isEmpty || normalized == 'غير محدد' || normalized == 'غير مذكور' || normalized == 'not reported' || normalized == 'unspecified') return null;
    // Evidence records preserve the wording used by the source population
    // (e.g. "ذكور"/"إناث"), while athlete profiles use singular labels.
    // Normalize only unambiguous grammatical/English equivalents.
    if (['ذكر', 'ذكور', 'رجل', 'رجال', 'male', 'm'].contains(normalized)) return 'male';
    if (['أنثى', 'انثى', 'إناث', 'اناث', 'امرأة', 'نساء', 'female', 'f'].contains(normalized)) return 'female';
    return 'unknown:$normalized';
  }

  static double? _ageOn(String? birthDate, DateTime date) {
    if (birthDate == null || birthDate.trim().isEmpty) return null;
    final birth = DateTime.tryParse(birthDate.trim());
    if (birth == null || birth.isAfter(date)) return null;
    var years = date.year - birth.year;
    if (date.month < birth.month ||
        (date.month == birth.month && date.day < birth.day)) {
      years--;
    }
    return years.toDouble();
  }
}
