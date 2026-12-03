import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/services/demo_training_blueprint.dart';

void main() {
  group('DemoTrainingBlueprint', () {
    test('sample unit time is internally consistent', () {
      expect(DemoTrainingBlueprint.unitDurationMinutes, 55);
      expect(DemoTrainingBlueprint.mainPartMinutes, 40);
    });

    test('sample program phases cover the six-week example', () {
      expect(DemoTrainingBlueprint.program['weeks'], 6);
      expect(DemoTrainingBlueprint.phases, hasLength(3));
      expect(DemoTrainingBlueprint.program['sessionsPerWeek'], 3);
    });

    test('every block has a positive duration and an educational dose note', () {
      for (final block in DemoTrainingBlueprint.unitBlocks) {
        expect(block['minutes'], greaterThan(0));
        expect((block['dose'] as String).isNotEmpty, isTrue);
      }
    });
  });
}
