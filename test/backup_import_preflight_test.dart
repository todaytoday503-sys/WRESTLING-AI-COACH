import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/backup_import_preflight.dart';

Map<String, dynamic> _validBackup() => {
  'format': 'WRESTLING_AI_COACH_BACKUP',
  'version': 1,
  'teams': [{'id': 1, 'name': 'فريق تجريبي'}],
  'athletes': [{'id': 10, 'name': 'مصارع تجريبي', 'team_id': 1}],
  'weight_records': [{'id': 20, 'athlete_id': 10, 'weight_kg': 60}],
  'test_records': [{'id': 30, 'athlete_id': 10}],
  'training_programs': [{'id': 40}],
  'training_sessions': [{'id': 50, 'program_id': 40}],
  'exercise_library': [{'id': 60}],
  'session_exercises': [
    {'id': 70, 'session_id': 50, 'exercise_id': 60},
  ],
};

void main() {
  group('BackupImportPreflight', () {
    test('accepts a structurally valid backup and reports counts', () {
      final report = BackupImportPreflight.validate(
        jsonEncode(_validBackup()),
      );

      expect(report.format, 'WRESTLING_AI_COACH_BACKUP');
      expect(report.version, 1);
      expect(report.tableCounts['athletes'], 1);
      expect(report.totalRecords, 8);
    });

    test('rejects malformed JSON', () {
      expect(
        () => BackupImportPreflight.validate('{invalid'),
        throwsFormatException,
      );
    });

    test('rejects an unsupported format or version', () {
      final backup = _validBackup()..['version'] = 99;
      expect(
        () => BackupImportPreflight.validate(jsonEncode(backup)),
        throwsFormatException,
      );
    });

    test('rejects a missing required table', () {
      final backup = _validBackup()..remove('test_records');
      expect(
        () => BackupImportPreflight.validate(jsonEncode(backup)),
        throwsFormatException,
      );
    });

    test('rejects duplicate primary keys', () {
      final backup = _validBackup();
      (backup['athletes'] as List).add({
        'id': 10,
        'name': 'سجل مكرر',
        'team_id': 1,
      });
      expect(
        () => BackupImportPreflight.validate(jsonEncode(backup)),
        throwsFormatException,
      );
    });

    test('rejects broken foreign-key references', () {
      final backup = _validBackup();
      backup['weight_records'] = [
        {'id': 20, 'athlete_id': 999, 'weight_kg': 60},
      ];
      expect(
        () => BackupImportPreflight.validate(jsonEncode(backup)),
        throwsFormatException,
      );
    });

    test('accepts legacy backups without the newer program-link tables', () {
      final backup = _validBackup();
      expect(
        () => BackupImportPreflight.validate(jsonEncode(backup)),
        returnsNormally,
      );
    });

    test('rejects a program objective without a matching roster pair', () {
      final backup = _validBackup()
        ..['program_athlete_objectives'] = [
          {'id': 80, 'program_id': 40, 'athlete_id': 999},
        ]
        ..['training_program_athletes'] = [
          {'program_id': 40, 'athlete_id': 10},
        ];
      expect(
        () => BackupImportPreflight.validate(jsonEncode(backup)),
        throwsFormatException,
      );
    });

    test('rejects development target reviews linked to a missing athlete', () {
      final backup = _validBackup()
        ..['athlete_development_target_reviews'] = [
          {'id': 110, 'athlete_id': 999, 'target_name': 'تطوير الهجوم'},
        ];
      expect(
        () => BackupImportPreflight.validate(jsonEncode(backup)),
        throwsFormatException,
      );
    });

    test('accepts development target reviews linked to an existing athlete', () {
      final backup = _validBackup()
        ..['athlete_development_target_reviews'] = [
          {'id': 110, 'athlete_id': 10, 'target_name': 'تطوير الهجوم'},
        ];
      expect(
        () => BackupImportPreflight.validate(jsonEncode(backup)),
        returnsNormally,
      );
    });

    test('accepts coach decisions linked to the same athlete-session load', () {
      final backup = _validBackup()
        ..['training_load_records'] = [
          {'id': 100, 'session_id': 50, 'athlete_id': 10},
        ]
        ..['fuzzy_recommendation_decisions'] = [
          {'id': 101, 'session_id': 50, 'athlete_id': 10, 'decision': 'accepted'},
        ];
      expect(
        () => BackupImportPreflight.validate(jsonEncode(backup)),
        returnsNormally,
      );
    });

    test('rejects coach decisions without a matching athlete-session load record', () {
      final backup = _validBackup()
        ..['training_load_records'] = [
          {'id': 100, 'session_id': 50, 'athlete_id': 10},
        ]
        ..['fuzzy_recommendation_decisions'] = [
          {'id': 101, 'session_id': 50, 'athlete_id': 999, 'decision': 'accepted'},
        ];
      expect(
        () => BackupImportPreflight.validate(jsonEncode(backup)),
        throwsFormatException,
      );
    });

    test('rejects an individualized assignment linked to a different session', () {
      final backup = _validBackup()
        ..['training_program_athletes'] = [
          {'program_id': 40, 'athlete_id': 10},
        ]
        ..['training_sessions'] = [
          {'id': 50, 'program_id': 40},
          {'id': 51, 'program_id': 40},
        ]
        ..['session_exercise_athlete_assignments'] = [
          {
            'id': 90,
            'session_exercise_id': 70,
            'session_id': 51,
            'program_id': 40,
            'athlete_id': 10,
          },
        ];
      expect(
        () => BackupImportPreflight.validate(jsonEncode(backup)),
        throwsFormatException,
      );
    });
  });
}
