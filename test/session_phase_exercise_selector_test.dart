import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/session_phase_exercise_selector.dart';

void main() {
  Map<String, Object?> exercise(String key) => {
    'catalog_key': key,
    'exercise_name': key,
  };

  group('SessionPhaseExerciseSelector', () {
    test('warm-up pairs dynamic mobility with wrestling stance movement', () {
      final eligible = [
        exercise('WAC-EX-081'),
        exercise('WAC-EX-082'),
        exercise('WAC-EX-227'),
        exercise('WAC-EX-232'),
        exercise('WAC-EX-213'), // freestyle-only legacy item; not selected here
        exercise('WAC-EX-225'), // unsuitable age/sample restriction
      ];

      final first = SessionPhaseExerciseSelector.selectWarmup(
        eligible,
        sessionNumber: 0,
      );
      final second = SessionPhaseExerciseSelector.selectWarmup(
        eligible,
        sessionNumber: 1,
      );

      expect(first, hasLength(2));
      expect(first.first['catalog_key'], 'WAC-EX-227');
      expect(first.last['catalog_key'], 'WAC-EX-081');
      expect(second.first['catalog_key'], 'WAC-EX-232');
      expect(second.last['catalog_key'], 'WAC-EX-082');
    });

    test('warm-up is unavailable when either progression stage is missing', () {
      expect(
        SessionPhaseExerciseSelector.selectWarmup(
          [exercise('WAC-EX-227')],
          sessionNumber: 0,
        ),
        isEmpty,
      );
    });

    test('cool-down always prioritizes breathing and adds mobility for longer time', () {
      final eligible = [
        exercise('WAC-EX-230'),
        exercise('WAC-EX-231'),
        exercise('WAC-EX-224'), // not age-eligible in the reviewed register
      ];

      expect(
        SessionPhaseExerciseSelector.selectCooldown(
          eligible,
          cooldownSeconds: 300,
        ).map((e) => e['catalog_key']),
        ['WAC-EX-230'],
      );
      expect(
        SessionPhaseExerciseSelector.selectCooldown(
          eligible,
          cooldownSeconds: 420,
        ).map((e) => e['catalog_key']),
        ['WAC-EX-230', 'WAC-EX-231'],
      );
    });

    test('cool-down can use gentle mobility if breathing entry is unavailable', () {
      final result = SessionPhaseExerciseSelector.selectCooldown(
        [exercise('WAC-EX-231')],
        cooldownSeconds: 240,
      );
      expect(result.single['catalog_key'], 'WAC-EX-231');
    });

    test('new warm-up catalog selects the progressive stages without the cervical bridge', () {
      final eligible = [
        for (var i = 1; i <= 30; i++)
          exercise('WAC-WC-${i.toString().padLeft(3, '0')}'),
      ];
      final prep = SessionPhaseExerciseSelector.selectWarmupPreparation(
        eligible,
        sessionNumber: 0,
      );
      final wrestling = SessionPhaseExerciseSelector.selectWarmupWrestlingMovement(
        eligible,
        sessionNumber: 0,
      );
      expect(prep, hasLength(4));
      expect(prep.map((e) => e['catalog_key']), [
        'WAC-WC-001', 'WAC-WC-007', 'WAC-WC-015', 'WAC-WC-023',
      ]);
      expect(wrestling.single['catalog_key'], 'WAC-WC-027');
      expect(
        [...prep, ...wrestling].any((e) => e['catalog_key'] == 'WAC-WC-026'),
        isFalse,
      );
    });

    test('new cool-down sequence includes active recovery, stretch, breathing and relaxation', () {
      final eligible = [
        for (var i = 31; i <= 50; i++)
          exercise('WAC-WC-${i.toString().padLeft(3, '0')}'),
      ];
      final result = SessionPhaseExerciseSelector.selectCooldown(
        eligible,
        cooldownSeconds: 600,
        sessionNumber: 0,
      );
      expect(result.map((e) => e['catalog_key']), [
        'WAC-WC-031', 'WAC-WC-035', 'WAC-WC-033', 'WAC-WC-049',
      ]);
    });
  });
}
