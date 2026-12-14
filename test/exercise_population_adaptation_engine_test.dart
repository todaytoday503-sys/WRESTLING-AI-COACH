import 'package:flutter_test/flutter_test.dart';
import '../lib/services/exercise_population_adaptation_engine.dart';

void main() {
  group('ExercisePopulationAdaptationEngine', () {
    final baseExercise = <String, Object?>{
      'catalog_key': 'WAC-EX-001',
      'wrestling_style': 'كلاهما',
    };

    test('infers provisional suitability only from an explicit built-in youth age scope', () {
      final inferred = ExercisePopulationAdaptationEngine.inferCatalogSuitability(
        exercise: {
          'age_group': 'براعم وناشئون',
          'safety_notes': 'إشراف مباشر.',
          'regression': 'خفض مدى الحركة.',
          'progression': 'زيادة تعقيد المهمة تدريجيًا.',
        },
        ageGroup: 'براعم',
      );
      expect(inferred, isNotNull);
      expect(inferred!['age_group'], 'براعم');
      expect(inferred['suitability_status'], 'مناسب بشروط');
      expect(inferred['evidence_basis'], 'catalog_age_scope_inference');
      expect(inferred['review_status'], contains('not_scientifically_reviewed'));

      final decision = ExercisePopulationAdaptationEngine.assess(
        exercise: {'wrestling_style': 'كلاهما'},
        ageGroup: 'براعم',
        wrestlingStyle: 'حرة',
        suitability: inferred,
      );
      expect(decision.mayAutoGenerate, isTrue);
      expect(decision.status, 'auto_eligible_conditional');

      expect(
        ExercisePopulationAdaptationEngine.inferCatalogSuitability(
          exercise: {'age_group': 'ناشئين'},
          ageGroup: 'براعم',
        ),
        isNull,
      );
      expect(
        ExercisePopulationAdaptationEngine.inferCatalogSuitability(
          exercise: {'age_group': 'براعم وناشئون'},
          ageGroup: 'فئة 18–20 سنة',
        ),
        isNull,
      );
    });

    test('does not let dose reduction bypass a not-recommended exercise', () {
      final result = ExercisePopulationAdaptationEngine.assess(
        exercise: baseExercise,
        ageGroup: 'براعم',
        wrestlingStyle: 'حرة',
        suitability: {
          'age_group': 'براعم',
          'suitability_status': 'غير موصى به حاليًا',
          'review_status': 'approved',
          'coach_approval_status': 'approved',
          'regression_guidance': 'استخدم بديلًا لا يحمل الرقبة.',
        },
      );
      expect(result.mayAutoGenerate, isFalse);
      expect(result.mayCoachReview, isFalse);
      expect(result.status, 'not_recommended');
    });

    test('keeps pending suitability out of automatic generation but available for review', () {
      final result = ExercisePopulationAdaptationEngine.assess(
        exercise: baseExercise,
        ageGroup: 'ناشئين',
        wrestlingStyle: 'رومانية',
        suitability: {
          'age_group': 'ناشئين',
          'suitability_status': 'مناسب بشروط',
          'review_status': 'pending_scientific_review',
          'coach_approval_status': 'pending_coach_review',
          'prerequisites': 'إشراف مباشر وإتقان الحركة.',
        },
      );
      expect(result.mayAutoGenerate, isTrue);
      expect(result.mayCoachReview, isTrue);
      expect(result.status, 'auto_eligible_conditional');
      expect(result.reasons.join(' '), contains('المراجعة اليدوية اختيارية'));
    });

    test('allows only matching age and style after both approvals', () {
      final result = ExercisePopulationAdaptationEngine.assess(
        exercise: baseExercise,
        ageGroup: 'ناشئين',
        wrestlingStyle: 'حرة',
        suitability: {
          'age_group': 'ناشئين',
          'suitability_status': 'مناسب بشروط',
          'review_status': 'approved',
          'coach_approval_status': 'approved',
          'prerequisites': 'شريك متقارب القوة.',
        },
      );
      expect(result.mayAutoGenerate, isTrue);
      expect(result.status, 'auto_eligible_conditional');
      expect(result.reasons.join(' '), contains('اشتراطات التنفيذ'));
      expect(result.reasons.join(' '), isNot(contains('المراجعة اليدوية اختيارية')));
    });

    test('allows a custom age band only with an exact matching suitability record', () {
      final matching = ExercisePopulationAdaptationEngine.assess(
        exercise: baseExercise,
        ageGroup: 'فئة 18–20 سنة',
        wrestlingStyle: 'حرة',
        suitability: {
          'age_group': 'فئة 18–20 سنة',
          'suitability_status': 'مناسب بشروط',
          'review_status': 'pending_scientific_review',
          'coach_approval_status': 'pending_coach_review',
          'prerequisites': 'تقييم فردي ومراجعة المدرب.',
        },
      );
      expect(matching.mayAutoGenerate, isTrue);
      expect(matching.status, 'auto_eligible_conditional');

      final mismatched = ExercisePopulationAdaptationEngine.assess(
        exercise: baseExercise,
        ageGroup: 'فئة 18–20 سنة',
        wrestlingStyle: 'حرة',
        suitability: {
          'age_group': 'ناشئين',
          'suitability_status': 'مناسب',
          'review_status': 'approved',
          'coach_approval_status': 'approved',
        },
      );
      expect(mismatched.mayAutoGenerate, isFalse);
      expect(mismatched.status, 'age_group_mismatch');
    });

    test('requires scientific and coach approval for custom age-band suitability', () {
      final pending = ExercisePopulationAdaptationEngine.assess(
        exercise: baseExercise,
        ageGroup: 'فئة 18–20 سنة',
        wrestlingStyle: 'حرة',
        suitability: {
          'age_group': 'فئة 18–20 سنة',
          'age_min': 18,
          'age_max': 20,
          'suitability_status': 'مناسب بشروط',
          'review_status': 'pending_scientific_review',
          'coach_approval_status': 'pending_coach_review',
          'evidence_basis': 'custom_age_band',
        },
      );
      expect(pending.mayAutoGenerate, isFalse);
      expect(pending.mayCoachReview, isTrue);
      expect(pending.status, 'awaiting_required_review');

      final approved = ExercisePopulationAdaptationEngine.assess(
        exercise: baseExercise,
        ageGroup: 'فئة 18–20 سنة',
        wrestlingStyle: 'حرة',
        suitability: {
          'age_group': 'فئة 18–20 سنة',
          'age_min': 18,
          'age_max': 20,
          'suitability_status': 'مناسب بشروط',
          'review_status': 'scientifically_approved',
          'coach_approval_status': 'coach_approved',
          'evidence_basis': 'custom_age_band',
        },
      );
      expect(approved.mayAutoGenerate, isTrue);
    });

    test('blocks a freestyle-only exercise for Greco-Roman selection', () {
      final result = ExercisePopulationAdaptationEngine.assess(
        exercise: {'wrestling_style': 'حرة'},
        ageGroup: 'ناشئين',
        wrestlingStyle: 'رومانية',
        suitability: {
          'age_group': 'ناشئين',
          'suitability_status': 'مناسب',
          'review_status': 'approved',
          'coach_approval_status': 'approved',
        },
      );
      expect(result.mayAutoGenerate, isFalse);
      expect(result.status, 'style_mismatch');
    });

    test('coach can change dose and intensity without upgrading evidence class', () {
      final adjusted = ExercisePopulationAdaptationEngine.adjustDose(
        baseDose: {
          'sets': 3,
          'reps': '8',
          'work_seconds': 30,
          'rest_between_sets_seconds': 30,
          'intensity': 'متوسط',
          'dose_evidence_class': 'scientifically_inferred',
        },
        sets: 2,
        reps: '6',
        intensity: 'منخفض',
        allocatedSeconds: 90,
      );
      expect(adjusted['sets'], 2);
      expect(adjusted['reps'], '6');
      expect(adjusted['intensity'], 'منخفض');
      expect(adjusted['total_seconds'], 90);
      expect(adjusted['dose_evidence_class'], 'scientifically_inferred');
      expect(adjusted['requires_coach_approval'], isTrue);
    });

    test('rejects coach dose changes that do not fit allocated section time', () {
      expect(() => ExercisePopulationAdaptationEngine.adjustDose(
        baseDose: {
          'sets': 3,
          'reps': '8',
          'work_seconds': 30,
          'rest_between_sets_seconds': 30,
          'intensity': 'متوسط',
        },
        sets: 2,
        allocatedSeconds: 120,
      ), throwsArgumentError);
    });

    test('requires both scientific and coach approval for curriculum-derived drills', () {
      final pending = ExercisePopulationAdaptationEngine.assess(
        exercise: baseExercise, ageGroup: 'ناشئين', wrestlingStyle: 'رومانية',
        suitability: {
          'age_group': 'ناشئين', 'suitability_status': 'مناسب بشروط',
          'review_status': 'pending_scientific_review',
          'coach_approval_status': 'pending_coach_review',
          'evidence_basis': 'curriculum_pending_review',
        },
      );
      expect(pending.mayAutoGenerate, isFalse);
      expect(pending.mayCoachReview, isTrue);
      expect(pending.status, 'awaiting_required_review');

      final approved = ExercisePopulationAdaptationEngine.assess(
        exercise: baseExercise, ageGroup: 'ناشئين', wrestlingStyle: 'رومانية',
        suitability: {
          'age_group': 'ناشئين', 'suitability_status': 'مناسب بشروط',
          'review_status': 'scientifically_approved',
          'coach_approval_status': 'coach_approved',
          'evidence_basis': 'curriculum_pending_review',
        },
      );
      expect(approved.mayAutoGenerate, isTrue);
    });
  });
}
