import 'package:flutter_test/flutter_test.dart';
import '../lib/services/wrestling_exercise_selection_engine.dart';

void main() {
  test('low intensity prioritizes recovery and movement-control work', () {
    final ranked = WrestlingExerciseSelectionEngine.rankCandidates([
      {'category': 'مهارات فنية', 'target_capacities': 'الهجوم والاختراق'},
      {'category': 'استشفاء ووقاية', 'target_capacities': 'المرونة'},
    ], intensity: 'منخفضة');
    expect(ranked.first['category'], 'استشفاء ووقاية');
  });

  test('high intensity prioritizes special physical power work', () {
    final ranked = WrestlingExerciseSelectionEngine.rankCandidates([
      {'category': 'مهارات فنية', 'target_capacities': 'الوقفة والتحرك المصارعي'},
      {'category': 'قدرات بدنية خاصة', 'target_capacities': 'القدرة العضلية'},
    ], intensity: 'مرتفعة');
    expect(ranked.first['category'], 'قدرات بدنية خاصة');
  });

  test('competitive method prioritizes technical and tactical exercises', () {
    final ranked = WrestlingExerciseSelectionEngine.rankCandidates([
      {'category': 'قدرات بدنية عامة', 'target_capacities': 'تحمل عام'},
      {'category': 'تدريبات تكتيكية', 'target_capacities': 'الدفاع والهجوم'},
    ], intensity: 'متوسطة', trainingMethod: 'تنافسي');
    expect(ranked.first['category'], 'تدريبات تكتيكية');
  });

  test('constraints-led method prioritizes skill and tactical tasks', () {
    final ranked = WrestlingExerciseSelectionEngine.rankCandidates([
      {'category': 'قدرات بدنية عامة', 'target_capacities': 'تحمل عام'},
      {'category': 'مهارات فنية', 'target_capacities': 'مهارة الهجوم',
        'wrestling_situation': 'موقف هجومي', 'technical_focus': 'الدخول للإسقاط'},
    ], intensity: 'متوسطة', trainingMethod: 'مواقف مقيدة');
    expect(ranked.first['category'], 'مهارات فنية');
  });

  test('maximum intensity ranks recovery last', () {
    final ranked = WrestlingExerciseSelectionEngine.rankCandidates([
      {'category': 'استشفاء ووقاية', 'target_capacities': 'المرونة'},
      {'category': 'قدرات بدنية خاصة', 'target_capacities': 'القدرة العضلية'},
    ], intensity: 'قصوى');
    expect(ranked.first['category'], 'قدرات بدنية خاصة');
  });

  test('general preparation phase prioritizes general physical work', () {
    final ranked = WrestlingExerciseSelectionEngine.rankCandidates([
      {'category': 'تدريبات تكتيكية', 'target_capacities': 'هجوم ودفاع'},
      {'category': 'قدرات بدنية عامة', 'target_capacities': 'التحمل العام'},
    ], intensity: 'متوسطة', phase: 'الإعداد العام');
    expect(ranked.first['category'], 'قدرات بدنية عامة');
  });

  test('specific preparation phase prioritizes wrestling-specific physical work', () {
    final ranked = WrestlingExerciseSelectionEngine.rankCandidates([
      {'category': 'قدرات بدنية عامة', 'target_capacities': 'التحمل العام'},
      {'category': 'قدرات بدنية خاصة', 'target_capacities': 'القوة الخاصة بالمصارعة'},
    ], intensity: 'متوسطة', phase: 'الإعداد الخاص');
    expect(ranked.first['category'], 'قدرات بدنية خاصة');
  });

  test('pre-competition phase prioritizes technical and tactical work', () {
    final ranked = WrestlingExerciseSelectionEngine.rankCandidates([
      {'category': 'قدرات بدنية عامة', 'target_capacities': 'التحمل العام'},
      {'category': 'تدريبات تكتيكية', 'target_capacities': 'هجوم ودفاع'},
    ], intensity: 'متوسطة', phase: 'ما قبل المنافسات');
    expect(ranked.first['category'], 'تدريبات تكتيكية');
  });

  test('transition phase prioritizes recovery and general preparation', () {
    final ranked = WrestlingExerciseSelectionEngine.rankCandidates([
      {'category': 'تدريبات تكتيكية', 'target_capacities': 'مواقف تنافسية'},
      {'category': 'استشفاء ووقاية', 'target_capacities': 'استعادة ومرونة'},
    ], intensity: 'منخفضة', phase: 'المرحلة الانتقالية');
    expect(ranked.first['category'], 'استشفاء ووقاية');
  });
  
  test('candidate rotation changes selection across units and programs', () {
    final first = WrestlingExerciseSelectionEngine.rotatingCandidateIndex(
      programSeed: 10, unitIndex: 0, blockIndex: 0,
      withinBlockIndex: 0, candidateCount: 4);
    final nextUnit = WrestlingExerciseSelectionEngine.rotatingCandidateIndex(
      programSeed: 10, unitIndex: 1, blockIndex: 0,
      withinBlockIndex: 0, candidateCount: 4);
    final nextProgram = WrestlingExerciseSelectionEngine.rotatingCandidateIndex(
      programSeed: 11, unitIndex: 0, blockIndex: 0,
      withinBlockIndex: 0, candidateCount: 4);
    expect(first, isNot(nextUnit));
    expect(first, isNot(nextProgram));
  });
  test('warm-up and cool-down candidate pools rotate', () {
    final candidates = <Map<String, Object?>>[
      {'id': 1}, {'id': 2}, {'id': 3}, {'id': 4},
    ];
    final first = WrestlingExerciseSelectionEngine.rotateCandidates(
      candidates, startIndex: 0, count: 2);
    final next = WrestlingExerciseSelectionEngine.rotateCandidates(
      candidates, startIndex: 1, count: 2);
    expect(first.map((e) => e['id']).toList(), [1, 2]);
    expect(next.map((e) => e['id']).toList(), [2, 3]);
  });


}
