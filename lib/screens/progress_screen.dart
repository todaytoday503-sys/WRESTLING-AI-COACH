import 'dart:convert';

import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../models/athlete.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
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
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadRecords() async {
    final athlete = _selected;
    if (athlete?.id == null) return;
    setState(() => _loading = true);
    try {
      final rows = await AppDatabase.instance.getTests(athlete!.id!);
      if (!mounted) return;
      setState(() {
        _records = rows;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic> _metadata(Map<String, Object?> row) {
    try {
      final value = jsonDecode(row['values_json'] as String);
      if (value is Map<String, dynamic>) return value;
    } catch (_) {}
    return <String, dynamic>{};
  }

  String _date(Object? value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return 'تاريخ غير محدد';
    return '${parsed.day.toString().padLeft(2, '0')}/${parsed.month.toString().padLeft(2, '0')}/${parsed.year}';
  }

  String _number(double value) =>
      value.toStringAsFixed(value == value.roundToDouble() ? 0 : 2);

  List<_ProgressItem> get _progressItems {
    final grouped = <String, List<Map<String, Object?>>>{};
    for (final row in _records) {
      final name = row['test_name']?.toString() ?? 'اختبار غير معروف';
      grouped.putIfAbsent(name, () => []).add(row);
    }
    final items = <_ProgressItem>[];
    for (final entry in grouped.entries) {
      final rows = entry.value;
      rows.sort((a, b) => (b['recorded_at']?.toString() ?? '')
          .compareTo(a['recorded_at']?.toString() ?? ''));
      final latest = rows.first;
      final previous = rows.length > 1 ? rows[1] : null;
      final currentValue = (latest['result_value'] as num?)?.toDouble();
      final previousValue = (previous?['result_value'] as num?)?.toDouble();
      final meta = _metadata(latest);
      final lowerIsBetter = meta['lower_is_better'] == true;
      final isSkill = meta['record_type'] == 'skill_assessment';
      final unit = latest['unit']?.toString() ?? '';
      double? change;
      double? percent;
      bool? improved;
      if (currentValue != null && previousValue != null) {
        change = currentValue - previousValue;
        if (previousValue != 0) percent = change / previousValue.abs() * 100;
        improved = lowerIsBetter ? change < 0 : change > 0;
      }
      items.add(_ProgressItem(
        name: entry.key,
        current: currentValue,
        previous: previousValue,
        change: change,
        percent: percent,
        improved: improved,
        unit: unit,
        date: latest['recorded_at']?.toString(),
        count: rows.length,
        isSkill: isSkill,
      ));
    }
    items.sort((a, b) => a.name.compareTo(b.name));
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final items = _progressItems;
    return Scaffold(
      appBar: AppBar(title: const Text('متابعة تطور المصارع')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _athletes.isEmpty
              ? const Center(child: Text('أضف مصارعًا أولاً'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    DropdownButtonFormField<Athlete>(
                      value: _selected,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'اختر المصارع',
                        border: OutlineInputBorder(),
                      ),
                      items: _athletes
                          .map((a) => DropdownMenuItem(
                                value: a,
                                child: Text('${a.name} — ${a.wrestlingStyle}'),
                              ))
                          .toList(),
                      onChanged: (value) async {
                        setState(() => _selected = value);
                        await _loadRecords();
                      },
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('طريقة المقارنة',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 6),
                            const Text(
                              'يقارن التطبيق أحدث نتيجة بالقياس السابق للاختبار أو المهارة نفسها. التحسن في اختبارات الزمن يعني انخفاض الزمن، وفي بقية الاختبارات يعني ارتفاع النتيجة.',
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'عدد السجلات: ${_records.length}',
                              style: const TextStyle(color: Colors.blueGrey),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('لا توجد قياسات مسجلة لهذا المصارع بعد.',
                            textAlign: TextAlign.center),
                      )
                    else
                      ...items.map((item) => Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(item.name,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16)),
                                      ),
                                      if (item.isSkill)
                                        const Chip(label: Text('مهارة'))
                                      else
                                        const Chip(label: Text('بدني')),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text('أحدث نتيجة: ${item.current == null ? 'غير متاحة' : '${_number(item.current!)} ${item.unit}'}'),
                                  Text('تاريخ القياس: ${_date(item.date)}'),
                                  Text('عدد مرات القياس: ${item.count}'),
                                  const Divider(),
                                  if (item.previous == null || item.current == null)
                                    const Text('لا تتوافر نتيجتان صالحتان للمقارنة؛ أعد الاختبار لاحقًا لاحتساب التغير.')
                                  else ...[
                                    Text('القياس السابق: ${_number(item.previous!)} ${item.unit}'),
                                    Text('التغير: ${item.change! > 0 ? '+' : ''}${_number(item.change!)} ${item.unit}'),
                                    if (item.percent != null)
                                      Text('نسبة التغير: ${item.percent! > 0 ? '+' : ''}${item.percent!.toStringAsFixed(1)}%'),
                                    Row(
                                      children: [
                                        Icon(
                                          item.improved == true
                                              ? Icons.trending_up
                                              : item.improved == false
                                                  ? Icons.trending_down
                                                  : Icons.remove,
                                          color: item.improved == true
                                              ? Colors.green
                                              : item.improved == false
                                                  ? Colors.deepOrange
                                                  : Colors.blueGrey,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(item.improved == true
                                            ? 'تحسن في النتيجة'
                                            : item.improved == false
                                                ? 'انخفاض في النتيجة'
                                                : 'لا يوجد تغير'),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          )),
                    const SizedBox(height: 12),
                    const Text(
                      'تنبيه: المقارنة حسابية بين قياسين مسجلين فقط، وليست حكمًا معياريًا على مستوى المصارع. يجب توحيد بروتوكول الاختبار وظروف القياس قبل تفسير التغير.',
                      style: TextStyle(color: Colors.deepOrange),
                    ),
                  ],
                ),
    );
  }
}

class _ProgressItem {
  final String name;
  final double? current;
  final double? previous;
  final double? change;
  final double? percent;
  final bool? improved;
  final String unit;
  final String? date;
  final int count;
  final bool isSkill;

  const _ProgressItem({
    required this.name,
    required this.current,
    required this.previous,
    required this.change,
    required this.percent,
    required this.improved,
    required this.unit,
    required this.date,
    required this.count,
    required this.isSkill,
  });
}
