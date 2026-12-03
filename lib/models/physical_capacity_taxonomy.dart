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
    'القوة العضلية': ['القوة القصوى', 'القوة المميزة بالسرعة (القدرة العضلية)', 'تحمل القوة'],
    'التحمل': ['التحمل العام', 'التحمل الخاص'],
    'السرعة': ['سرعة رد الفعل', 'السرعة الحركية', 'السرعة الانتقالية'],
    'الرشاقة': ['الرشاقة العامة', 'الرشاقة الخاصة بالمصارعة'],
    'المرونة': ['المرونة الخاصة الإيجابية', 'المرونة الخاصة السلبية'],
  };

  // Legacy test-category names are mapped to the user's approved five-capacity hierarchy.
  static const Map<String, PhysicalCapacityBranch> _categories = {
    'القدرة العضلية العامة': PhysicalCapacityBranch(
      capacity: 'القوة العضلية', scope: 'عامة', subcategory: 'القوة المميزة بالسرعة (القدرة العضلية)'),
    'القوة العضلية العامة': PhysicalCapacityBranch(
      capacity: 'القوة العضلية', scope: 'عامة', subcategory: 'القوة القصوى'),
    'تحمل القوة العامة': PhysicalCapacityBranch(
      capacity: 'القوة العضلية', scope: 'عامة', subcategory: 'تحمل القوة'),
    'القوة الخاصة بالمصارعة': PhysicalCapacityBranch(
      capacity: 'القوة العضلية', scope: 'خاصة بالمصارعة', subcategory: 'القوة القصوى'),
    'السرعة العامة': PhysicalCapacityBranch(
      capacity: 'السرعة', scope: 'عامة', subcategory: 'السرعة الانتقالية'),
    'سرعة رد الفعل العامة': PhysicalCapacityBranch(
      capacity: 'السرعة', scope: 'عامة', subcategory: 'سرعة رد الفعل'),
    'السرعة الحركية العامة': PhysicalCapacityBranch(
      capacity: 'السرعة', scope: 'عامة', subcategory: 'السرعة الحركية'),
    'السرعة الانتقالية العامة': PhysicalCapacityBranch(
      capacity: 'السرعة', scope: 'عامة', subcategory: 'السرعة الانتقالية'),
    'السرعة والرشاقة الخاصة': PhysicalCapacityBranch(
      capacity: 'الرشاقة', scope: 'خاصة بالمصارعة', subcategory: 'الرشاقة الخاصة بالمصارعة'),
    'القدرة الخاصة بالمصارعة': PhysicalCapacityBranch(
      capacity: 'السرعة', scope: 'خاصة بالمصارعة', subcategory: 'السرعة الحركية'),
    'الرشاقة العامة': PhysicalCapacityBranch(
      capacity: 'الرشاقة', scope: 'عامة', subcategory: 'الرشاقة العامة'),
    'التوازن والتوافق': PhysicalCapacityBranch(
      capacity: 'الرشاقة', scope: 'عامة', subcategory: 'الرشاقة العامة'),
    'المرونة': PhysicalCapacityBranch(
      capacity: 'المرونة', scope: 'خاصة بالمصارعة', subcategory: 'المرونة الخاصة الإيجابية'),
    'المرونة الإيجابية': PhysicalCapacityBranch(
      capacity: 'المرونة', scope: 'خاصة بالمصارعة', subcategory: 'المرونة الخاصة الإيجابية'),
    'المرونة السلبية': PhysicalCapacityBranch(
      capacity: 'المرونة', scope: 'خاصة بالمصارعة', subcategory: 'المرونة الخاصة السلبية'),
    'التحمل الدوري التنفسي': PhysicalCapacityBranch(
      capacity: 'التحمل', scope: 'عامة', subcategory: 'التحمل العام'),
    'تحمل الأداء الخاص': PhysicalCapacityBranch(
      capacity: 'التحمل', scope: 'خاصة بالمصارعة', subcategory: 'التحمل الخاص'),
    'تحمل السرعة الخاص': PhysicalCapacityBranch(
      capacity: 'التحمل', scope: 'خاصة بالمصارعة', subcategory: 'التحمل الخاص'),
    'التحمل الهوائي الخاص': PhysicalCapacityBranch(
      capacity: 'التحمل', scope: 'خاصة بالمصارعة', subcategory: 'التحمل الخاص'),
    'التحمل اللاهوائي الخاص': PhysicalCapacityBranch(
      capacity: 'التحمل', scope: 'خاصة بالمصارعة', subcategory: 'التحمل الخاص'),
    'التحمل الخاص بالمصارعة': PhysicalCapacityBranch(
      capacity: 'التحمل', scope: 'خاصة بالمصارعة', subcategory: 'التحمل الخاص'),
  };

    'التحمل العام': PhysicalCapacityBranch(
      capacity: 'التحمل', scope: '', subcategory: 'التحمل العام'),
    'التحمل الخاص بالمصارعة': PhysicalCapacityBranch(
      capacity: 'التحمل', scope: '', subcategory: 'التحمل الخاص'),
    'سرعة رد الفعل': PhysicalCapacityBranch(
      capacity: 'السرعة', scope: '', subcategory: 'سرعة رد الفعل'),
    'السرعة الحركية': PhysicalCapacityBranch(
      capacity: 'السرعة', scope: '', subcategory: 'السرعة الحركية'),
    'السرعة الانتقالية': PhysicalCapacityBranch(
      capacity: 'السرعة', scope: '', subcategory: 'السرعة الانتقالية'),
    'الرشاقة الخاصة بالمصارعة': PhysicalCapacityBranch(
      capacity: 'الرشاقة', scope: '', subcategory: 'الرشاقة الخاصة بالمصارعة'),
    'المرونة الخاصة الإيجابية': PhysicalCapacityBranch(
      capacity: 'المرونة', scope: '', subcategory: 'المرونة الخاصة الإيجابية'),
    'المرونة الخاصة السلبية': PhysicalCapacityBranch(
      capacity: 'المرونة', scope: '', subcategory: 'المرونة الخاصة السلبية'),
  static PhysicalCapacityBranch classify(String testCategory) =>
      _categories[testCategory] ??
      PhysicalCapacityBranch(
        capacity: 'غير مصنف',
        scope: 'عامة',
        subcategory: testCategory,
      );

  static const Map<String, Map<String, List<String>>> subcategories = {
    'القوة العضلية': {
      '': ['القوة القصوى', 'القوة المميزة بالسرعة (القدرة العضلية)', 'تحمل القوة'],
    },
    'التحمل': {
      '': ['التحمل العام', 'التحمل الخاص'],
    },
    'السرعة': {
      '': ['سرعة رد الفعل', 'السرعة الحركية', 'السرعة الانتقالية'],
    },
    'الرشاقة': {
      '': ['الرشاقة العامة', 'الرشاقة الخاصة بالمصارعة'],
    },
    'المرونة': {
      '': ['المرونة الخاصة الإيجابية', 'المرونة الخاصة السلبية'],
    },
  };

  static const Map<String, List<String>> measurementUnits = {
    'القوة العضلية': ['كجم', 'نيوتن', 'واط', 'تكرار'],
    'التحمل': ['ثانية', 'دقيقة', 'متر', 'تكرار', 'مرحلة/مستوى'],
    'السرعة': ['ثانية', 'مللي ثانية', 'متر/ثانية'],
    'الرشاقة': ['ثانية', 'عدد الأخطاء', 'درجة تقييم'],
    'المرونة': ['سم', 'درجة زاوية'],
  };

  static const List<String> scopes = ['عامة', 'خاصة بالمصارعة'];
}
