import 'package:flutter_test/flutter_test.dart';
import 'package:wrestling_ai_coach/models/physical_capacity_taxonomy.dart';

void main() {
  group('PhysicalCapacityTaxonomy', () {
    test('defines the five approved physical capacities', () {
      expect(PhysicalCapacityTaxonomy.capacities, [
        'القوة العضلية', 'التحمل', 'السرعة', 'الرشاقة', 'المرونة',
      ]);
    });

    test('provides exactly the approved subcategories for each capacity', () {
      expect(PhysicalCapacityTaxonomy.branches['القوة العضلية'], [
        'القوة القصوى', 'القوة المميزة بالسرعة (القدرة العضلية)', 'تحمل القوة',
      ]);
      expect(PhysicalCapacityTaxonomy.branches['التحمل'], ['التحمل العام', 'التحمل الخاص']);
      expect(PhysicalCapacityTaxonomy.branches['السرعة'], [
        'سرعة رد الفعل', 'السرعة الحركية', 'السرعة الانتقالية',
      ]);
      expect(PhysicalCapacityTaxonomy.branches['الرشاقة'], [
        'الرشاقة العامة', 'الرشاقة الخاصة بالمصارعة',
      ]);
      expect(PhysicalCapacityTaxonomy.branches['المرونة'], [
        'المرونة الخاصة الإيجابية', 'المرونة الخاصة السلبية',
      ]);
    });

    test('maps existing general and specific test categories to the taxonomy', () {
      final explosive = PhysicalCapacityTaxonomy.classify('القدرة العضلية العامة');
      expect(explosive.capacity, 'القوة العضلية');
      expect(explosive.scope, 'عامة');
      expect(explosive.subcategory, contains('القوة المميزة بالسرعة'));

      final wrestlingEndurance = PhysicalCapacityTaxonomy.classify('تحمل الأداء الخاص');
      expect(wrestlingEndurance.capacity, 'التحمل');
      expect(wrestlingEndurance.scope, 'خاصة بالمصارعة');
      expect(wrestlingEndurance.subcategory, 'التحمل الخاص');
    });


    test('maps existing test categories to selectable subcategory labels', () {
      expect(PhysicalCapacityTaxonomy.classify('تحمل الأداء الخاص').subcategory, 'التحمل الخاص');
      expect(PhysicalCapacityTaxonomy.classify('التحمل الدوري التنفسي').subcategory, 'التحمل العام');
      expect(PhysicalCapacityTaxonomy.classify('السرعة العامة').subcategory, 'السرعة الانتقالية');
      expect(PhysicalCapacityTaxonomy.classify('الرشاقة العامة').subcategory, 'الرشاقة العامة');
      expect(PhysicalCapacityTaxonomy.classify('المرونة').subcategory, 'المرونة الخاصة الإيجابية');
      expect(PhysicalCapacityTaxonomy.classify('القوة العضلية العامة').subcategory, 'القوة القصوى');
    });

    test('maps all newly approved test categories to the exact approved subcategories', () {
      expect(PhysicalCapacityTaxonomy.classify('التحمل العام').subcategory, 'التحمل العام');
      expect(PhysicalCapacityTaxonomy.classify('التحمل الخاص بالمصارعة').subcategory, 'التحمل الخاص');
      expect(PhysicalCapacityTaxonomy.classify('سرعة رد الفعل').subcategory, 'سرعة رد الفعل');
      expect(PhysicalCapacityTaxonomy.classify('السرعة الحركية').subcategory, 'السرعة الحركية');
      expect(PhysicalCapacityTaxonomy.classify('السرعة الانتقالية').subcategory, 'السرعة الانتقالية');
      expect(PhysicalCapacityTaxonomy.classify('الرشاقة العامة').subcategory, 'الرشاقة العامة');
      expect(PhysicalCapacityTaxonomy.classify('الرشاقة الخاصة بالمصارعة').subcategory, 'الرشاقة الخاصة بالمصارعة');
      expect(PhysicalCapacityTaxonomy.classify('المرونة الخاصة الإيجابية').subcategory, 'المرونة الخاصة الإيجابية');
      expect(PhysicalCapacityTaxonomy.classify('المرونة الخاصة السلبية').subcategory, 'المرونة الخاصة السلبية');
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
