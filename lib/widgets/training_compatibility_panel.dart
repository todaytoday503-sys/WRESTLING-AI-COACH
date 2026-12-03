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
              final grouped = <String, List<TrainingCompatibilityIssue>>{};
              for (final finding in [...report.issues, ...report.warnings]) {
                grouped.putIfAbsent(finding.categoryLabel, () => <TrainingCompatibilityIssue>[]).add(finding);
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('تم فحص ' + report.checkedUnits.toString() + ' وحدة و' +
                        report.checkedExercises.toString() + ' تدريب و' +
                        report.checkedIndividualAssignments.toString() + ' تخصيص فردي.'),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Chip(
                          avatar: const Icon(Icons.error_outline, color: Colors.red, size: 18),
                          label: Text('ملاحظات مانعة: ' + report.issues.length.toString()),
                        ),
                        Chip(
                          avatar: const Icon(Icons.info_outline, color: Colors.orange, size: 18),
                          label: Text('تنبيهات للمراجعة: ' + report.warnings.length.toString()),
                        ),
                      ],
                    ),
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
                        title: Text('لا توجد ملاحظات مانعة وفق الفحوص التنظيمية الحالية.'),
                      ),
                    for (final entry in grouped.entries)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(entry.key),
                        subtitle: Text(
                          'ملاحظات مانعة: ' +
                          entry.value.where((item) => item.blocking).length.toString() +
                          ' • تنبيهات: ' +
                          entry.value.where((item) => !item.blocking).length.toString(),
                        ),
                        children: [
                          for (final finding in entry.value)
                            ListTile(
                              dense: true,
                              isThreeLine: true,
                              leading: Icon(
                                finding.blocking ? Icons.error_outline : Icons.info_outline,
                                color: finding.blocking ? Colors.red : Colors.orange,
                              ),
                              title: Text(finding.title),
                              subtitle: Text(
                                finding.detail + '\nخطوة المراجعة: ' + finding.coachReviewStep,
                              ),
                            ),
                        ],
                      ),
                    const Divider(),
                    const Text(
                      'التصنيفات وخطوات المراجعة أدوات تنظيمية لمساعدة المدرب على فهم الملاحظة. لا تمثل حكمًا على الملاءمة العلمية أو سلامة الجرعات، ولا يعتمد النظام البرنامج تلقائيًا؛ يراجع المدرب النتائج ويتخذ قرار الاعتماد.',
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
