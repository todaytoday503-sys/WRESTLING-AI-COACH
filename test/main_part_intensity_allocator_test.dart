import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/main_part_intensity_allocator.dart';

void main() {
  List<Map<String, Object?>> drills(List<int> seconds) => [
    for (var i = 0; i < seconds.length; i++)
      {'id': i + 1, 'allocated_seconds': seconds[i]},
  ];

  double average(Map<int, String> assigned, List<int> seconds) {
    const scores = {'منخفض': 1.0, 'متوسط': 2.0, 'عالي': 3.0, 'أقصى': 4.0};
    var weighted = 0.0;
    var total = 0;
    for (var i = 0; i < seconds.length; i++) {
      weighted += scores[assigned[i + 1]]! * seconds[i];
      total += seconds[i];
    }
    return weighted / total;
  }

  test('high unit varies medium and maximum while weighted mean remains high', () {
    final durations = [60, 60, 60, 60];
    final assigned = MainPartIntensityAllocator.assign(drills(durations), 'عالي');
    expect(assigned.values.toSet(), containsAll({'متوسط', 'أقصى'}));
    expect(average(assigned, durations), inInclusiveRange(2.5, 3.5));
  });

  test('moderate unit varies low and high while weighted mean remains moderate', () {
    final durations = [60, 60, 60, 60];
    final assigned = MainPartIntensityAllocator.assign(drills(durations), 'متوسط');
    expect(assigned.values.toSet(), containsAll({'منخفض', 'عالي'}));
    expect(average(assigned, durations), inInclusiveRange(1.5, 2.5));
  });

  test('keeps target label when mixed labels cannot preserve the target band', () {
    final durations = [80, 20];
    final assigned = MainPartIntensityAllocator.assign(drills(durations), 'عالي');
    expect(assigned.values.toSet(), {'عالي'});
    expect(average(assigned, durations), 3.0);
  });

  test('maximum and low units retain their target label when no safe adjacent band exists', () {
    expect(MainPartIntensityAllocator.assign(drills([60, 60]), 'أقصى').values.toSet(), {'أقصى'});
    expect(MainPartIntensityAllocator.assign(drills([60, 60]), 'منخفض').values.toSet(), {'منخفض'});
  });
}
