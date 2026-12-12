import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/generated_exercise_proposal_engine.dart';

void main() {
  const validRequest = GeneratedExerciseRequest(
    name: '',
    objective: 'تحسين سرعة الانتقال من الدفاع إلى الهجوم',
    category: 'مهارات فنية',
    targetCapacity: 'التحول الهجومي',
    ageGroup: 'ناشئين',
    experienceLevel: 'متوسط',
    wrestlingStyle: 'حرة',
    taskDescription: 'ينفذ اللاعب انتقالًا هجوميًا استجابةً لإشارة محددة من المدرب.',
    availableEquipment: 'بساط المصارعة',
    partnerAvailable: true,
    painOrInjuryReported: false,
    allocatedSeconds: 90,
  );

  test('creates a labelled draft when no library match exists', () {
    final result = GeneratedExerciseProposalEngine.generate(validRequest);

    expect(result.status, 'generated_draft');
    expect(result.isReadyForCoachReview, isTrue);
    expect(result.exercise?['generation_origin'], 'ai_generated_draft');
    expect(result.exercise?['evidence_class'], 'experimental_proposed');
    expect(result.exercise?['catalog_status'], 'draft_not_in_catalog');
    expect(result.exercise?['scientific_review_status'], 'pending');
    expect(result.exercise?['coach_approval_status'], 'pending');
    expect(result.exercise?['dose_basis'], 'not_established');
  });

  test('does not generate when age group or task details are missing', () {
    const request = GeneratedExerciseRequest(
      name: '',
      objective: 'هدف',
      category: 'مهارات فنية',
      targetCapacity: 'سرعة',
      ageGroup: 'متقدم',
      experienceLevel: 'متوسط',
      wrestlingStyle: 'حرة',
      taskDescription: '',
      availableEquipment: '',
      partnerAvailable: false,
      painOrInjuryReported: false,
      allocatedSeconds: 90,
    );
    final result = GeneratedExerciseProposalEngine.generate(request);

    expect(result.status, 'needs_information');
    expect(result.exercise, isNull);
    expect(result.missingInformation, isNotEmpty);
  });

  test('blocks automatic generation when pain or injury is reported', () {
    final request = GeneratedExerciseRequest(
      name: validRequest.name,
      objective: validRequest.objective,
      category: validRequest.category,
      targetCapacity: validRequest.targetCapacity,
      ageGroup: validRequest.ageGroup,
      experienceLevel: validRequest.experienceLevel,
      wrestlingStyle: validRequest.wrestlingStyle,
      taskDescription: validRequest.taskDescription,
      availableEquipment: validRequest.availableEquipment,
      partnerAvailable: validRequest.partnerAvailable,
      painOrInjuryReported: true,
      allocatedSeconds: validRequest.allocatedSeconds,
    );
    final result = GeneratedExerciseProposalEngine.generate(request);

    expect(result.status, 'safety_review_required');
    expect(result.exercise, isNull);
    expect(result.warnings, isNotEmpty);
  });

  test('advanced level never bypasses youth age safeguards', () {
    final request = GeneratedExerciseRequest(
      name: validRequest.name,
      objective: validRequest.objective,
      category: validRequest.category,
      targetCapacity: validRequest.targetCapacity,
      ageGroup: 'براعم',
      experienceLevel: 'متقدم',
      wrestlingStyle: validRequest.wrestlingStyle,
      taskDescription: validRequest.taskDescription,
      availableEquipment: validRequest.availableEquipment,
      partnerAvailable: validRequest.partnerAvailable,
      painOrInjuryReported: false,
      allocatedSeconds: validRequest.allocatedSeconds,
    );
    final result = GeneratedExerciseProposalEngine.generate(request);

    expect(result.status, 'generated_draft');
    expect(result.warnings.join(' '), contains('البراعم'));
    expect(result.exercise?['evidence_class'], 'experimental_proposed');
  });

  test('missing selection generates a draft in the exact requested category', () {
    final result = GeneratedExerciseProposalEngine.generateForMissingSelection(
      category: 'تدريبات تكتيكية',
      purpose: 'التحول من الدفاع إلى الهجوم',
      targetCapacity: 'سرعة اتخاذ القرار',
      objective: 'تحسين الاستجابة التكتيكية',
      ageGroup: 'ناشئين',
      experienceLevel: 'متوسط',
      wrestlingStyle: 'حرة',
      allocatedSeconds: 60,
    );

    expect(result.status, 'generated_draft');
    expect(result.exercise?['category'], 'تدريبات تكتيكية');
    expect(result.exercise?['target_capacities'], 'سرعة اتخاذ القرار');
    expect(result.exercise?['generation_origin'], 'ai_generated_draft');
    expect(result.exercise?['catalog_status'], 'draft_not_in_catalog');
    expect(result.exercise?['dose_basis'], 'not_established');
    expect(result.warnings.join(' '), contains('لا يتوفر شريك'));
  });

  test('missing category proposal respects youth safeguards for advanced experience', () {
    final result = GeneratedExerciseProposalEngine.generateForMissingSelection(
      category: 'مهارات فنية',
      purpose: 'تطوير الحركة الفنية',
      targetCapacity: 'التحكم الحركي',
      objective: 'تنمية الأداء الفني',
      ageGroup: 'براعم',
      experienceLevel: 'متقدم',
      wrestlingStyle: 'رومانية',
      allocatedSeconds: 45,
    );

    expect(result.status, 'generated_draft');
    expect(result.warnings.join(' '), contains('البراعم'));
    expect(result.exercise?['evidence_class'], 'experimental_proposed');
  });

}
