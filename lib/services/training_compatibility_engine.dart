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
  final int checkedIndividualAssignments;
  final int uncoveredIndividualObjectives;
  final int incompleteTimeBreakdowns;
  final int invalidTimeBreakdowns;
  const TrainingCompatibilityReport({
    required this.issues,
    required this.warnings,
    required this.checkedUnits,
    required this.checkedExercises,
    required this.checkedIndividualAssignments,
    required this.uncoveredIndividualObjectives,
    required this.incompleteTimeBreakdowns,
    required this.invalidTimeBreakdowns,
  });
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
    final occurrences = <int, Set<String>>{};
    final assignedObjectiveKeys = <String>{};
    final objectiveLookup = <int, Set<String>>{};
    for (final row in individualObjectives) {
      final athleteId = row['athlete_id'];
      final name = row['capacity_name']?.toString().trim() ?? '';
      if (athleteId is int && name.isNotEmpty) {
        objectiveLookup.putIfAbsent(athleteId, () => <String>{}).add(name);
      }
    }

    var checkedExercises = 0;
    var checkedIndividualAssignments = 0;
    var incompleteTimeBreakdowns = 0;
    var invalidTimeBreakdowns = 0;
    for (final session in sessions) {
      final sessionId = session['id'] as int;
      final sessionDate = session['session_date']?.toString() ?? 'تاريخ غير محدد';
      final label = sessionDate + ' (وحدة ' + sessionId.toString() + ')';
      final duration = session['duration_minutes'] as int? ?? 0;
      final warmup = session['warmup_minutes'] as int?;
      final main = session['main_minutes'] as int?;
      final cooldown = session['cooldown_minutes'] as int?;
      if (duration <= 0) {
        invalidTimeBreakdowns++;
        issues.add(TrainingCompatibilityIssue(
          title: 'زمن الوحدة غير صالح',
          detail: label + ': زمن الوحدة يجب أن يكون أكبر من صفر؛ الزمن المسجل ' +
              duration.toString() + ' دقيقة.',
          blocking: true,
        ));
      }
      if (warmup == null || main == null || cooldown == null) {
        if (duration > 0) incompleteTimeBreakdowns++;
        warnings.add(TrainingCompatibilityIssue(
          title: 'توزيع زمني غير مكتمل',
          detail: label + ': لم تُحدد أزمنة الإحماء والجزء الرئيسي والتهدئة جميعها؛ لا يمكن فحص مجموعها.',
        ));
      } else {
        final parts = <String, int>{
          'الإحماء': warmup,
          'الجزء الرئيسي': main,
          'التهدئة': cooldown,
        };
        var hasInvalidPart = false;
        for (final part in parts.entries) {
          if (part.value < 0) {
            hasInvalidPart = true;
            issues.add(TrainingCompatibilityIssue(
              title: 'قيمة زمنية سالبة',
              detail: label + ': زمن ' + part.key + ' مسجل بقيمة سالبة (' +
                  part.value.toString() + ' دقيقة).',
              blocking: true,
            ));
          } else if (part.value > duration) {
            hasInvalidPart = true;
            issues.add(TrainingCompatibilityIssue(
              title: 'جزء زمني يتجاوز زمن الوحدة',
              detail: label + ': زمن ' + part.key + ' (' +
                  part.value.toString() + ' دقيقة) يتجاوز زمن الوحدة (' +
                  duration.toString() + ' دقيقة).',
              blocking: true,
            ));
          } else if (part.value == 0) {
            warnings.add(TrainingCompatibilityIssue(
              title: 'جزء زمني بلا مدة',
              detail: label + ': زمن ' + part.key +
                  ' يساوي صفرًا. راجع ما إذا كان ترك هذا الجزء دون زمن مقصودًا.',
            ));
          }
        }
        if (warmup + main + cooldown != duration) {
          hasInvalidPart = true;
          issues.add(TrainingCompatibilityIssue(
            title: 'عدم توافق زمن الوحدة',
            detail: label + ': مجموع الأجزاء ' + (warmup + main + cooldown).toString() +
                ' دقيقة، بينما زمن الوحدة المحدد ' + duration.toString() + ' دقيقة.',
            blocking: true,
          ));
        }
        if (hasInvalidPart && duration > 0) invalidTimeBreakdowns++;
      }

      final exercises = exercisesBySession[sessionId] ?? const <Map<String, Object?>>[];
      final occurrencesWithinSession = <int, int>{};
      final individualAssignmentsWithinSession = <int, int>{};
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
        occurrences.putIfAbsent(libraryExerciseId, () => <String>{}).add(label);
        occurrencesWithinSession[libraryExerciseId] =
            (occurrencesWithinSession[libraryExerciseId] ?? 0) + 1;
        if (exercise['objective_link']?.toString().trim().isNotEmpty != true) {
          warnings.add(TrainingCompatibilityIssue(
            title: 'تدريب بلا هدف موضح',
            detail: '«' + exerciseName + '» في ' + label + ' لا يحتوي على ربط صريح بهدف الوحدة.',
          ));
        }
        final assignments = assignmentsByExercise[sessionExerciseId] ?? const <Map<String, Object?>>[];
        for (final assignment in assignments) {
          checkedIndividualAssignments++;
          final athleteId = assignment['athlete_id'];
          final objective = assignment['objective_name']?.toString().trim() ?? '';
          final athleteName = assignment['athlete_name']?.toString() ?? 'مصارع غير محدد';
          if (athleteId is int && objective.isNotEmpty) {
            assignedObjectiveKeys.add('$athleteId|$objective');
            individualAssignmentsWithinSession[athleteId] =
                (individualAssignmentsWithinSession[athleteId] ?? 0) + 1;
          }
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
      for (final entry in occurrencesWithinSession.entries) {
        if (entry.value > 1) {
          final matching = exercises.where((row) => row['exercise_id'] == entry.key);
          final name = matching.isEmpty ? 'تدريب ' + entry.key.toString() :
              matching.first['exercise_name']?.toString() ?? 'تدريب ' + entry.key.toString();
          warnings.add(TrainingCompatibilityIssue(
            title: 'تكرار التدريب داخل الوحدة',
            detail: '«' + name + '» مكرر ' + entry.value.toString() +
                ' مرات داخل ' + label + '. قد يكون ذلك مقصودًا في صورة جولات؛ راجع ترتيب التدريبات وتوزيعها.',
          ));
        }
      }
      for (final entry in individualAssignmentsWithinSession.entries) {
        if (entry.value > 1) {
          final athlete = assignmentsByExercise.values
              .expand((rows) => rows)
              .where((row) => row['athlete_id'] == entry.key);
          final name = athlete.isEmpty ? 'مصارع ' + entry.key.toString() :
              athlete.first['athlete_name']?.toString() ?? 'مصارع ' + entry.key.toString();
          warnings.add(TrainingCompatibilityIssue(
            title: 'تعدد التدريبات الفردية للمصارع في الوحدة',
            detail: name + ' لديه ' + entry.value.toString() +
                ' تخصيصات تدريبية فردية في ' + label +
                '. راجع ذلك؛ فالمولد يضيف تدريبًا فرديًا واحدًا كحد أقصى لكل مصارع في الوحدة، وقد يكون التعدد اليدوي مقصودًا.',
          ));
        }
      }
    }

    var uncoveredIndividualObjectives = 0;
    final checkedObjectiveKeys = <String>{};
    for (final row in individualObjectives) {
      final athleteId = row['athlete_id'];
      final objective = row['capacity_name']?.toString().trim() ?? '';
      if (athleteId is! int || objective.isEmpty) continue;
      final key = '$athleteId|$objective';
      if (!checkedObjectiveKeys.add(key) || assignedObjectiveKeys.contains(key)) continue;
      uncoveredIndividualObjectives++;
      final athleteName = row['athlete_name']?.toString() ?? 'مصارع ' + athleteId.toString();
      warnings.add(TrainingCompatibilityIssue(
        title: 'هدف فردي بلا تدريب مخصص في البرنامج',
        detail: 'الهدف «' + objective + '» للمصارع ' + athleteName +
            ' مسجل ضمن أهداف البرنامج، لكن لا يظهر له تدريب فردي مخصص في وحدات البرنامج. راجع مكتبة التدريبات أو أضف التخصيص المناسب يدويًا.',
      ));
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
              ' وحدات مختلفة. قد يكون التكرار مقصودًا للتدرج؛ راجع التوزيع ولا تعتبره خطأ تلقائيًا.',
        ));
      }
    }
    return TrainingCompatibilityReport(
      issues: issues, warnings: warnings,
      checkedUnits: sessions.length,
      checkedExercises: checkedExercises,
      checkedIndividualAssignments: checkedIndividualAssignments,
      uncoveredIndividualObjectives: uncoveredIndividualObjectives,
      incompleteTimeBreakdowns: incompleteTimeBreakdowns,
      invalidTimeBreakdowns: invalidTimeBreakdowns,
    );
  }
}
