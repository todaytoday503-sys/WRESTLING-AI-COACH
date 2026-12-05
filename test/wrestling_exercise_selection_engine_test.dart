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

  test('maximum intensity ranks recovery last', () {
    final ranked = WrestlingExerciseSelectionEngine.rankCandidates([
      {'category': 'استشفاء ووقاية', 'target_capacities': 'المرونة'},
      {'category': 'قدرات بدنية خاصة', 'target_capacities': 'القدرة العضلية'},
    ], intensity: 'قصوى');
    expect(ranked.first['category'], 'قدرات بدنية خاصة');
  });
}
