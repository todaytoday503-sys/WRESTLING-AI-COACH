/// Educational, fictional blueprint used only by the isolated demo workflow.
/// It is not a validated prescription or an automatic training recommendation.
class DemoTrainingBlueprint {
  static const Map<String, Object> program = {
    'title': 'برنامج توضيحي لتطوير الانتقال بين الهجوم والدفاع',
    'weeks': 6,
    'sessionsPerWeek': 3,
    'audience': 'مثال تعليمي لناشئ في مرحلة تعلم المهارة',
  };

  static const List<Map<String, Object>> phases = [
    {
      'name': 'مرحلة التأسيس',
      'weeks': '1–2',
      'focus': 'الوقفة والتحرك والتحكم في المسافة وتكرار الأداء الفني في مواقف بسيطة.',
    },
    {
      'name': 'مرحلة الربط والاستجابة',
      'weeks': '3–4',
      'focus': 'ربط الخداع والدخول الفني بإشارة الشريك، ثم تعلم الاستجابة الدفاعية المناسبة.',
    },
    {
      'name': 'مرحلة المواقف المقيدة',
      'weeks': '5–6',
      'focus': 'اختيار القرار بين استكمال الهجوم أو الدفاع أو التحول إلى هجوم مضاد داخل مواقف آمنة ومحددة.',
    },
  ];

  /// Example 55-minute session. Minutes add to 10 + 40 + 5.
  static const List<Map<String, Object>> unitBlocks = [
    {
      'title': 'الإحماء والإعداد الحركي',
      'minutes': 10,
      'content': 'حركة عامة، تحريك المفاصل، ثم الوقفة والتحرك في مساحة مناسبة.',
      'dose': '4 دقائق حركة عامة + 3 دقائق حركة مفاصل + 3 دقائق وقفة وتحرك.',
    },
    {
      'title': 'التحرك والتمركز',
      'minutes': 8,
      'content': 'تدريبات التحرك في وضع المصارعة وتغيير الاتجاه والمحافظة على الاتزان.',
      'dose': '4 جولات تعليمية قصيرة؛ يضبط المدرب زمن الأداء والراحة حسب جودة الحركة.',
    },
    {
      'title': 'التعلم الفني',
      'minutes': 10,
      'content': 'تغيير المستوى والدخول الفني ثم استعادة الوقفة والتحكم.',
      'dose': 'مجموعتان تعليميتان؛ تكرارات فنية قليلة بجودة عالية وتوقف عند تدهور الأداء.',
    },
    {
      'title': 'الاستجابة لمثير الشريك',
      'minutes': 10,
      'content': 'استجابة هجومية أو دفاعية لإشارة أو حركة شريك متفق عليها.',
      'dose': 'مثال تنظيمي: 5 جولات (دقيقة أداء + دقيقة راحة/تغذية راجعة).',
    },
    {
      'title': 'مواقف مصارعة مقيدة',
      'minutes': 8,
      'content': 'موقف يبدأ بهجوم غير مكتمل، ويختار اللاعب الاستمرار أو الدفاع أو التحول.',
      'dose': '4 جولات (دقيقة موقف + دقيقة راحة ومراجعة)، مع قواعد أمان واضحة.',
    },
    {
      'title': 'تغذية راجعة وانتقال',
      'minutes': 4,
      'content': 'مراجعة فنية قصيرة، شرب الماء، وتجهيز ختام الوحدة.',
      'dose': 'ملاحظات محددة على قرار واحد وجودة الأداء، دون تصنيف معياري.',
    },
    {
      'title': 'التهدئة والختام',
      'minutes': 5,
      'content': 'خفض تدريجي للنشاط وتنفس وحركة خفيفة ومراجعة إحساس اللاعب.',
      'dose': '5 دقائق هادئة؛ لا تُستخدم لتقييم طبي.',
    },
  ];

  static int get unitDurationMinutes => unitBlocks.fold(
      0, (total, block) => total + (block['minutes'] as int));

  static int get mainPartMinutes => unitBlocks
      .where((block) => block['title'] != 'الإحماء والإعداد الحركي' &&
          block['title'] != 'التهدئة والختام')
      .fold(0, (total, block) => total + (block['minutes'] as int));
}
