import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/models/athlete.dart';

void main() {
  test('optional sex round-trips through athlete database map', () {
    final athlete = Athlete(
      id: 12,
      name: 'لاعب',
      createdAt: '2026-12-11T00:00:00.000',
      sex: 'أنثى',
      wrestlingStyle: 'حرة',
      trainingLevel: 'متقدم',
    );
    final restored = Athlete.fromMap(athlete.toMap());
    expect(restored.sex, 'أنثى');
    expect(restored.id, 12);
  });

  test('legacy athlete rows without sex remain valid and unspecified', () {
    final restored = Athlete.fromMap({
      'id': 13,
      'name': 'لاعب قديم',
      'created_at': '2025-01-01T00:00:00.000',
    });
    expect(restored.sex, isNull);
    expect(restored.name, 'لاعب قديم');
  });
}
