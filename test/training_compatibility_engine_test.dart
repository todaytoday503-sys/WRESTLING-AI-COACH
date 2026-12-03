import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/training_compatibility_engine.dart';

void main() {
  group('TrainingCompatibilityEngine', () {
    test('groups time findings under the time allocation category', () {
      const issue = TrainingCompatibilityIssue(
        title: 'زمن الوحدة غير صالح',
        detail: 'الوحدة الأولى: الزمن صفر.',
        blocking: true,
      );
      expect(issue.categoryLabel, 'التوزيع الزمني');
      expect(issue.coachReviewStep, contains('زمن الوحدة'));
    });

    test('gives a coach review step for repeated exercise warnings without treating repetition as an error', () {
      const warning = TrainingCompatibilityIssue(
        title: 'تكرار التدريب عبر الوحدات',
        detail: 'قد يكون التكرار مقصودًا.',
      );
      expect(warning.blocking, isFalse);
      expect(warning.categoryLabel, 'التدريبات وتوزيعها');
      expect(warning.coachReviewStep, contains('لا يصنف خطأ تلقائيًا'));
    });

    test('groups multiple individual athlete assignments with individual objectives', () {
      const warning = TrainingCompatibilityIssue(
        title: 'تعدد التدريبات الفردية للمصارع في الوحدة',
        detail: 'مراجعة التخصيصات.',
      );
      expect(warning.categoryLabel, 'الأهداف والتخصيص الفردي');
      expect(warning.coachReviewStep, contains('تخصيصات المصارع'));
    });

    test('groups individual objective coverage findings with individual assignments', () {
      const warning = TrainingCompatibilityIssue(
        title: 'هدف فردي بلا تدريب مخصص في البرنامج',
        detail: 'هدف غير مغطى.',
      );
      expect(warning.categoryLabel, 'الأهداف والتخصيص الفردي');
      expect(warning.coachReviewStep, contains('مكتبة التدريبات المعتمدة'));
    });

    test('flags a unit whose section times do not equal its duration', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {
            'id': 1, 'session_date': '2026-12-01',
            'duration_minutes': 90, 'warmup_minutes': 10,
            'main_minutes': 70, 'cooldown_minutes': 5,
          },
        ],
        exercisesBySession: const {1: <Map<String, Object?>>[]},
        assignmentsByExercise: const {},
        individualObjectives: const [],
      );
      expect(report.issues.any((item) => item.title == 'عدم توافق زمن الوحدة'), isTrue);
    });

    test('recognizes the same library drill repeated in different units', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {'id': 1, 'session_date': '2026-12-01', 'duration_minutes': 60,
            'warmup_minutes': 10, 'main_minutes': 40, 'cooldown_minutes': 10},
          {'id': 2, 'session_date': '2026-12-03', 'duration_minutes': 60,
            'warmup_minutes': 10, 'main_minutes': 40, 'cooldown_minutes': 10},
        ],
        exercisesBySession: {
          1: [
            {'id': 101, 'exercise_id': 77, 'exercise_name': 'تدريب مصارعة',
              'objective_link': 'القوة', 'source_title': 'مرجع', 'source_page': '10'},
          ],
          2: [
            {'id': 202, 'exercise_id': 77, 'exercise_name': 'تدريب مصارعة',
              'objective_link': 'القوة', 'source_title': 'مرجع', 'source_page': '10'},
          ],
        },
        assignmentsByExercise: const {},
        individualObjectives: const [],
      );
      expect(report.warnings.any((item) => item.title == 'تكرار التدريب عبر الوحدات'), isTrue);
    });

    test('blocks approval when an assigned objective is not saved for the athlete', () {
      final issues = TrainingCompatibilityEngine.validateIndividualAssignments(
        assignments: [
          {'athlete_id': 5, 'athlete_name': 'مصارع 1', 'objective_name': 'القوة القصوى'},
        ],
        individualObjectives: [
          {'athlete_id': 5, 'capacity_name': 'التحمل الخاص'},
        ],
        context: 'الوحدة الأولى',
      );
      expect(issues, hasLength(1));
      expect(issues.single.blocking, isTrue);
      expect(issues.single.detail, contains('القوة القصوى'));
    });

    test('allows approval when the assigned objective is saved for that athlete', () {
      final issues = TrainingCompatibilityEngine.validateIndividualAssignments(
        assignments: [
          {'athlete_id': 5, 'athlete_name': 'مصارع 1', 'objective_name': 'القوة القصوى'},
        ],
        individualObjectives: [
          {'athlete_id': 5, 'capacity_name': 'القوة القصوى'},
          {'athlete_id': 6, 'capacity_name': 'التحمل الخاص'},
        ],
      );
      expect(issues, isEmpty);
    });

    test('flags an individual assignment if its objective is no longer recorded', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {'id': 1, 'session_date': '2026-12-01', 'duration_minutes': 60,
            'warmup_minutes': 10, 'main_minutes': 40, 'cooldown_minutes': 10},
        ],
        exercisesBySession: {
          1: [
            {'id': 101, 'exercise_id': 77, 'exercise_name': 'تدريب مصارعة',
              'objective_link': 'القوة', 'source_title': 'مرجع', 'source_page': '10'},
          ],
        },
        assignmentsByExercise: {
          101: [
            {'athlete_id': 5, 'athlete_name': 'مصارع 1', 'objective_name': 'القوة القصوى'},
          ],
        },
        individualObjectives: const [
          {'athlete_id': 5, 'capacity_name': 'التحمل الخاص'},
        ],
      );
      expect(report.issues.any((item) => item.title == 'تخصيص فردي يحتاج إلى تصحيح'), isTrue);
    });

    test('distinguishes repeated drills inside one unit from repetition across units', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {'id': 1, 'session_date': '2026-12-01', 'duration_minutes': 60,
            'warmup_minutes': 10, 'main_minutes': 40, 'cooldown_minutes': 10},
        ],
        exercisesBySession: {
          1: [
            {'id': 101, 'exercise_id': 77, 'exercise_name': 'تدريب مصارعة',
              'objective_link': 'القوة', 'source_title': 'مرجع', 'source_page': '10'},
            {'id': 102, 'exercise_id': 77, 'exercise_name': 'تدريب مصارعة',
              'objective_link': 'القوة', 'source_title': 'مرجع', 'source_page': '10'},
          ],
        },
        assignmentsByExercise: const {},
        individualObjectives: const [],
      );
      expect(report.warnings.any((item) => item.title == 'تكرار التدريب داخل الوحدة'), isTrue);
      expect(report.warnings.any((item) => item.title == 'تكرار التدريب عبر الوحدات'), isFalse);
    });

    test('warns when an athlete has multiple individual exercise assignments in one unit', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {'id': 1, 'session_date': '2026-12-01', 'duration_minutes': 60,
            'warmup_minutes': 10, 'main_minutes': 40, 'cooldown_minutes': 10},
        ],
        exercisesBySession: {
          1: [
            {'id': 101, 'exercise_id': 77, 'exercise_name': 'تدريب أول',
              'objective_link': 'القوة', 'source_title': 'مرجع', 'source_page': '10'},
            {'id': 102, 'exercise_id': 78, 'exercise_name': 'تدريب ثان',
              'objective_link': 'التوازن', 'source_title': 'مرجع', 'source_page': '11'},
          ],
        },
        assignmentsByExercise: {
          101: [{'athlete_id': 5, 'athlete_name': 'مصارع 1', 'objective_name': 'القوة القصوى'}],
          102: [{'athlete_id': 5, 'athlete_name': 'مصارع 1', 'objective_name': 'التوازن الحركي'}],
        },
        individualObjectives: const [
          {'athlete_id': 5, 'capacity_name': 'القوة القصوى'},
          {'athlete_id': 5, 'capacity_name': 'التوازن الحركي'},
        ],
      );
      expect(report.checkedIndividualAssignments, 2);
      expect(report.warnings.any((item) =>
          item.title == 'تعدد التدريبات الفردية للمصارع في الوحدة'), isTrue);
      expect(report.uncoveredIndividualObjectives, 0);
    });

    test('reports individual objectives with no assigned exercise in the program', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {'id': 1, 'session_date': '2026-12-01', 'duration_minutes': 60,
            'warmup_minutes': 10, 'main_minutes': 40, 'cooldown_minutes': 10},
        ],
        exercisesBySession: const {1: <Map<String, Object?>>[]},
        assignmentsByExercise: const {},
        individualObjectives: const [
          {'athlete_id': 5, 'athlete_name': 'مصارع 1', 'capacity_name': 'القوة القصوى'},
          {'athlete_id': 5, 'athlete_name': 'مصارع 1', 'capacity_name': 'القوة القصوى'},
        ],
      );
      expect(report.uncoveredIndividualObjectives, 1);
      expect(report.warnings.where((item) =>
          item.title == 'هدف فردي بلا تدريب مخصص في البرنامج'), hasLength(1));
    });

    test('blocks a unit with a zero total duration', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {'id': 1, 'session_date': '2026-12-01', 'duration_minutes': 0,
            'warmup_minutes': 0, 'main_minutes': 0, 'cooldown_minutes': 0},
        ],
        exercisesBySession: const {1: <Map<String, Object?>>[]},
        assignmentsByExercise: const {},
        individualObjectives: const [],
      );
      expect(report.issues.any((item) => item.title == 'زمن الوحدة غير صالح'), isTrue);
      expect(report.invalidTimeBreakdowns, 1);
    });

    test('does not count missing section times as incomplete when total unit duration is invalid', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {'id': 1, 'session_date': '2026-12-01', 'duration_minutes': 0,
            'warmup_minutes': null, 'main_minutes': null, 'cooldown_minutes': null},
        ],
        exercisesBySession: const {1: <Map<String, Object?>>[]},
        assignmentsByExercise: const {},
        individualObjectives: const [],
      );
      expect(report.invalidTimeBreakdowns, 1);
      expect(report.incompleteTimeBreakdowns, 0);
      expect(report.issues.any((item) => item.title == 'زمن الوحدة غير صالح'), isTrue);
    });

    test('blocks negative or overlong unit sections without imposing percentage ratios', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {'id': 1, 'session_date': '2026-12-01', 'duration_minutes': 60,
            'warmup_minutes': -5, 'main_minutes': 70, 'cooldown_minutes': -5},
        ],
        exercisesBySession: const {1: <Map<String, Object?>>[]},
        assignmentsByExercise: const {},
        individualObjectives: const [],
      );
      expect(report.issues.any((item) => item.title == 'قيمة زمنية سالبة'), isTrue);
      expect(report.issues.any((item) => item.title == 'جزء زمني يتجاوز زمن الوحدة'), isTrue);
      expect(report.invalidTimeBreakdowns, 1);
    });

    test('warns about a zero-duration section but does not label it a scientific error', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {'id': 1, 'session_date': '2026-12-01', 'duration_minutes': 60,
            'warmup_minutes': 10, 'main_minutes': 50, 'cooldown_minutes': 0},
        ],
        exercisesBySession: const {1: <Map<String, Object?>>[]},
        assignmentsByExercise: const {},
        individualObjectives: const [],
      );
      expect(report.issues.where((item) =>
          item.title == 'عدم توافق زمن الوحدة' || item.title == 'زمن الوحدة غير صالح'), isEmpty);
      expect(report.warnings.any((item) => item.title == 'جزء زمني بلا مدة'), isTrue);
      expect(report.invalidTimeBreakdowns, 0);
    });

    test('counts missing time sections separately from invalid values', () {
      final report = TrainingCompatibilityEngine.analyze(
        sessions: [
          {'id': 1, 'session_date': '2026-12-01', 'duration_minutes': 60,
            'warmup_minutes': 10, 'main_minutes': null, 'cooldown_minutes': 10},
        ],
        exercisesBySession: const {1: <Map<String, Object?>>[]},
        assignmentsByExercise: const {},
        individualObjectives: const [],
      );
      expect(report.incompleteTimeBreakdowns, 1);
      expect(report.invalidTimeBreakdowns, 0);
      expect(report.warnings.any((item) => item.title == 'توزيع زمني غير مكتمل'), isTrue);
    });
  });
}
