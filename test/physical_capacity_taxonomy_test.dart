import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/models/physical_capacity_taxonomy.dart';

void main() {
  group('PhysicalCapacityTaxonomy', () {
    test('defines the five approved physical capacities', () {
      expect(PhysicalCapacityTaxonomy.capacities, [
        'القوة العضلية', 'التحمل', 'السرعة', 'الرشاقة', 'المرونة',
      ]);
    });

    test('provides general and wrestling-specific branches for every capacity', () {
      for (final capacity in PhysicalCapacityTaxonomy.capacities) {
        expect(PhysicalCapacityTaxonomy.subcategories[capacity], isNotNull);
        expect(PhysicalCapacityTaxonomy.subcategories[capacity]!.keys,
            containsAll(['عامة', 'خاصة بالمصارعة']));
        expect(PhysicalCapacityTaxonomy.subcategories[capacity]!['عامة'], isNotEmpty);
        expect(PhysicalCapacityTaxonomy.subcategories[capacity]!['خاصة بالمصارعة'], isNotEmpty);
      }
    });

    test('maps existing general and specific test categories to the taxonomy', () {
      final explosive = PhysicalCapacityTaxonomy.classify('القدرة العضلية العامة');
      expect(explosive.capacity, 'القوة العضلية');
      expect(explosive.scope, 'عامة');
      expect(explosive.subcategory, contains('القوة المميزة بالسرعة'));

      final wrestlingEndurance = PhysicalCapacityTaxonomy.classify('تحمل الأداء الخاص');
      expect(wrestlingEndurance.capacity, 'التحمل');
      expect(wrestlingEndurance.scope, 'خاصة بالمصارعة');
      expect(wrestlingEndurance.subcategory, 'تحمل الأداء وتحمل السرعة');
    });


    test('maps existing test categories to selectable subcategory labels', () {
      expect(PhysicalCapacityTaxonomy.classify('تحمل الأداء الخاص').subcategory, 'تحمل الأداء');
      expect(PhysicalCapacityTaxonomy.classify('التحمل الدوري التنفسي').subcategory, 'التحمل العام');
      expect(PhysicalCapacityTaxonomy.classify('السرعة العامة').subcategory, 'السرعة الانتقالية');
      expect(PhysicalCapacityTaxonomy.classify('الرشاقة العامة').subcategory, 'تغيير الاتجاه');
      expect(PhysicalCapacityTaxonomy.classify('المرونة').subcategory, 'المرونة العامة الإيجابية');
      expect(PhysicalCapacityTaxonomy.classify('القوة العضلية العامة').subcategory, 'القوة القصوى');
    });

    test('defines units as test-dependent examples for all five capacities', () {
      for (final capacity in PhysicalCapacityTaxonomy.capacities) {
        expect(PhysicalCapacityTaxonomy.measurementUnits[capacity], isNotEmpty);
      }
      expect(PhysicalCapacityTaxonomy.measurementUnits['القوة العضلية'], contains('كجم'));
      expect(PhysicalCapacityTaxonomy.measurementUnits['التحمل'], contains('دقيقة'));
      expect(PhysicalCapacityTaxonomy.measurementUnits['السرعة'], contains('ثانية'));
      expect(PhysicalCapacityTaxonomy.measurementUnits['الرشاقة'], contains('عدد الأخطاء'));
      expect(PhysicalCapacityTaxonomy.measurementUnits['المرونة'], contains('درجة زاوية'));
    });

    test('does not silently assign unknown custom test categories to a capacity', () {
      final result = PhysicalCapacityTaxonomy.classify('اختبار مخصص جديد');
      expect(result.capacity, 'غير مصنف');
      expect(result.subcategory, 'اختبار مخصص جديد');
    });

    test('preserves classification metadata for saved assessment records', () {
      final result = PhysicalCapacityTaxonomy.classify('السرعة العامة').toMap();
      expect(result['physical_capacity'], 'السرعة');
      expect(result['capacity_scope'], 'عامة');
      expect(result['capacity_subcategory'], contains('سرعة'));
    });
  });
}
