import 'dart:convert';

import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../models/athlete.dart';

class _SkillDefinition {
  final String name;
  final String category;
  final String description;
  const _SkillDefinition(this.name, this.category, this.description);
}

/// Unified skill-capability assessment for freestyle and Greco-Roman.
const _skills = <_SkillDefinition>[
  _SkillDefinition('المبادرة الهجومية', 'القدرات الهجومية', 'قدرة المصارع على صناعة فرص الهجوم وبدء المحاولة في التوقيت والمسافة المناسبين.'),
  _SkillDefinition('تنوع الحلول الهجومية', 'القدرات الهجومية', 'اختيار أكثر من حل هجومي وتكييف طريقة التنفيذ مع وضع المنافس ومقاومته.'),
  _SkillDefinition('دقة تنفيذ الهجوم', 'القدرات الهجومية', 'صحة التسلسل الفني والتحكم في الجسم والمنافس أثناء تنفيذ المحاولة.'),
  _SkillDefinition('إنهاء الهجوم وتحقيق السيطرة', 'القدرات الهجومية', 'تحويل بداية الهجوم إلى إتمام فني وسيطرة أو نتيجة وفق قواعد النزال.'),
  _SkillDefinition('الربط بين الهجمات', 'القدرات الهجومية', 'الانتقال المنظم إلى محاولة هجومية تالية وفق استجابة المنافس.'),
  _SkillDefinition('قراءة الهجوم والاستجابة المبكرة', 'القدرات الدفاعية', 'ملاحظة مؤشرات هجوم المنافس واختيار استجابة مناسبة قبل اكتمال المحاولة.'),
  _SkillDefinition('إيقاف الهجوم وإبطال فاعليته', 'القدرات الدفاعية', 'استخدام الوضع والمسافة والتحكم الحركي لتقليل فاعلية هجوم المنافس.'),
  _SkillDefinition('استعادة الوضع والاتزان', 'القدرات الدفاعية', 'استعادة الوضع الحركي الآمن والاتزان بعد التعرض للضغط أو فقد السيطرة.'),
  _SkillDefinition('الدفاع والهجوم المضاد', 'القدرات الدفاعية', 'الانتقال من إبطال الهجوم إلى رد هجومي مناسب دون تعريض اللاعب لفقد الاتزان.'),
  _SkillDefinition('الدفاع في المواقف الأرضية', 'القدرات الدفاعية', 'المحافظة على الوضع ومنع إحكام السيطرة واستعادة وضع مناسب وفق قواعد النزال.'),
  _SkillDefinition('قراءة المنافس والموقف', 'القدرات التكتيكية', 'تفسير المسافة والاتجاه وردود الفعل ونقاط القوة والضعف الظاهرة أثناء النزال.'),
  _SkillDefinition('اختيار التوقيت والمسافة', 'القدرات التكتيكية', 'اختيار لحظة بدء الفعل والمسافة الملائمة للموقف والمهارة المختارة.'),
  _SkillDefinition('إدارة البساط ومجال النزال', 'القدرات التكتيكية', 'توظيف الموقع والاتجاه وحدود البساط بما يخدم خطة الأداء.'),
  _SkillDefinition('اتخاذ القرار وتغيير الخطة', 'القدرات التكتيكية', 'اختيار البديل المناسب وتعديل القرار عند تغير سلوك المنافس أو نتيجة النزال.'),
  _SkillDefinition('إدارة الانتقال بين الهجوم والدفاع', 'القدرات التكتيكية', 'تنظيم التحول بين المبادرة الهجومية والاستجابة الدفاعية وفق متطلبات الموقف.'),
];

class SkillsScreen extends StatefulWidget {
  const SkillsScreen({super.key});
  @override
  State<SkillsScreen> createState() => _SkillsScreenState();
}

class _SkillsScreenState extends State<SkillsScreen> {
  static const List<String> _categories = ['القدرات الهجومية', 'القدرات الدفاعية', 'القدرات التكتيكية'];
  List<Athlete> _athletes = [];
  Athlete? _athlete;
  bool _loading = true;
  bool _saving = false;
  String _category = 'القدرات الهجومية';
  String _assessmentContext = 'أداء مهاري مع شريك متعاون';
  final _notes = TextEditingController();
  final Map<String, int> _ratings = {
    'الصحة الفنية وجودة الأداء': 5,
    'الفاعلية وتحقيق الهدف': 5,
    'التوقيت واتخاذ القرار': 5,
    'الثبات والتكرارية تحت المقاومة': 5,
  };

  List<_SkillDefinition> get _visibleSkills => _skills.where((s) => s.category == _category).toList();

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final athletes = await AppDatabase.instance.getAthletes();
    if (!mounted) return;
    setState(() { _athletes = athletes; _loading = false; });
  }

  void _message(String value) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));

  Future<void> _save() async {
    if (_athlete?.id == null || _visibleSkills.isEmpty) {
      _message('اختر المصارع وعنصر التقييم أولاً');
      return;
    }
    final skill = _visibleSkills.firstWhere(
      (s) => s.name == (_selectedSkill ?? _visibleSkills.first.name),
      orElse: () => _visibleSkills.first,
    );
    final score = _ratings.values.reduce((a, b) => a + b) / _ratings.length;
    setState(() => _saving = true);
    try {
      await AppDatabase.instance.addTestRecord(
        athleteId: _athlete!.id!,
        testName: 'تقييم ${skill.category}: ${skill.name}',
        valuesJson: jsonEncode({
          'record_type': 'skill_assessment',
          'category': skill.category,
          'skill_capability': skill.category,
          'skill_element': skill.name,
          'wrestling_style_context': _athlete!.wrestlingStyle,
          'classification_scope': 'موحد للمصارعة الحرة والرومانية',
          'description': skill.description,
          'ratings': _ratings,
          'rating_scale': 'من 0 إلى 10 لكل معيار؛ متوسط وصفي من 10',
          'assessment_context': _assessmentContext,
          'notes': _notes.text.trim(),
        }),
        resultValue: score,
        unit: 'درجة من 10',
        recordedAt: DateTime.now().toIso8601String(),
        notes: _notes.text.trim(),
      );
      if (!mounted) return;
      _message('تم حفظ التقييم المهاري بدرجة ${score.toStringAsFixed(1)} من 10');
      setState(() { _notes.clear(); _ratings.updateAll((key, value) => 5); });
    } catch (e) {
      if (mounted) _message('تعذر حفظ التقييم: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() { _notes.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final skills = _visibleSkills;
    final selected = skills.firstWhere(
      (s) => s.name == (_selectedSkill ?? (skills.isEmpty ? '' : skills.first.name)),
      orElse: () => skills.isEmpty ? const _SkillDefinition('', '', '') : skills.first,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('تقييم القدرات المهارية')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _athletes.isEmpty
              ? const Center(child: Text('أضف مصارعًا أولاً'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text('بطاقة تقييم القدرات المهارية', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    const Text(
                      'تصنيف موحد للمصارعة الحرة والرومانية: هجومية ودفاعية وتكتيكية. تقاس كل قدرة/عنصر بدرجة من 10 وفق تقدير وصفي موثق من المدرب، وليست معيارًا مقننًا تلقائيًا.',
                      style: TextStyle(color: Colors.blueGrey),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<Athlete>(
                      value: _athlete,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'المصارع'),
                      items: _athletes.map((a) => DropdownMenuItem(
                        value: a, child: Text('${a.name} — ${a.wrestlingStyle}'),
                      )).toList(),
                      onChanged: (value) => setState(() { _athlete = value; }),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _category,
                      decoration: const InputDecoration(labelText: 'القدرة المهارية الرئيسية'),
                      items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                      onChanged: (v) => setState(() { _category = v ?? _category; _selectedSkill = null; }),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: skills.any((s) => s.name == _selectedSkill) ? _selectedSkill : (skills.isEmpty ? null : skills.first.name),
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'العنصر الفرعي المراد تقييمه'),
                      items: skills.map((s) => DropdownMenuItem(value: s.name, child: Text(s.name))).toList(),
                      onChanged: (v) => setState(() => _selectedSkill = v),
                    ),
                    if (skills.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Card(child: Padding(padding: const EdgeInsets.all(12), child: Text(selected.description))),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _assessmentContext,
                        decoration: const InputDecoration(labelText: 'سياق تقييم الأداء', helperText: 'استخدم السياق نفسه عند إعادة التقييم للمقارنة.'),
                        items: const ['أداء مهاري دون مقاومة','أداء مهاري مع شريك متعاون','أداء مع مقاومة محددة','موقف نزال / أداء حي']
                            .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                        onChanged: (v) => setState(() { _assessmentContext = v ?? _assessmentContext; }),
                      ),
                      const SizedBox(height: 10),
                      const Text('مقياس التقدير: 0 = لا يظهر الأداء، 10 = أداء متقن وفعال وثابت', style: TextStyle(fontWeight: FontWeight.w600)),
                      ..._ratings.keys.map((criterion) => Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: Row(children: [
                            Expanded(child: Text(criterion)),
                            DropdownButton<int>(
                              value: _ratings[criterion],
                              items: List.generate(11, (i) => i).map((n) => DropdownMenuItem(value: n, child: Text('$n'))).toList(),
                              onChanged: (v) => setState(() { _ratings[criterion] = v ?? 5; }),
                            ),
                          ]),
                        ),
                      )),
                      TextField(controller: _notes, maxLines: 3, decoration: const InputDecoration(labelText: 'ملاحظات فنية / أخطاء شائعة / ظروف التقييم')),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.save),
                        label: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ تقييم القدرة المهارية'),
                      ),
                    ],
                    const SizedBox(height: 16),
                    const Text(
                      'ملاحظة منهجية: يفضل تحديد وصف تشغيلي لكل درجة، وتوحيد سياق التقييم، والاستعانة بمقيمين مدربين قبل استخدام النتائج في المقارنة البحثية.',
                      style: TextStyle(color: Colors.deepOrange),
                    ),
                  ],
                ),
    );
  }

  String? _selectedSkill;
}
