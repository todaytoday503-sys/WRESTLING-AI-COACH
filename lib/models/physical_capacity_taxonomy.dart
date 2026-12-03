/// Unified physical-capacity taxonomy for freestyle and Greco-Roman wrestling.
/// Test units remain properties of each test protocol, not of the capacity label.
class PhysicalCapacityBranch {
  final String capacity;
  final String scope;
  final String subcategory;

  const PhysicalCapacityBranch({
    required this.capacity,
    required this.scope,
    required this.subcategory,
  });

  Map<String, String> toMap() => {
    'physical_capacity': capacity,
    'capacity_scope': scope,
    'capacity_subcategory': subcategory,
  };
}

class PhysicalCapacityTaxonomy {
  static const List<String> capacities = [
    'القوة العضلية', 'التحمل', 'السرعة', 'الرشاقة', 'المرونة',
  ];

  static const Map<String, List<String>> branches = {
    'القوة العضلية': ['عامة', 'خاصة بالمصارعة'],
    'التحمل': ['عام', 'خاص بالمصارعة'],
    'السرعة': ['عامة', 'خاصة بالمصارعة'],
    'الرشاقة': ['عامة', 'خاصة بالمصارعة'],
    'المرونة': ['عامة', 'خاصة بالمصارعة'],
  };

  static const Map<String, PhysicalCapacityBranch> _categories = {
    'القدرة العضلية العامة': PhysicalCapacityBranch(
      capacity: 'القوة العضلية', scope: 'عامة', subcategory: 'القوة المميزة بالسرعة (القدرة العضلية)'),
    'القوة العضلية العامة': PhysicalCapacityBranch(
      capacity: 'القوة العضلية', scope: 'عامة', subcategory: 'القوة القصوى'),
    'تحمل القوة العامة': PhysicalCapacityBranch(
      capacity: 'القوة العضلية', scope: 'عامة', subcategory: 'تحمل القوة'),
    'القوة الخاصة بالمصارعة': PhysicalCapacityBranch(
      capacity: 'القوة العضلية', scope: 'خاصة بالمصارعة', subcategory: 'القوة الخاصة بالمصارعة'),
    'السرعة العامة': PhysicalCapacityBranch(
      capacity: 'السرعة', scope: 'عامة', subcategory: 'سرعة رد الفعل والسرعة الحركية والانتقالية'),
    'السرعة والرشاقة الخاصة': PhysicalCapacityBranch(
      capacity: 'السرعة', scope: 'خاصة بالمصارعة', subcategory: 'سرعة تنفيذ المهارة والتحرك في وضع المصارعة'),
    'القدرة الخاصة بالمصارعة': PhysicalCapacityBranch(
      capacity: 'السرعة', scope: 'خاصة بالمصارعة', subcategory: 'سرعة تنفيذ المهارة'),
    'الرشاقة العامة': PhysicalCapacityBranch(
      capacity: 'الرشاقة', scope: 'عامة', subcategory: 'تغيير الاتجاه والتوافق الحركي'),
    'التوازن والتوافق': PhysicalCapacityBranch(
      capacity: 'الرشاقة', scope: 'عامة', subcategory: 'التوازن والتوافق الحركي'),
    'المرونة': PhysicalCapacityBranch(
      capacity: 'المرونة', scope: 'عامة', subcategory: 'المرونة العامة'),
    'التحمل الدوري التنفسي': PhysicalCapacityBranch(
      capacity: 'التحمل', scope: 'عام', subcategory: 'التحمل الهوائي العام'),
    'تحمل الأداء الخاص': PhysicalCapacityBranch(
      capacity: 'التحمل', scope: 'خاص بالمصارعة', subcategory: 'تحمل الأداء وتحمل السرعة'),
    'التحمل الخاص بالمصارعة': PhysicalCapacityBranch(
      capacity: 'التحمل', scope: 'خاص بالمصارعة', subcategory: 'التحمل الهوائي واللاهوائي الخاص'),
  };

  static PhysicalCapacityBranch classify(String testCategory) =>
      _categories[testCategory] ??
      PhysicalCapacityBranch(
        capacity: 'غير مصنف',
        scope: 'عام',
        subcategory: testCategory,
      );

  static const List<String> scopes = ['عامة', 'عام', 'خاصة بالمصارعة', 'خاص بالمصارعة'];
}
