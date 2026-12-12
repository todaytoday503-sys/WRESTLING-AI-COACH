import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/models/athlete.dart';
import 'package:wrestling_ai_coach/services/exercise_dose_evidence_matcher.dart';

void main() {
  final athlete = Athlete(
    id: 7,
    name: 'لاعب اختبار',
    birthDate: '2010-06-15',
    trainingExperienceYears: 4,
    createdAt: '2026-01-01',
    wrestlingStyle: 'حرة',
    trainingLevel: 'متقدم',
  );

  Map<String, Object?> evidence({
    String sex = 'غير محدد',
    String style = 'حرة',
    String review = 'approved',
    String coach = 'approved',
    String doseClass = 'direct_protocol',
    double minAge = 13,
    double maxAge = 17,
  }) => {
    'exercise_id': 22,
    'dose_class': doseClass,
    'age_min': minAge,
    'age_max': maxAge,
    'sex': sex,
    'wrestling_style': style,
    'training_age_years_min': 3,
    'training_age_years_max': 6,
    'review_status': review,
    'coach_approval_status': coach,
    'sets': 4,
    'reps': '15',
  };

  test('allows only approved direct record within known context', () {
    final result = ExerciseDoseEvidenceMatcher.assess(
      athlete: athlete,
      exerciseId: 22,
      records: [evidence()],
      referenceDate: DateTime(2026, 12, 11),
    );
    final matches = result['eligible_records'] as List;
    expect(matches, hasLength(1));
    expect(matches.single['dose_is_prescription'], isFalse);
  });

  test('blocks sex-specific study when athlete sex is unavailable', () {
    final result = ExerciseDoseEvidenceMatcher.assess(
      athlete: athlete,
      exerciseId: 22,
      records: [evidence(sex: 'ذكر')],
      referenceDate: DateTime(2026, 12, 11),
    );
    expect(result['eligible_records'], isEmpty);
    expect(result['excluded_records'], hasLength(1));
  });

  test('matches explicitly reported sex only when athlete sex agrees', () {
    final male = Athlete(
      id: 9, name: 'لاعب', birthDate: '2010-06-15',
      trainingExperienceYears: 4, createdAt: '2026-01-01',
      wrestlingStyle: 'حرة', trainingLevel: 'متقدم', sex: 'ذكر',
    );
    final matching = ExerciseDoseEvidenceMatcher.assess(
      athlete: male, exerciseId: 22, records: [evidence(sex: 'male')],
      referenceDate: DateTime(2026, 12, 11),
    );
    expect(matching['eligible_records'], hasLength(1));

    final mismatching = ExerciseDoseEvidenceMatcher.assess(
      athlete: male, exerciseId: 22, records: [evidence(sex: 'female')],
      referenceDate: DateTime(2026, 12, 11),
    );
    expect(mismatching['eligible_records'], isEmpty);
    expect(mismatching['excluded_records'], hasLength(1));
  });

  test('accepts the review labels already used by the evidence library', () {
    final male = Athlete(
      id: 12, name: 'لاعب', birthDate: '2010-06-15',
      trainingExperienceYears: 4, createdAt: '2026-01-01',
      wrestlingStyle: 'حرة', trainingLevel: 'متقدم', sex: 'ذكر',
    );
    final record = evidence(sex: 'ذكور')
      ..['review_status'] = 'scientifically_reviewed'
      ..['coach_approval_status'] = 'coach_approved';
    final result = ExerciseDoseEvidenceMatcher.assess(
      athlete: male, exerciseId: 22, records: [record],
      referenceDate: DateTime(2026, 12, 11),
    );
    expect(result['eligible_records'], hasLength(1));
  });

  test('normalizes Arabic plural sex labels used in study populations', () {
    final male = Athlete(
      id: 10, name: 'لاعب', birthDate: '2010-06-15',
      trainingExperienceYears: 4, createdAt: '2026-01-01',
      wrestlingStyle: 'حرة', trainingLevel: 'متقدم', sex: 'ذكر',
    );
    final female = Athlete(
      id: 11, name: 'لاعبة', birthDate: '2010-06-15',
      trainingExperienceYears: 4, createdAt: '2026-01-01',
      wrestlingStyle: 'حرة', trainingLevel: 'متقدم', sex: 'أنثى',
    );
    final maleResult = ExerciseDoseEvidenceMatcher.assess(
      athlete: male, exerciseId: 22, records: [evidence(sex: 'ذكور')],
      referenceDate: DateTime(2026, 12, 11),
    );
    final femaleResult = ExerciseDoseEvidenceMatcher.assess(
      athlete: female, exerciseId: 22, records: [evidence(sex: 'إناث')],
      referenceDate: DateTime(2026, 12, 11),
    );
    expect(maleResult['eligible_records'], hasLength(1));
    expect(femaleResult['eligible_records'], hasLength(1));
  });

  test('blocks unapproved, inferred, wrong-style and age-mismatched records', () {
    final result = ExerciseDoseEvidenceMatcher.assess(
      athlete: athlete,
      exerciseId: 22,
      records: [
        evidence(review: 'pending_scientific_review'),
        evidence(doseClass: 'scientifically_inferred'),
        evidence(style: 'رومانية'),
        evidence(minAge: 18, maxAge: 23),
      ],
      referenceDate: DateTime(2026, 12, 11),
    );
    expect(result['eligible_records'], isEmpty);
    expect(result['excluded_records'], hasLength(4));
  });

  test('normalizes explicit freestyle and Greco-Roman style synonyms', () {
    final freestyle = ExerciseDoseEvidenceMatcher.assess(
      athlete: athlete,
      exerciseId: 22,
      records: [evidence(style: 'المصارعة الحرة')],
      referenceDate: DateTime(2026, 12, 11),
    );
    expect(freestyle['eligible_records'], hasLength(1));

    final grecoAthlete = Athlete(
      id: 13, name: 'روماني', birthDate: '2010-06-15',
      trainingExperienceYears: 4, createdAt: '2026-01-01',
      wrestlingStyle: 'رومانية', trainingLevel: 'متقدم', sex: 'ذكر',
    );
    final greco = ExerciseDoseEvidenceMatcher.assess(
      athlete: grecoAthlete,
      exerciseId: 22,
      records: [evidence(style: 'المصارعة الرومانية', sex: 'ذكور')],
      referenceDate: DateTime(2026, 12, 11),
    );
    expect(greco['eligible_records'], hasLength(1));
  });

  test('allows an explicitly both-styles protocol but not an unknown style', () {
    final both = ExerciseDoseEvidenceMatcher.assess(
      athlete: athlete,
      exerciseId: 22,
      records: [evidence(style: 'كلاهما')],
      referenceDate: DateTime(2026, 12, 11),
    );
    expect(both['eligible_records'], hasLength(1));

    final unknown = ExerciseDoseEvidenceMatcher.assess(
      athlete: athlete,
      exerciseId: 22,
      records: [evidence(style: 'غير محدد')],
      referenceDate: DateTime(2026, 12, 11),
    );
    expect(unknown['eligible_records'], isEmpty);
  });

  test('does not match when athlete birth date is missing', () {
    final result = ExerciseDoseEvidenceMatcher.assess(
      athlete: Athlete(
        id: 8, name: 'بدون ميلاد', createdAt: '2026-01-01',
        trainingExperienceYears: 4, wrestlingStyle: 'حرة',
      ),
      exerciseId: 22,
      records: [evidence()],
      referenceDate: DateTime(2026, 12, 11),
    );
    expect(result['eligible_records'], isEmpty);
  });
}
