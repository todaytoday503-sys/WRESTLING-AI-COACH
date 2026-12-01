import 'dart:convert';

import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../models/athlete.dart';

class AthleteAssessmentScreen extends StatefulWidget {
  const AthleteAssessmentScreen({super.key});

  @override
  State<AthleteAssessmentScreen> createState() => _AthleteAssessmentScreenState();
}

class _AthleteAssessmentScreenState extends State<AthleteAssessmentScreen> {
  List<Athlete> _athletes = [];
  Athlete? _selected;
  List<Map<String, Object?>> _records = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAthletes();
  }

  Future<void> _loadAthletes() async {
    try {
      final athletes = await AppDatabase.instance.getAthletes();
      if (!mounted) return;
      setState(() {
        _athletes = athletes;
        _selected = athletes.isEmpty ? null : athletes.first;
        _loading = false;
      });
      if (_selected != null) await _loadRecords();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadRecords() async {
    final athlete = _selected;
    if (athlete?.id == null) return;
    setState(() => _loading = true);
    try {
      final records = await AppDatabase.instance.getTests(athlete!.id!);
      if (!mounted) return;
      setState(() {
        _records = records;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic> _metadata(Map<String, Object?> row) {
    try {
      final decoded = jsonDecode(row['values_json']?.toString() ?? '');
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return <String, dynamic>{};
  }

  bool _isSkill(Map<String, Object?> row) =>
      _metadata(row)['record_type'] == 'skill_assessment';

  String _date(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return 'غير محدد';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _number(Object? value) {
    if (value is! num) return 'غير مسجلة';
    return value.toStringAsFixed(value == value.roundToDouble() ? 0 : 2);
  }

  List<_AssessmentTrend> _trends(Iterable<Map<String, Object?>> rows) {
    final grouped = <String, List<Map<String, Object?>>>{};
    for (final row in rows) {
      final name = row['test_name']?.toString().trim() ?? '';
      final value = row['result_value'];
      if (name.isEmpty || value is! num) continue;
      grouped.putIfAbsent(name, () => []).add(row);
    }
    final result = <_AssessmentTrend>[];
    for (final entry in grouped.entries) {
      final history = entry.value
        ..sort((a, b) => (a['recorded_at']?.toString() ?? '')
            .compareTo(b['recorded_at']?.toString() ?? ''));
      if (history.length < 2) continue;
      final latest = history.last;
      final previous = history[history.length - 2];
      final currentValue = (latest['result_value'] as num).toDouble();
      final previousValue = (previous['result_value'] as num).toDouble();
      final metadata = _metadata(latest);
      final lowerIsBetter = metadata['lower_is_better'] == true;
      final delta = currentValue - previousValue;
      final improved = delta == 0 ? null : (lowerIsBetter ? delta < 0 : delta > 0);
      result.add(_AssessmentTrend(
        name: entry.key,
        unit: latest['unit']?.toString() ?? '',
        current: currentValue,
        previous: previousValue,
        delta: delta,
        improved: improved,
        history: history.map((row) => (row['result_value'] as num).toDouble()).toList(),
        date: latest['recorded_at']?.toString(),
        isSkill: metadata['record_type'] == 'skill_assessment',
      ));
    }
    result.sort((a, b) => a.name.compareTo(b.name));
    return result;
  }

  Map<String, double> _latestSkillCriterionProfile(
      Iterable<Map<String, Object?>> skillRows) {
    final latestBySkill = <String, Map<String, Object?>>{};
    for (final row in skillRows) {
      final metadata = _metadata(row);
      final skill = metadata['skill']?.toString().trim() ?? '';
      if (skill.isEmpty) continue;
      final previous = latestBySkill[skill];
      if (previous == null ||
          (row['recorded_at']?.toString() ?? '')
              .compareTo(previous['recorded_at']?.toString() ?? '') > 0) {
        latestBySkill[skill] = row;
      }
    }
    final totals = <String, double>{};
    final counts = <String, int>{};
    for (final row in latestBySkill.values) {
      final ratings = _metadata(row)['ratings'];
      if (ratings is! Map) continue;
      for (final entry in ratings.entries) {
        if (entry.value is! num) continue;
        final key = entry.key.toString();
        totals[key] = (totals[key] ?? 0) + (entry.value as num).toDouble();
        counts[key] = (counts[key] ?? 0) + 1;
      }
    }
    return {
      for (final entry in totals.entries)
        entry.key: entry.value / counts[entry.key]!,
    };
  }

  Map<String, int> _categoryCounts(Iterable<Map<String, Object?>> rows) {
    final counts = <String, int>{};
    for (final row in rows) {
      final category = _metadata(row)['category']?.toString().trim() ?? '';
      if (category.isNotEmpty) counts[category] = (counts[category] ?? 0) + 1;
    }
    return counts;
  }

  @override
  Widget build(BuildContext context) {
    final physical = _records.where((row) => !_isSkill(row)).toList();
    final skills = _records.where(_isSkill).toList();
    final physicalNames = physical
        .map((row) => row['test_name']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .toSet();
    final skillNames = skills
        .map((row) => _metadata(row)['skill']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .toSet();
    final categories = _categoryCounts(physical);
    final trends = _trends(_records);

    return Scaffold(
      appBar: AppBar(title: const Text('ملف التقييم الشامل')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _athletes.isEmpty
              ? const Center(child: Text('أضف مصارعًا أولاً لعرض ملف تقييمه'))
              : RefreshIndicator(
                  onRefresh: _loadRecords,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      DropdownButtonFormField<Athlete>(
                        value: _selected,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'المصارع',
                          border: OutlineInputBorder(),
                        ),
                        items: _athletes
                            .map((athlete) => DropdownMenuItem(
                                  value: athlete,
                                  child: Text('${athlete.name} — ${athlete.wrestlingStyle}'),
                                ))
                            .toList(),
                        onChanged: (value) async {
                          setState(() => _selected = value);
                          await _loadRecords();
                        },
                      ),
                      const SizedBox(height: 14),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selected!.name,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 4),
                              Text('أسلوب المصارعة: ${_selected!.wrestlingStyle}'),
                              Text('سنوات الخبرة المسجلة: ${_selected!.trainingExperienceYears?.toString() ?? 'غير مسجلة'}'),
                              Text('عدد سجلات القياس: ${_records.length}'),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _SummaryTile(label: 'اختبارات بدنية مسجلة', value: physicalNames.length.toString(), icon: Icons.fitness_center)),
                          const SizedBox(width: 8),
                          Expanded(child: _SummaryTile(label: 'مهارات جرى تقييمها', value: skillNames.length.toString(), icon: Icons.sports_martial_arts)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _SummaryTile(
                        label: 'آخر قياس مسجل',
                        value: _records.isEmpty ? 'لا توجد قياسات' : _date(_records.first['recorded_at']),
                        icon: Icons.event_available,
                      ),
                      const SizedBox(height: 18),
                      Text('مجالات الاختبارات البدنية المسجلة', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      if (categories.isEmpty)
                        const _EmptyNotice(text: 'لم تسجل اختبارات بدنية لهذا المصارع بعد.')
                      else
                        ...categories.entries.map((entry) => Card(
                              child: ListTile(
                                leading: const Icon(Icons.assessment_outlined),
                                title: Text(entry.key),
                                trailing: Chip(label: Text('${entry.value} قياس')),
                              ),
                            )),
                      const SizedBox(height: 18),
                      Text('التغير بين آخر قياسين', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 6),
                      const Text(
                        'تُقارن النتيجة الأحدث بالقياس السابق للاختبار أو المهارة نفسها. اتجاه التحسن يعتمد على طبيعة الاختبار المسجلة، ولا يمثل تصنيفًا معياريًا.',
                        style: TextStyle(color: Colors.blueGrey),
                      ),
                      const SizedBox(height: 8),
                      if (trends.isEmpty)
                        const _EmptyNotice(text: 'يلزم تسجيل قياسين على الأقل للاختبار أو المهارة نفسها حتى يظهر اتجاه التغير.')
                      else
                        ...trends.map((trend) => _AssessmentTrendCard(trend: trend, dateLabel: _date(trend.date), number: _number)),
                      const SizedBox(height: 18),
                      Text('ملخص نقاط القوة والجوانب التي تحتاج متابعة',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 6),
                      const Text(
                        'يعتمد الملخص المهاري على أحدث تقييم لكل مهارة ومتوسط محكات التقدير المسجلة من المدرب. ويعتمد الملخص البدني على اتجاه آخر قياسين فقط؛ لذلك فهو وصف للبيانات المتاحة وليس حكمًا معياريًا.',
                        style: TextStyle(color: Colors.blueGrey),
                      ),
                      const SizedBox(height: 8),
                      Builder(builder: (context) {
                        final profile = _latestSkillCriterionProfile(skills);
                        final strong = profile.entries.where((e) => e.value >= 4).toList()
                          ..sort((a, b) => b.value.compareTo(a.value));
                        final followUp = profile.entries.where((e) => e.value <= 2).toList()
                          ..sort((a, b) => a.value.compareTo(b.value));
                        final physicalImproving = trends.where((t) => !t.isSkill && t.improved == true).toList();
                        final physicalDeclining = trends.where((t) => !t.isSkill && t.improved == false).toList();
                        final skillImproving = trends.where((t) => t.isSkill && t.improved == true).toList();
                        final skillDeclining = trends.where((t) => t.isSkill && t.improved == false).toList();
                        Widget line(String label, List<String> values, {bool warning = false}) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(warning ? Icons.flag_outlined : Icons.check_circle_outline,
                                  size: 18, color: warning ? Colors.deepOrange : Colors.green),
                                const SizedBox(width: 7),
                                Expanded(child: Text('$label: ${values.isEmpty ? 'لا توجد بيانات كافية' : values.join('، ')}')),
                              ],
                            ),
                          );
                        }
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('المؤشرات المهارية من أحدث التقييمات',
                                  style: Theme.of(context).textTheme.titleSmall),
                                const SizedBox(height: 7),
                                line('محكات مرتفعة نسبيًا (4–5/5)',
                                  strong.map((e) => '${e.key} (${e.value.toStringAsFixed(1)}/5)').toList()),
                                line('محكات تستحق المتابعة (1–2/5)',
                                  followUp.map((e) => '${e.key} (${e.value.toStringAsFixed(1)}/5)').toList(),
                                  warning: true),
                                const Divider(),
                                Text('اتجاه الاختبارات البدنية', style: Theme.of(context).textTheme.titleSmall),
                                const SizedBox(height: 7),
                                line('تحسن في النتيجة', physicalImproving.map((e) => e.name).toList()),
                                line('انخفاض في النتيجة', physicalDeclining.map((e) => e.name).toList(), warning: true),
                                const Divider(),
                                Text('اتجاه تقييم المهارات', style: Theme.of(context).textTheme.titleSmall),
                                const SizedBox(height: 7),
                                line('تحسن في التقدير', skillImproving.map((e) => e.name).toList()),
                                line('انخفاض في التقدير', skillDeclining.map((e) => e.name).toList(), warning: true),
                                const SizedBox(height: 4),
                                const Text(
                                  'قراءة بدنية–مهارية مشتركة: تُعرض الاتجاهات البدنية والمهارية جنبًا إلى جنب لمساعدة المدرب على تحديد ما يستحق الملاحظة في التدريب. التزامن لا يثبت وجود ارتباط إحصائي أو علاقة سببية بين قدرة بدنية ومهارة معينة. يلزم توحيد ظروف القياس وتكرار القياسات قبل اختبار أي علاقة.',
                                  style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 14),
                      Text('أحدث نتائج الاختبارات', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      if (physical.isEmpty)
                        const _EmptyNotice(text: 'لا توجد نتائج بدنية مسجلة.')
                      else
                        ...physical.take(8).map((row) => Card(
                              child: ListTile(
                                title: Text(row['test_name']?.toString() ?? 'اختبار'),
                                subtitle: Text('التاريخ: ${_date(row['recorded_at'])}'),
                                trailing: Text('${_number(row['result_value'])} ${row['unit'] ?? ''}'),
                              ),
                            )),
                      const SizedBox(height: 14),
                      Text('آخر تقييمات المهارات', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      if (skills.isEmpty)
                        const _EmptyNotice(text: 'لم تسجل تقييمات مهارية لهذا المصارع بعد.')
                      else
                        ...skills.take(8).map((row) {
                          final meta = _metadata(row);
                          final ratings = meta['ratings'];
                          final ratingCount = ratings is Map ? ratings.length : 0;
                          return Card(
                            child: ListTile(
                              leading: const Icon(Icons.sports_martial_arts),
                              title: Text(meta['skill']?.toString() ?? row['test_name']?.toString() ?? 'مهارة'),
                              subtitle: Text('السياق: ${meta['assessment_context'] ?? 'غير محدد'}\nالتاريخ: ${_date(row['recorded_at'])}'),
                              isThreeLine: true,
                              trailing: Text('${_number(row['result_value'])}/5'),
                            ),
                          );
                        }),
                      const SizedBox(height: 12),
                      const _EmptyNotice(
                        text: 'هذا الملف يجمع القياسات المسجلة فقط. لا يصدر حكمًا معياريًا على مستوى المصارع، ولا ينشئ توصية تدريبية آلية. يلزم توحيد بروتوكولات القياس وتوفير معايير مرجعية مناسبة قبل تفسير المستوى.',
                        warning: true,
                      ),
                    ],
                  ),
                ),
    );
  }
}

class _AssessmentTrend {
  final String name;
  final String unit;
  final double current;
  final double previous;
  final double delta;
  final bool? improved;
  final List<double> history;
  final String? date;
  final bool isSkill;

  const _AssessmentTrend({
    required this.name, required this.unit, required this.current,
    required this.previous, required this.delta, required this.improved,
    required this.history, required this.date, required this.isSkill,
  });
}

class _AssessmentTrendCard extends StatelessWidget {
  final _AssessmentTrend trend;
  final String dateLabel;
  final String Function(Object?) number;

  const _AssessmentTrendCard({
    required this.trend, required this.dateLabel, required this.number,
  });

  @override
  Widget build(BuildContext context) {
    final color = trend.improved == null
        ? Colors.blueGrey
        : trend.improved! ? Colors.green.shade700 : Colors.deepOrange;
    final status = trend.improved == null
        ? 'ثبات بين القياسين'
        : trend.improved! ? 'تحسن في النتيجة' : 'انخفاض في النتيجة';
    final sign = trend.delta > 0 ? '+' : '';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(trend.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 5),
            Text('الأحدث: ${number(trend.current)} ${trend.unit}  •  السابق: ${number(trend.previous)} ${trend.unit}'),
            const SizedBox(height: 4),
            Text('$status  •  التغير: $sign${number(trend.delta)} ${trend.unit}',
                style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SizedBox(
              height: 54,
              width: double.infinity,
              child: CustomPaint(painter: _AssessmentSparkline(trend.history)),
            ),
            Text('آخر قياس: $dateLabel  •  عدد القياسات: ${trend.history.length}',
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _AssessmentSparkline extends CustomPainter {
  final List<double> values;
  const _AssessmentSparkline(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minValue = values.reduce((a, b) => a < b ? a : b);
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    final range = (maxValue - minValue).abs();
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final normalized = range == 0 ? 0.5 : (values[i] - minValue) / range;
      final y = size.height - 6 - normalized * (size.height - 12);
      points.add(Offset(x, y));
    }
    final line = Paint()
      ..color = Colors.blue.shade700
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, line);
    final dot = Paint()..color = Colors.blue.shade700;
    canvas.drawCircle(points.last, 4, dot);
  }

  @override
  bool shouldRepaint(covariant _AssessmentSparkline oldDelegate) =>
      oldDelegate.values != values;
}

class _SummaryTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _SummaryTile({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 3),
                    Text(value, style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _EmptyNotice extends StatelessWidget {
  final String text;
  final bool warning;

  const _EmptyNotice({required this.text, this.warning = false});

  @override
  Widget build(BuildContext context) => Card(
        color: warning ? Theme.of(context).colorScheme.errorContainer : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(text),
        ),
      );
}
