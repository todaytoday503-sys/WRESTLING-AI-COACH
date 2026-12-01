import 'dart:convert';

import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../models/athlete.dart';

class _SkillDefinition {
  final String name;
  final String category;
  final String description;
  final String style; // both, حرة, رومانية

  const _SkillDefinition(this.name, this.category, this.description,
      {this.style = 'both'});
}

const _skills = <_SkillDefinition>[
  _SkillDefinition('الوقفة الأساسية والتحكم في المسافة', 'مهارات مشتركة',
      'توازن الجسم، وضع الرأس واليدين، والتحكم في المسافة مع المنافس.'),
  _SkillDefinition('التحرك والتمركز على البساط', 'مهارات مشتركة',
      'التحرك للأمام والخلف والجانبين مع الحفاظ على الوضع والاستعداد.'),
  _SkillDefinition('مسك المنافس والتحكم في الذراعين', 'مهارات مشتركة',
      'اختيار المسكة، كسر المسكة، والتحكم دون فقد الاتزان.'),
  _SkillDefinition('تغيير المستوى والخداع الحركي', 'مهارات مشتركة',
      'تغيير المستوى والتوقيت والخداع لتهيئة فرصة هجومية.'),
  _SkillDefinition('الاختراق للهجوم على الرجلين', 'هجوم من الوقوف',
      'الدخول الصحيح، وضع الرأس والجذع، إكمال الهجوم والسيطرة.'),
  _SkillDefinition('الهجوم من مسك الذراع والجذع', 'هجوم من الوقوف',
      'إنشاء السيطرة، استغلال رد فعل المنافس، وإتمام الإسقاط.'),
  _SkillDefinition('الدفاع ضد الاختراق', 'دفاع وهجوم مضاد',
      'الاستجابة المبكرة، إبعاد الرجلين، التحكم بالرأس والذراعين، واستعادة الوضع.'),
  _SkillDefinition('الهجوم المضاد بعد الدفاع', 'دفاع وهجوم مضاد',
      'الانتقال السريع من إيقاف الهجوم إلى السيطرة أو التسجيل.'),
  _SkillDefinition('الانتقال بين الهجوم والدفاع', 'التحولات واتخاذ القرار',
      'اختيار الاستجابة المناسبة للموقف دون توقف أو فقد التوازن.'),
  _SkillDefinition('اختيار المهارة المناسبة للموقف', 'التحولات واتخاذ القرار',
      'ملاءمة القرار الفني للمسافة والاتجاه ورد فعل المنافس ونتيجة المباراة.'),
  _SkillDefinition('التسليم والسيطرة في الوضع الأرضي', 'مهارات الأرضي',
      'تثبيت الوضع، السيطرة على الجذع، ومنع المنافس من استعادة وضعه.'),
  _SkillDefinition('الدوران أو القلب من أعلى', 'مهارات الأرضي',
      'تنفيذ الدوران مع التحكم في مركز ثقل المنافس واستمرار السيطرة.'),
  _SkillDefinition('الدفاع من أسفل واستعادة الوضع', 'مهارات الأرضي',
      'منع السيطرة، خلق مساحة، واستعادة وضع الوقوف أو الوضع الآمن.'),
  _SkillDefinition('الدخول إلى الرجلين وإنهاء الهجوم', 'مهارات المصارعة الحرة',
      'تنفيذ هجوم الرجلين وإنهاؤه وفق قواعد المصارعة الحرة.', style: 'حرة'),
  _SkillDefinition('الدفاع عن هجمات الرجلين', 'مهارات المصارعة الحرة',
      'إيقاف هجمات الرجلين والتحول إلى وضع هجومي.', style: 'حرة'),
  _SkillDefinition('الرميات من مسك الجذع والذراع', 'مهارات المصارعة الرومانية',
      'إنشاء المسكة وتنفيذ الرمية مع المحافظة على السيطرة.', style: 'رومانية'),
  _SkillDefinition('الرميات من أعلى الجسم', 'مهارات المصارعة الرومانية',
      'توظيف مسكات أعلى الجسم والتوازن والتوقيت لإتمام الرمية.', style: 'رومانية'),
  _SkillDefinition('مسك الرجل الواحدة وإنهاء الإسقاط', 'مهارات المصارعة الحرة',
      'الدخول والسيطرة على رجل واحدة، كسر الاتزان، وإنهاء الإسقاط.', style: 'حرة'),
  _SkillDefinition('مسك الرجلين والإسقاط', 'مهارات المصارعة الحرة',
      'الدخول المزدوج، وضع الرأس والكتفين، والتحكم أثناء الإنهاء.', style: 'حرة'),
  _SkillDefinition('الخطاف أو التقاط الكاحل', 'مهارات المصارعة الحرة',
      'استغلال حركة المنافس والتوقيت للوصول إلى الكاحل وإتمام الإسقاط.', style: 'حرة'),
  _SkillDefinition('السحب والدوران حول المنافس', 'مهارات المصارعة الحرة',
      'استخدام السحب وتغيير الزاوية للوصول إلى السيطرة الخلفية.', style: 'حرة'),
  _SkillDefinition('الدفاع بالابتعاد والتحكم بالرأس والذراع', 'مهارات المصارعة الحرة',
      'إيقاف الدخول مع المحافظة على الاتزان والمسافة والقدرة على الهجوم المضاد.', style: 'حرة'),
  _SkillDefinition('مسكة الوسط والرمي بالقوس', 'مهارات المصارعة الرومانية',
      'إنشاء مسكة الوسط، تحميل المنافس، وتنفيذ الرمية مع التحكم في الهبوط.', style: 'رومانية'),
  _SkillDefinition('الرمي من مسكة الذراع والرأس', 'مهارات المصارعة الرومانية',
      'توظيف مسكة الذراع والرأس والتوقيت لتنفيذ الرمية بأمان وفاعلية.', style: 'رومانية'),
  _SkillDefinition('الرفع والرمي من الأرضي', 'مهارات المصارعة الرومانية',
      'السيطرة على الجذع والرفع والتنفيذ وفق قواعد الوضع الأرضي.', style: 'رومانية'),
  _SkillDefinition('الدفاع من مسكات الجذع في الأرضي', 'مهارات المصارعة الرومانية',
      'منع إحكام المسكة والحفاظ على وضع الجسم ومنع الدوران.', style: 'رومانية'),
  _SkillDefinition('الدوران من مسكة الوسط في الأرضي', 'مهارات المصارعة الرومانية',
      'تنفيذ الدوران من مسكة الوسط مع التحكم واستمرار الحركة الفنية.', style: 'رومانية'),
  _SkillDefinition('العبور خلف المنافس والسيطرة الخلفية', 'مهارات الأرضي',
      'الانتقال إلى خلف المنافس وتثبيت السيطرة دون فقد التوازن.'),
  _SkillDefinition('الهروب من السيطرة الأرضية', 'مهارات الأرضي',
      'خلق مساحة والتحرك الفني لاستعادة وضع آمن أو الوقوف.'),
  _SkillDefinition('الربط بين هجومين متتابعين', 'التحولات واتخاذ القرار',
      'الانتقال من محاولة هجومية أولى إلى هجوم تالٍ وفق رد فعل المنافس.'),
  _SkillDefinition('استغلال حافة البساط وتغيير الاتجاه', 'التحولات واتخاذ القرار',
      'اختيار الاتجاه والتوقيت مع مراعاة موقع المنافس وحدود البساط.'),
];

class SkillsScreen extends StatefulWidget {
  const SkillsScreen({super.key});

  @override
  State<SkillsScreen> createState() => _SkillsScreenState();
}

class _SkillsScreenState extends State<SkillsScreen> {
  List<Athlete> _athletes = [];
  Athlete? _athlete;
  bool _loading = true;
  bool _saving = false;
  String _category = 'مهارات مشتركة';
  String _assessmentContext = 'أداء مهاري مع شريك متعاون';
  final _notes = TextEditingController();
  final Map<String, int> _ratings = {
    'الصحة الفنية': 3,
    'سرعة التنفيذ': 3,
    'الفاعلية': 3,
    'الثبات والتكرارية': 3,
  };

  List<String> get _categories => _skills
      .where((s) => s.style == 'both' || s.style == _athlete?.wrestlingStyle)
      .map((s) => s.category)
      .toSet()
      .toList();

  List<_SkillDefinition> get _visibleSkills => _skills
      .where((s) =>
          s.category == _category &&
          (s.style == 'both' || s.style == _athlete?.wrestlingStyle))
      .toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final athletes = await AppDatabase.instance.getAthletes();
    if (!mounted) return;
    setState(() {
      _athletes = athletes;
      _loading = false;
    });
  }

  void _message(String value) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));

  Future<void> _save() async {
    if (_athlete?.id == null || _visibleSkills.isEmpty) {
      _message('اختر المصارع والمهارة أولاً');
      return;
    }
    final skill = _visibleSkills.firstWhere(
      (s) => s.name == (_selectedSkill ?? _visibleSkills.first.name),
      orElse: () => _visibleSkills.first,
    );
    final average = _ratings.values.reduce((a, b) => a + b) / _ratings.length;
    setState(() => _saving = true);
    try {
      await AppDatabase.instance.addTestRecord(
        athleteId: _athlete!.id!,
        testName: 'تقييم مهارة: ${skill.name}',
        valuesJson: jsonEncode({
          'record_type': 'skill_assessment',
          'category': skill.category,
          'wrestling_style': _athlete!.wrestlingStyle,
          'skill': skill.name,
          'description': skill.description,
          'ratings': _ratings,
          'rating_scale': '1 إلى 5؛ تقييم وصفي من المدرب وليس معيارًا مقننًا',
          'assessment_context': _assessmentContext,
          'notes': _notes.text.trim(),
        }),
        resultValue: average,
        unit: 'متوسط وصفي / 5',
        recordedAt: DateTime.now().toIso8601String(),
        notes: _notes.text.trim(),
      );
      if (!mounted) return;
      _message('تم حفظ تقييم المهارة في سجل المصارع');
      setState(() {
        _notes.clear();
        _ratings.updateAll((key, value) => 3);
      });
    } catch (e) {
      if (mounted) _message('تعذر حفظ التقييم: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skills = _visibleSkills;
    return Scaffold(
      appBar: AppBar(title: const Text('تقييم المهارات الفنية')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _athletes.isEmpty
              ? const Center(child: Text('أضف مصارعًا أولاً'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text('بطاقة تقييم الأداء المهاري',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    const Text(
                      'يسجل المدرب تقديرًا وصفيًا لكل مهارة. لا تمثل الدرجات مستويات معيارية أو حكمًا آليًا على مستوى المصارع.',
                      style: TextStyle(color: Colors.blueGrey),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<Athlete>(
                      value: _athlete,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'المصارع'),
                      items: _athletes.map((a) => DropdownMenuItem(
                        value: a,
                        child: Text('${a.name} — ${a.wrestlingStyle}'),
                      )).toList(),
                      onChanged: (value) => setState(() {
                        _athlete = value;
                        if (!_categories.contains(_category) && _categories.isNotEmpty) {
                          _category = _categories.first;
                        }
                      }),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _categories.contains(_category)
                          ? _category
                          : (_categories.isEmpty ? null : _categories.first),
                      decoration: const InputDecoration(labelText: 'مجال المهارة'),
                      items: _categories.map((c) =>
                        DropdownMenuItem(value: c, child: Text(c))).toList(),
                      onChanged: (v) => setState(() {
                        _category = v ?? _category;
                        _selectedSkill = null;
                      }),
                    ),
                    const SizedBox(height: 12),
                    if (skills.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        value: skills.any((s) => s.name == _selectedSkill)
                            ? _selectedSkill
                            : skills.first.name,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'المهارة المراد تقييمها'),
                        items: skills.map((s) => DropdownMenuItem(
                          value: s.name,
                          child: Text(s.name),
                        )).toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _selectedSkill = v);
                        },
                      ),
                      const SizedBox(height: 8),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(skills.firstWhere(
                            (s) => s.name == (_selectedSkill ?? skills.first.name),
                            orElse: () => skills.first,
                          ).description),
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _assessmentContext,
                        decoration: const InputDecoration(
                          labelText: 'سياق تقييم المهارة',
                          helperText: 'استخدم السياق نفسه عند إعادة التقييم للمقارنة.',
                        ),
                        items: const [
                          'أداء مهاري دون مقاومة',
                          'أداء مهاري مع شريك متعاون',
                          'أداء مع مقاومة محددة',
                          'موقف نزال / أداء حي',
                        ].map((value) => DropdownMenuItem(
                          value: value,
                          child: Text(value),
                        )).toList(),
                        onChanged: (value) => setState(() {
                          _assessmentContext = value ?? _assessmentContext;
                        }),
                      ),
                      const SizedBox(height: 10),
                      const Text('مقياس التقدير: 1 = يحتاج إلى تطوير، 5 = أداء متقن',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      ..._ratings.keys.map((criterion) => Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: Row(
                            children: [
                              Expanded(child: Text(criterion)),
                              DropdownButton<int>(
                                value: _ratings[criterion],
                                items: List.generate(5, (i) => i + 1)
                                    .map((n) => DropdownMenuItem(
                                      value: n,
                                      child: Text('$n'),
                                    )).toList(),
                                onChanged: (v) => setState(() => _ratings[criterion] = v ?? 3),
                              ),
                            ],
                          ),
                        ),
                      )),
                      TextField(
                        controller: _notes,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'ملاحظات فنية / أخطاء شائعة / ظروف التقييم',
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.save),
                        label: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ تقييم المهارة'),
                      ),
                    ] else
                      const Text('لا توجد مهارات متاحة لهذا الأسلوب في هذا المجال.'),
                    const SizedBox(height: 16),
                    const Text(
                      'ملاحظة منهجية: يفضل تقييم المهارة في أكثر من موقف وبواسطة مقيمين مدربين، مع وضع تعريف إجرائي واضح لكل درجة قبل استخدام النتائج في البحث أو المقارنة بين المصارعين.',
                      style: TextStyle(color: Colors.deepOrange),
                    ),
                  ],
                ),
    );
  }

  String? _selectedSkill;
}
