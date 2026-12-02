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
  List<Map<String, Object?>> _weights = [];
  List<Map<String, Object?>> _approvedMappings = [];
  bool _includeDemoData = false;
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
      final results = await Future.wait([
        AppDatabase.instance.getTests(athlete!.id!),
        AppDatabase.instance.getWeights(athlete.id!),
        AppDatabase.instance.getTestCapacityMappings(approvedOnly: true),
      ]);
      final rows = results[0] as List<Map<String, Object?>>;
      final weights = results[1] as List<Map<String, Object?>>;
      final mappings = results[2] as List<Map<String, Object?>>;
      if (!mounted) return;
      setState(() {
        _records = rows;
        _weights = weights;
        _approvedMappings = mappings;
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
    final visibleRecords = _records.where((row) {
      if (_includeDemoData) return true;
      return _metadata(row)['demo_data'] != true;
    }).toList();
    for (final row in visibleRecords) {
      final name = row['test_name']?.toString() ?? 'اختبار غير معروف';
      final unit = row['unit']?.toString() ?? '';
      grouped.putIfAbsent('$name|$unit', () => []).add(row);
    }
    final items = <_ProgressItem>[];
    for (final entry in grouped.entries) {
      final rows = entry.value.where((row) => row['result_value'] is num).toList();
      if (rows.isEmpty) continue;
      rows.sort((a, b) => (b['recorded_at']?.toString() ?? '')
          .compareTo(a['recorded_at']?.toString() ?? ''));
      final latest = rows.first;
      final previous = rows.length > 1 ? rows[1] : null;
      final currentValue = (latest['result_value'] as num?)?.toDouble();
      final previousValue = (previous?['result_value'] as num?)?.toDouble();
      final meta = _metadata(latest);
      final isSkill = meta['record_type'] == 'skill_assessment';
      final unit = latest['unit']?.toString() ?? '';
      final ageGroup = meta['stage']?.toString() ?? meta['test_age_group']?.toString() ?? '';
      final style = meta['wrestling_style']?.toString() ?? _selected?.wrestlingStyle ?? '';
      final mappingMatches = _approvedMappings.where((mapping) =>
        mapping['test_name'] == latest['test_name'] &&
        mapping['measurement_unit'] == unit &&
        (mapping['age_group'] == 'براعم وناشئون' || mapping['age_group'] == ageGroup) &&
        (mapping['wrestling_style'] == 'كلاهما' || mapping['wrestling_style'] == style));
      final mapping = mappingMatches.isEmpty ? null : mappingMatches.first;
      final lowerIsBetter = meta['lower_is_better'] is bool
          ? meta['lower_is_better'] as bool
          : mapping == null ? null : (mapping['lower_is_better'] as num?)?.toInt() == 1;
      final latestProtocolRaw = (meta['protocol'] ?? meta['assessment_context'])?.toString().trim();
      final previousMeta = previous == null ? <String, dynamic>{} : _metadata(previous);
      final previousProtocolRaw = (previousMeta['protocol'] ?? previousMeta['assessment_context'])?.toString().trim();
      final latestProtocol = latestProtocolRaw == null || latestProtocolRaw.isEmpty ? null : latestProtocolRaw;
      final previousProtocol = previousProtocolRaw == null || previousProtocolRaw.isEmpty ? null : previousProtocolRaw;
      // Without an explicit matching protocol/context, two values are not
      // treated as comparable; missing metadata is not evidence of equivalence.
      final protocolConsistent = previous == null ||
          (latestProtocol != null && previousProtocol != null &&
              latestProtocol == previousProtocol);
      double? change;
      double? percent;
      bool? improved;
      if (currentValue != null && previousValue != null && protocolConsistent) {
        change = currentValue - previousValue;
        if (previousValue != 0) percent = change / previousValue.abs() * 100;
        if (change != 0 && !isSkill && mapping != null &&
            mapping['interpretation_method'] == 'within_athlete' &&
            lowerIsBetter != null) {
          improved = lowerIsBetter ? change < 0 : change > 0;
        }
      }
      items.add(_ProgressItem(
        name: latest['test_name']?.toString() ?? 'اختبار غير معروف',
        capacityName: mapping == null ? null : mapping['capacity_name']?.toString(),
        sourceTitle: mapping?['source_title']?.toString(),
        mappingMethod: mapping?['interpretation_method']?.toString(),
        sourcePage: mapping?['source_page']?.toString(),
        protocolConsistent: protocolConsistent,
        current: currentValue,
        previous: previousValue,
        change: change,
        percent: percent,
        improved: improved,
        unit: unit,
        date: latest['recorded_at']?.toString(),
        count: rows.length,
        isSkill: isSkill,
        history: rows.reversed
            .map((row) => (row['result_value'] as num?)?.toDouble())
            .whereType<double>()
            .toList(),
      ));
    }
    items.sort((a, b) => a.name.compareTo(b.name));
    return items;
  }

  String _mappingMethodLabel(String? method) {
    switch (method) {
      case 'within_athlete': return 'متابعة التغير داخل المصارع';
      case 'normative': return 'مقارنة معيارية؛ لا تُطبق دون بيانات معيارية مناسبة';
      case 'descriptive': return 'وصفي فقط';
      default: return 'غير محددة';
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _progressItems;
    final visibleWeights = _weights.where((row) {
      if (_includeDemoData) return true;
      return !(row['notes']?.toString().contains('بيانات تجريبية افتراضية') ?? false);
    }).toList();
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
                    if (visibleWeights.isNotEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('تطور وزن المصارع',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              const SizedBox(height: 6),
                              Text(
                                'أحدث وزن: ${visibleWeights.first['weight_kg']} كجم — ${_date(visibleWeights.first['measured_at'])}',
                              ),
                              if (visibleWeights.length >= 2) ...[
                                const SizedBox(height: 8),
                                SizedBox(
                                  height: 132,
                                  width: double.infinity,
                                  child: CustomPaint(
                                    painter: _TrendPainter(
                                      visibleWeights.reversed
                                          .map((row) => (row['weight_kg'] as num).toDouble())
                                          .toList(),
                                    ),
                                  ),
                                ),
                              ] else
                                const Text('أضف قياسًا آخر لعرض منحنى تغير الوزن.'),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('إظهار البيانات التجريبية'),
                      subtitle: const Text('مغلقة افتراضيًا حتى لا تختلط النتائج الافتراضية بتقييم المصارعين الحقيقيين.'),
                      value: _includeDemoData,
                      onChanged: (value) => setState(() => _includeDemoData = value),
                    ),
                    const SizedBox(height: 4),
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
                              'يعرض التطبيق أحدث نتيجة والتغير الحسابي عن القياس السابق عند تطابق بروتوكول الاختبار وسياق التقييم. لا يصف التغير بأنه تحسن أو تراجع إلا عند وجود ربط علمي معتمد يحدد اتجاه التفسير؛ ولا يُعد التغير الحسابي وحده دليلًا على تحسن حقيقي.',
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
                                  if (item.capacityName != null) ...[
                                    const SizedBox(height: 4),
                                    Text('عنصر التطوير المرتبط: ${item.capacityName}'),
                                    Text("طريقة التفسير: ${_mappingMethodLabel(item.mappingMethod)} • المرجع: ${item.sourceTitle ?? 'غير محدد'} • الصفحة/القسم: ${item.sourcePage ?? 'غير محدد'}", style: const TextStyle(fontSize: 11, color: Colors.blueGrey)),
                                  ] else if (!item.isSkill)
                                    const Text('لا يوجد ربط علمي معتمد لهذا الاختبار بعنصر تطوير؛ تُعرض النتيجة والتغير حسابيًا دون استنتاج احتياج تدريبي.', style: TextStyle(fontSize: 11, color: Colors.deepOrange)),
                                  if (item.history.length >= 2) ...[
                                    const SizedBox(height: 12),
                                    const Text('منحنى تطور النتائج',
                                        style: TextStyle(fontWeight: FontWeight.w600)),
                                    const SizedBox(height: 6),
                                    SizedBox(
                                      height: 132,
                                      width: double.infinity,
                                      child: CustomPaint(
                                        painter: _TrendPainter(item.history),
                                      ),
                                    ),
                                    Text(
                                      item.isSkill
                                          ? 'يعرض تغير التقدير المهاري المسجل فقط؛ تفسيره يتطلب سلم تقييم موحدًا ومعتمدًا.'
                                          : 'يعرض المنحنى القيم المسجلة زمنيًا فقط؛ لا يُستنتج مستوى أو احتياج تدريبي دون تفسير موثق.',
                                      style: const TextStyle(fontSize: 11, color: Colors.blueGrey),
                                    ),
                                  ],
                                  const Divider(),
                                  if (item.previous == null || item.current == null)
                                    const Text('لا تتوافر نتيجتان صالحتان للمقارنة؛ أعد الاختبار لاحقًا لاحتساب التغير.')
                                  else if (!item.protocolConsistent)
                                    const Text('لم تُحسب المقارنة: بروتوكول الاختبار أو سياق التقييم غير مسجل في أحد القياسين أو مختلف بينهما.')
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
                                        Text(item.change == 0
                                            ? 'لا يوجد تغير حسابي'
                                            : item.improved == true
                                                ? 'اتجاه التغير إيجابي وفق الربط المعتمد'
                                                : item.improved == false
                                                    ? 'اتجاه التغير سلبي وفق الربط المعتمد'
                                                    : 'تغير حسابي؛ لا يتوفر تفسير معتمد لهذا الاختبار'),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          )),
                    const SizedBox(height: 12),
                    Text(
                      _includeDemoData
                          ? 'تنبيه: تتضمن الشاشة بيانات تجريبية افتراضية؛ لا تستخدمها لاتخاذ قرار تدريبي أو تقييم لاعب حقيقي.'
                          : 'تنبيه: البيانات التجريبية مستبعدة افتراضيًا. المقارنة حسابية بين قياسات اللاعب وليست حكمًا معياريًا أو دليلًا قاطعًا على تحسن حقيقي؛ يجب توحيد البروتوكول وظروف القياس ومراعاة خطأ القياس.',
                      style: TextStyle(color: Colors.deepOrange),
                    ),
                  ],
                ),
    );
  }
}

class _ProgressItem {
  final String name;
  final String? capacityName;
  final String? mappingMethod;
  final String? sourceTitle;
  final String? sourcePage;
  final bool protocolConsistent;
  final double? current;
  final double? previous;
  final double? change;
  final double? percent;
  final bool? improved;
  final String unit;
  final String? date;
  final int count;
  final bool isSkill;
  final List<double> history;

  const _ProgressItem({
    required this.name,
    required this.capacityName,
    required this.mappingMethod,
    required this.sourceTitle,
    required this.sourcePage,
    required this.protocolConsistent,
    required this.current,
    required this.previous,
    required this.change,
    required this.percent,
    required this.improved,
    required this.unit,
    required this.date,
    required this.count,
    required this.isSkill,
    required this.history,
  });
}

class _TrendPainter extends CustomPainter {
  final List<double> values;
  _TrendPainter(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2 || size.width <= 0 || size.height <= 0) return;
    const left = 8.0;
    const right = 8.0;
    const top = 12.0;
    const bottom = 18.0;
    final chartWidth = size.width - left - right;
    final chartHeight = size.height - top - bottom;
    final minValue = values.reduce((a, b) => a < b ? a : b);
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    final range = maxValue - minValue;
    final effectiveRange = range == 0 ? 1.0 : range;
    final gridPaint = Paint()
      ..color = Colors.blueGrey.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = top + chartHeight * i / 3;
      canvas.drawLine(Offset(left, y), Offset(size.width - right, y), gridPaint);
    }
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = left + chartWidth * i / (values.length - 1);
      final normalized = (values[i] - minValue) / effectiveRange;
      final y = top + chartHeight * (1 - normalized);
      points.add(Offset(x, y));
    }
    final linePaint = Paint()
      ..color = const Color(0xFF1565C0)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, linePaint);
    final dotPaint = Paint()..color = const Color(0xFF1565C0);
    for (final point in points) {
      canvas.drawCircle(point, 3.5, dotPaint);
    }
    final labelStyle = const TextStyle(fontSize: 9, color: Colors.blueGrey);
    _drawLabel(canvas, _format(minValue), Offset(left, size.height - 14), labelStyle);
    _drawLabel(canvas, _format(maxValue), Offset(left, 0), labelStyle);
    _drawLabel(canvas, 'الأقدم', Offset(left, size.height - 2), labelStyle);
    _drawLabel(canvas, 'الأحدث', Offset(size.width - 42, size.height - 2), labelStyle);
  }

  String _format(double value) => value.toStringAsFixed(value == value.roundToDouble() ? 0 : 2);

  void _drawLabel(Canvas canvas, String text, Offset offset, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.rtl,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      oldDelegate.values != values;
}
