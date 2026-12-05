import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/individual_exercise_assignment_planner.dart';

void main() {
  group('IndividualExerciseAssignmentPlanner', () {
    final library = <Map<String, Object?>>[
      {
        'id': 10, 'review_status': 'coach_approved', 'category': 'قدرات بدنية خاصة',
        'target_capacities': 'القوة المميزة بالسرعة, التحمل الخاص',
        'wrestling_situation': 'موقف مصارعة', 'technical_focus': 'الاختراق',
      },
      {
        'id': 11, 'review_status': 'coach_approved', 'category': 'مهارات فنية',
        'target_capacities': 'التوازن الحركي',
        'wrestling_situation': 'موقف مصارعة', 'technical_focus': 'الدفاع',
      },
      {
        'id': 12, 'review_status': 'needs_review', 'category': 'قدرات بدنية خاصة',
        'target_capacities': 'التحمل الخاص',
        'wrestling_situation': 'موقف مصارعة', 'technical_focus': 'التحمل',
      },
      {
        'id': 13, 'review_status': 'coach_approved', 'category': 'قدرات بدنية خاصة',
        'target_capacities': 'التحمل الخاص',
        'wrestling_situation': '', 'technical_focus': 'التحمل',
      },
    ];

    test('assigns only exact individual targets to the matching athlete', () {
      final result = IndividualExerciseAssignmentPlanner.plan(
        targetsByAthlete: {101: ['التحمل الخاص'], 202: ['التوازن الحركي']},
        availableExercises: library,
        allowedCategories: ['قدرات بدنية خاصة', 'مهارات فنية'],
        excludedExerciseIds: {},
      );

      expect(result[12], {101: 'التحمل الخاص'});
      expect(result[11], {202: 'التوازن الحركي'});
      expect(result.keys, contains(12));
      expect(result.keys, isNot(contains(13)));
    });

    test('recognizes target names separated by line breaks', () {
      final result = IndividualExerciseAssignmentPlanner.plan(
        targetsByAthlete: {101: ['التحمل الخاص']},
        availableExercises: [
          {
            'id': 14, 'review_status': 'coach_approved',
            'category': 'قدرات بدنية خاصة',
            'target_capacities': 'القوة المميزة بالسرعة\nالتحمل الخاص',
            'wrestling_situation': 'موقف مصارعة', 'technical_focus': 'التحمل',
          },
        ],
        allowedCategories: ['قدرات بدنية خاصة'],
        excludedExerciseIds: {},
      );

      expect(result[14], {101: 'التحمل الخاص'});
    });

    test('does not reassign an exercise already selected as shared', () {
      final result = IndividualExerciseAssignmentPlanner.plan(
        targetsByAthlete: {101: ['التحمل الخاص']},
        availableExercises: library,
        allowedCategories: ['قدرات بدنية خاصة'],
        excludedExerciseIds: {10},
      );

      expect(result, {12: {101: 'التحمل الخاص'}});
    });

    test('rotates eligible exercises while keeping one individual addition per athlete', () {
      final result = IndividualExerciseAssignmentPlanner.plan(
        targetsByAthlete: {101: ['التحمل الخاص'], 202: ['التحمل الخاص']},
        availableExercises: library,
        allowedCategories: ['قدرات بدنية خاصة'],
        excludedExerciseIds: {},
      );

      expect(result.keys.toSet(), {10, 12});
      expect(result[12], {101: 'التحمل الخاص'});
      expect(result[10], {202: 'التحمل الخاص'});
      final assignedAthletes = result.values.expand((items) => items.keys).toList();
      expect(assignedAthletes.toSet(), {101, 202});
      expect(assignedAthletes, hasLength(2));
    });

    test('limits each athlete to one individual exercise in a unit', () {
      final result = IndividualExerciseAssignmentPlanner.plan(
        targetsByAthlete: {101: ['غير متاح', 'التحمل الخاص', 'القوة المميزة بالسرعة']},
        availableExercises: library,
        allowedCategories: ['قدرات بدنية خاصة'],
        excludedExerciseIds: {},
      );

      final assignedAthletes = result.values.expand((items) => items.keys).toList();
      expect(assignedAthletes.where((id) => id == 101), hasLength(1));
    });
  });
}
