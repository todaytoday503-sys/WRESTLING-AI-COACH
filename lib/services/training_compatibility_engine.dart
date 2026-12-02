class TrainingCompatibilityIssue {
  final String title;
  final String detail;
  final bool blocking;
  const TrainingCompatibilityIssue({required this.title, required this.detail, this.blocking = false});
}

class TrainingCompatibilityReport {
  final List<TrainingCompatibilityIssue> issues;
  final List<TrainingCompatibilityIssue> warnings;
  final int checkedUnits;
  final int checkedExercises;
  const TrainingCompatibilityReport({required this.issues, required this.warnings, required this.checkedUnits, required this.checkedExercises});
}

class TrainingCompatibilityEngine {
  /// Returns blocking issues when an assigned athlete objective is not in that
  /// athlete's coach-selected objectives for the same program.
  static List<TrainingCompatibilityIssue> validateIndividualAssignments({
    required List<Map<String, Object?>> assignments,
    required List<Map<String, Object?>> individualObjectives,
    String context = '',
  }) {
    final objectivesByAthlete = <int, Set<String>>{};
    for (final row in individualObjectives) {
      final athleteId = row['athlete_id'];
      final objective = row['capacity_name']?.toString().trim() ?? '';
      if (athleteId is int && objective.isNotEmpty) {
        objectivesByAthlete.putIfAbsent(athleteId, () => <String>{}).add(objective);
      }
    }
    final issues = <TrainingCompatibilityIssue>[];
    for (final assignment in assignments) {
      final athleteId = assignment['athlete_id'];
      final objective = assignment['objective_name']?.toString().trim() ?? '';
      final athleteName = assignment['athlete_name']?.toString() ?? 'مصارع غير محدد';
      if (athleteId is! int || objective.isEmpty ||
          !(objectivesByAthlete[athleteId]?.contains(objective) ?? false)) {
        issues.add(TrainingCompatibilityIssue(
          title: 'تخصيص فردي يحتاج إلى تصحيح',
          detail: (context.isEmpty ? '' : context + ': ') +
              'التدريب الفردي للمصارع ' + athleteName + ' مرتبط بهدف «' +
              objective + '» غير موجود ضمن أهدافه الفردية المسجلة.',
          blocking: true,
        ));
      }
    }
    return issues;
  }
  /// Organizational checks only; not a scientific prescription or safety verdict.
  static TrainingCompatibilityReport analyze({
    required List<Map<String, Object?>> sessions,
    required Map<int, List<Map<String, Object?>>> exercisesBySession,
    required Map<int, List<Map<String, Object?>>> assignmentsByExercise,
    required List<Map<String, Object?>> individualObjectives,
  }) {
    final issues = <TrainingCompatibilityIssue>[];
    final warnings = <TrainingCompatibilityIssue>[];
    final occurrences = <int, List<String>>{};
    final objectiveLookup = <int, Set<String>>{};
    for (final row in individualObjectives) {
      final athleteId = row['athlete_id'];
      final name = row['capacity_name']?.toString().trim() ?? '';
      if (athleteId is int && name.isNotEmpty) {
        objectiveLookup.putIfAbsent(athleteId, () => <String>{}).add(name);
      }
    }

    var checkedExercises = 0;
    for (final session in sessions) {
      final sessionId = session['id'] as int;
      final label = session['session_date']?.toString() ?? ('وحدة ' + sessionId.toString());
      final duration = session['duration_minutes'] as int? ?? 0;
      final warmup = session['warmup_minutes'] as int?;
      final main = session['main_minutes'] as int?;
      final cooldown = session['cooldown_minutes'] as int?;
      if (warmup == null || main == null || cooldown == null) {
        warnings.add(TrainingCompatibilityIssue(
          title: 'توزيع زمني غير مكتمل',
          detail: label + ': لم تُحدد أزمنة الإحماء والجزء الرئيسي والتهدئة جميعها؛ لا يمكن فحص مجموعها.',
        ));
      } else if (warmup + main + cooldown != duration) {
        issues.add(TrainingCompatibilityIssue(
          title: 'عدم توافق زمن الوحدة',
          detail: label + ': مجموع الأجزاء ' + (warmup + main + cooldown).toString() +
              ' دقيقة، بينما زمن الوحدة المحدد ' + duration.toString() + ' دقيقة.',
          blocking: true,
        ));
      }

      final exercises = exercisesBySession[sessionId] ?? const <Map<String, Object?>>[];
      if (exercises.isEmpty) {
        warnings.add(TrainingCompatibilityIssue(
          title: 'وحدة بلا تدريبات مرتبطة',
          detail: label + ': لا توجد تدريبات مضافة من المكتبة المعتمدة.',
        ));
      }
      for (final exercise in exercises) {
        checkedExercises++;
        final sessionExerciseId = exercise['id'] as int;
        final libraryExerciseId = exercise['exercise_id'] as int? ?? sessionExerciseId;
        final exerciseName = exercise['exercise_name']?.toString() ?? ('تدريب ' + libraryExerciseId.toString());
        occurrences.putIfAbsent(libraryExerciseId, () => <String>[]).add(label);
        if (exercise['objective_link']?.toString().trim().isNotEmpty != true) {
          warnings.add(TrainingCompatibilityIssue(
            title: 'تدريب بلا هدف موضح',
            detail: '«' + exerciseName + '» في ' + label + ' لا يحتوي على ربط صريح بهدف الوحدة.',
          ));
        }
        final assignments = assignmentsByExercise[sessionExerciseId] ?? const <Map<String, Object?>>[];
        for (final assignment in assignments) {
          final athleteId = assignment['athlete_id'];
          final objective = assignment['objective_name']?.toString().trim() ?? '';
          final athleteName = assignment['athlete_name']?.toString() ?? 'مصارع غير محدد';
          if (athleteId is! int || objective.isEmpty ||
              !(objectiveLookup[athleteId]?.contains(objective) ?? false)) {
            issues.add(TrainingCompatibilityIssue(
              title: 'تخصيص فردي يحتاج إلى تصحيح',
              detail: 'التدريب «' + exerciseName + '» في ' + label + ' مرتبط بهدف «' +
                  objective + '» للمصارع ' + athleteName +
                  '، لكن الهدف غير موجود ضمن أهدافه الفردية المسجلة.',
              blocking: true,
            ));
          }
        }
        if (exercise['source_title']?.toString().trim().isEmpty != false ||
            exercise['source_page']?.toString().trim().isEmpty != false) {
          warnings.add(TrainingCompatibilityIssue(
            title: 'بيانات مرجعية غير مكتملة',
            detail: 'التدريب «' + exerciseName + '» لا يعرض عنوان مرجع وصفحته/قسمه بصورة مكتملة؛ راجع أساس اعتماده.',
          ));
        }
      }
    }

    for (final entry in occurrences.entries) {
      if (entry.value.length > 1) {
        final matching = exercisesBySession.values.expand((rows) => rows)
            .where((row) => row['exercise_id'] == entry.key);
        final exerciseName = matching.isEmpty ? 'تدريب' :
            matching.first['exercise_name']?.toString() ?? 'تدريب';
        warnings.add(TrainingCompatibilityIssue(
          title: 'تكرار التدريب عبر الوحدات',
          detail: '«' + exerciseName + '» يظهر في ' + entry.value.length.toString() +
              ' وحدات. قد يكون التكرار مقصودًا للتدرج؛ راجع التوزيع ولا تعتبره خطأ تلقائيًا.',
        ));
      }
    }
    return TrainingCompatibilityReport(
      issues: issues, warnings: warnings,
      checkedUnits: sessions.length, checkedExercises: checkedExercises,
    );
  }
}
