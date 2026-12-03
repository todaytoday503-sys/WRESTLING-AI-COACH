import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../services/training_compatibility_engine.dart';

class TrainingCompatibilityPanel extends StatelessWidget {
  final int programId;
  const TrainingCompatibilityPanel({super.key, required this.programId});

  Future<TrainingCompatibilityReport> _load() async {
    final db = AppDatabase.instance;
    final sessions = await db.getTrainingSessions(programId);
    final objectives = await db.getProgramAthleteObjectives(programId);
    final exercisesBySession = <int, List<Map<String, Object?>>>{};
    final assignmentsByExercise = <int, List<Map<String, Object?>>>{};
    for (final session in sessions) {
      final sessionId = session['id'] as int;
      final exercises = await db.getSessionExercises(sessionId);
      exercisesBySession[sessionId] = exercises;
      for (final exercise in exercises) {
        final exerciseId = exercise['id'] as int;
        assignmentsByExercise[exerciseId] = await db.getSessionExerciseAthleteAssignments(exerciseId);
      }
    }
    return TrainingCompatibilityEngine.analyze(
      sessions: sessions,
      exercisesBySession: exercisesBySession,
      assignmentsByExercise: assignmentsByExercise,
      individualObjectives: objectives,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ExpansionTile(
        leading: const Icon(Icons.rule_folder_outlined),
        title: const Text('مراجعة التوافق التدريبي'),
        subtitle: const Text('فحص تنظيمي للأهداف والتدريبات والتوزيع الزمني'),
        children: [
          FutureBuilder<TrainingCompatibilityReport>(
            future: _load(),
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('تعذر إجراء المراجعة: ' + snapshot.error.toString()),
                );
              }
              final report = snapshot.data!;
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('تم فحص ' + report.checkedUnits.toString() + ' وحدة و' +
                        report.checkedExercises.toString() + ' تدريب و' +
                        report.checkedIndividualAssignments.toString() + ' تخصيص فردي.'),
                    Text('توزيعات زمنية غير مكتملة: ' +
                        report.incompleteTimeBreakdowns.toString() +
                        ' • توزيعات بها قيم تحتاج تصحيحًا: ' +
                        report.invalidTimeBreakdowns.toString()),
                    if (report.checkedIndividualAssignments == 0)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('لا توجد تخصيصات فردية مسجلة في هذا البرنامج حتى الآن.'),
                      ),
                    if (report.uncoveredIndividualObjectives > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text('أهداف فردية لم يظهر لها تدريب مخصص: ' +
                            report.uncoveredIndividualObjectives.toString()),
                      ),
                    if (report.issues.isEmpty)
                      const ListTile(
                        dense: true,
                        leading: Icon(Icons.check_circle_outline, color: Colors.green),
                        title: Text('لا توجد تعارضات تنظيمية مانعة وفق الفحوص الحالية.'),
                      ),
                    for (final issue in report.issues)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.error_outline, color: Colors.red),
                        title: Text(issue.title),
                        subtitle: Text(issue.detail),
                      ),
                    for (final warning in report.warnings)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.info_outline, color: Colors.orange),
                        title: Text(warning.title),
                        subtitle: Text(warning.detail),
                      ),
                    const Divider(),
                    const Text(
                      'هذه مراجعة تنظيمية أولية وليست حكمًا على الملاءمة العلمية أو سلامة الجرعات. لا يعتمد النظام البرنامج تلقائيًا؛ يراجع المدرب جميع النتائج ويتخذ قرار الاعتماد.',
                      style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
