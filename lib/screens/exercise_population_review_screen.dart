import 'package:flutter/material.dart';

import '../database/app_database.dart';

class ExercisePopulationReviewScreen extends StatefulWidget {
  const ExercisePopulationReviewScreen({super.key});

  @override
  State<ExercisePopulationReviewScreen> createState() =>
      _ExercisePopulationReviewScreenState();
}

class _ExercisePopulationReviewScreenState
    extends State<ExercisePopulationReviewScreen> {
  String ageGroup = 'الكل';
  String reviewFilter = 'الكل';
  late Future<List<Map<String, Object?>>> _records;
  late Future<List<Map<String, Object?>>> _sources;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _records = AppDatabase.instance.getExercisePopulationSuitability(
      ageGroup: ageGroup == 'الكل' ? null : ageGroup,
      reviewStatus: reviewFilter == 'الكل' ? null : reviewFilter,
    );
    _sources = AppDatabase.instance.getExerciseEvidenceSources();
  }

  void _refresh() {
    setState(_load);
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _scientificReview(
    Map<String, Object?> record,
    List<Map<String, Object?>> sources,
  ) async {
    final reviewer = TextEditingController();
    final locator = TextEditingController();
    final notes = TextEditingController();
    String? sourceId = sources.isEmpty ? null : sources.first['source_id']?.toString();
    String status = 'scientifically_approved';
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('المراجعة العلمية للملاءمة العمرية'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('التدريب: ${record['exercise_name']} – ${record['age_group']}'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: reviewer,
                    decoration: const InputDecoration(labelText: 'اسم المراجع العلمي *'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: sourceId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'المصدر العلمي المسجل *'),
                    items: sources.map((source) => DropdownMenuItem(
                      value: source['source_id']?.toString(),
                      child: Text(
                        '${source['title']} (${source['year'] ?? 'دون سنة'})',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    )).toList(),
                    onChanged: (value) => setDialogState(() => sourceId = value),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: locator,
                    decoration: const InputDecoration(
                      labelText: 'رقم الصفحة أو القسم المحدد *',
                      hintText: 'مثال: ص 12 أو قسم التدرج العمري',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: status,
                    decoration: const InputDecoration(labelText: 'نتيجة المراجعة'),
                    items: const [
                      DropdownMenuItem(
                        value: 'scientifically_approved',
                        child: Text('موافقة علمية'),
                      ),
                      DropdownMenuItem(
                        value: 'scientific_rejected',
                        child: Text('رفض علمي / يحتاج إعادة بناء'),
                      ),
                    ],
                    onChanged: (value) => setDialogState(() => status = value ?? status),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notes,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'مبررات المراجعة وملاحظاتها'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('حفظ المراجعة'),
            ),
          ],
        ),
      ),
    );
    if (result == true) {
      try {
        await AppDatabase.instance.reviewExercisePopulationScientifically(
          suitabilityId: record['id'] as int,
          reviewStatus: status,
          reviewerName: reviewer.text,
          sourceId: sourceId ?? '',
          sourcePage: RegExp(r'^[0-9]+(?:[-–][0-9]+)?$').hasMatch(locator.text.trim())
              ? locator.text.trim()
              : (locator.text.trim().startsWith('ص ')
                  ? locator.text.trim().substring(2)
                  : null),
          sourceSection: RegExp(r'^[0-9]+(?:[-–][0-9]+)?$').hasMatch(locator.text.trim()) ||
                  locator.text.trim().startsWith('ص ')
              ? null
              : locator.text.trim(),
          notes: notes.text,
        );
        _message('تم حفظ نتيجة المراجعة العلمية وتسجيلها في السجل.');
        _refresh();
      } catch (error) {
        _message(error.toString());
      }
    }
    reviewer.dispose();
    locator.dispose();
    notes.dispose();
  }

  Future<void> _coachReview(Map<String, Object?> record, String status) async {
    final coach = TextEditingController();
    final notes = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(status == 'coach_approved' ? 'اعتماد المدرب للملاءمة' : 'رفض المدرب للملاءمة'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('التدريب: ${record['exercise_name']} – ${record['age_group']}'),
              const SizedBox(height: 12),
              TextField(
                controller: coach,
                decoration: const InputDecoration(labelText: 'اسم المدرب *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'ملاحظات المدرب'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (result == true) {
      try {
        await AppDatabase.instance.reviewExercisePopulationByCoach(
          suitabilityId: record['id'] as int,
          approvalStatus: status,
          coachName: coach.text,
          notes: notes.text,
        );
        _message('تم تسجيل قرار المدرب.');
        _refresh();
      } catch (error) {
        _message(error.toString());
      }
    }
    coach.dispose();
    notes.dispose();
  }

  String _scientificLabel(Object? value) {
    switch (value) {
      case 'scientifically_approved':
        return 'مراجع علميًا';
      case 'scientific_rejected':
        return 'مرفوض علميًا';
      default:
        return 'بانتظار المراجعة العلمية';
    }
  }

  String _coachLabel(Object? value) {
    switch (value) {
      case 'coach_approved':
        return 'اعتماد المدرب مكتمل';
      case 'coach_rejected':
        return 'رفض المدرب';
      default:
        return 'بانتظار اعتماد المدرب';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('مراجعة الملاءمة العمرية'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: _sources,
        builder: (context, sourceSnapshot) {
          final sources = sourceSnapshot.data ?? const <Map<String, Object?>>[];
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      width: 150,
                      child: DropdownButtonFormField<String>(
                        value: ageGroup,
                        decoration: const InputDecoration(labelText: 'الفئة العمرية'),
                        items: const ['الكل', 'براعم', 'ناشئين']
                            .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            ageGroup = v;
                            _load();
                          });
                        },
                      ),
                    ),
                    SizedBox(
                      width: 210,
                      child: DropdownButtonFormField<String>(
                        value: reviewFilter,
                        decoration: const InputDecoration(labelText: 'حالة المراجعة العلمية'),
                        items: const [
                          DropdownMenuItem(value: 'الكل', child: Text('كل الحالات')),
                          DropdownMenuItem(
                            value: 'pending_scientific_review',
                            child: Text('بانتظار المراجعة'),
                          ),
                          DropdownMenuItem(
                            value: 'scientifically_approved',
                            child: Text('مراجع علميًا'),
                          ),
                          DropdownMenuItem(
                            value: 'scientific_rejected',
                            child: Text('مرفوض علميًا'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            reviewFilter = v;
                            _load();
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<List<Map<String, Object?>>>(
                  future: _records,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Text('تعذر تحميل السجلات: ${snapshot.error}'));
                    }
                    final records = snapshot.data ?? [];
                    if (records.isEmpty) {
                      return const Center(child: Text('لا توجد سجلات مطابقة للتصفية.'));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: records.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final record = records[index];
                        final scientificallyApproved =
                            record['review_status'] == 'scientifically_approved';
                        final sourceText = record['source_title'] == null
                            ? 'لم يربط مصدر محدد بعد'
                            : '${record['source_title']} – ${record['source_year'] ?? ''}';
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${record['exercise_name']} · ${record['age_group']}',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    Chip(label: Text(record['suitability_status'].toString())),
                                    Chip(label: Text(_scientificLabel(record['review_status']))),
                                    Chip(label: Text(_coachLabel(record['coach_approval_status']))),
                                  ],
                                ),
                                Text('المستوى والخبرة: ${record['training_level_guidance']}'),
                                const SizedBox(height: 4),
                                Text('المتطلبات: ${record['prerequisites']}'),
                                const SizedBox(height: 4),
                                Text('المصدر: $sourceText'),
                                if (record['source_page'] != null)
                                  Text('الصفحة: ${record['source_page']}'),
                                if (record['source_section'] != null)
                                  Text('القسم: ${record['source_section']}'),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: sourceSnapshot.connectionState == ConnectionState.done &&
                                              sources.isNotEmpty
                                          ? () => _scientificReview(record, sources)
                                          : null,
                                      icon: const Icon(Icons.science_outlined),
                                      label: const Text('مراجعة علمية'),
                                    ),
                                    if (scientificallyApproved &&
                                        record['suitability_status'] != 'غير موصى به حاليًا')
                                      FilledButton.icon(
                                        onPressed: () => _coachReview(record, 'coach_approved'),
                                        icon: const Icon(Icons.verified_outlined),
                                        label: const Text('اعتماد المدرب'),
                                      ),
                                    if (scientificallyApproved)
                                      TextButton(
                                        onPressed: () => _coachReview(record, 'coach_rejected'),
                                        child: const Text('رفض المدرب'),
                                      ),
                                  ],
                                ),
                                ExpansionTile(
                                  tilePadding: EdgeInsets.zero,
                                  title: const Text('مبررات الملاءمة وسجل المراجعة'),
                                  children: [
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Text(record['rationale'].toString()),
                                    ),
                                    FutureBuilder<List<Map<String, Object?>>>(
                                      future: AppDatabase.instance.getExercisePopulationReviewHistory(
                                        record['id'] as int,
                                      ),
                                      builder: (context, historySnapshot) {
                                        final history = historySnapshot.data ?? [];
                                        if (history.isEmpty) {
                                          return const ListTile(
                                            dense: true,
                                            title: Text('لا توجد مراجعات مسجلة بعد.'),
                                          );
                                        }
                                        return Column(
                                          children: history.map((entry) => ListTile(
                                            dense: true,
                                            title: Text(
                                              '${entry['review_stage'] == 'scientific' ? 'مراجعة علمية' : 'قرار المدرب'}: ${entry['new_status']}',
                                            ),
                                            subtitle: Text(
                                              '${entry['reviewer_name']} · ${entry['reviewed_at']}\n${entry['notes'] ?? ''}',
                                            ),
                                          )).toList(),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
).hasMatch(locator.text.trim())
              ? locator.text.trim()
              : (locator.text.trim().startsWith('ص ')
                  ? locator.text.trim().substring(2)
                  : null),
          sourceSection: RegExp(r'^\\d+(?:[-–]\\d+)?
          notes: notes.text,
        );
        _message('تم حفظ نتيجة المراجعة العلمية وتسجيلها في السجل.');
        _refresh();
      } catch (error) {
        _message(error.toString());
      }
    }
    reviewer.dispose();
    locator.dispose();
    notes.dispose();
  }

  Future<void> _coachReview(Map<String, Object?> record, String status) async {
    final coach = TextEditingController();
    final notes = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(status == 'coach_approved' ? 'اعتماد المدرب للملاءمة' : 'رفض المدرب للملاءمة'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('التدريب: ${record['exercise_name']} – ${record['age_group']}'),
              const SizedBox(height: 12),
              TextField(
                controller: coach,
                decoration: const InputDecoration(labelText: 'اسم المدرب *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'ملاحظات المدرب'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (result == true) {
      try {
        await AppDatabase.instance.reviewExercisePopulationByCoach(
          suitabilityId: record['id'] as int,
          approvalStatus: status,
          coachName: coach.text,
          notes: notes.text,
        );
        _message('تم تسجيل قرار المدرب.');
        _refresh();
      } catch (error) {
        _message(error.toString());
      }
    }
    coach.dispose();
    notes.dispose();
  }

  String _scientificLabel(Object? value) {
    switch (value) {
      case 'scientifically_approved':
        return 'مراجع علميًا';
      case 'scientific_rejected':
        return 'مرفوض علميًا';
      default:
        return 'بانتظار المراجعة العلمية';
    }
  }

  String _coachLabel(Object? value) {
    switch (value) {
      case 'coach_approved':
        return 'اعتماد المدرب مكتمل';
      case 'coach_rejected':
        return 'رفض المدرب';
      default:
        return 'بانتظار اعتماد المدرب';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('مراجعة الملاءمة العمرية'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: _sources,
        builder: (context, sourceSnapshot) {
          final sources = sourceSnapshot.data ?? const <Map<String, Object?>>[];
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      width: 150,
                      child: DropdownButtonFormField<String>(
                        value: ageGroup,
                        decoration: const InputDecoration(labelText: 'الفئة العمرية'),
                        items: const ['الكل', 'براعم', 'ناشئين']
                            .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            ageGroup = v;
                            _load();
                          });
                        },
                      ),
                    ),
                    SizedBox(
                      width: 210,
                      child: DropdownButtonFormField<String>(
                        value: reviewFilter,
                        decoration: const InputDecoration(labelText: 'حالة المراجعة العلمية'),
                        items: const [
                          DropdownMenuItem(value: 'الكل', child: Text('كل الحالات')),
                          DropdownMenuItem(
                            value: 'pending_scientific_review',
                            child: Text('بانتظار المراجعة'),
                          ),
                          DropdownMenuItem(
                            value: 'scientifically_approved',
                            child: Text('مراجع علميًا'),
                          ),
                          DropdownMenuItem(
                            value: 'scientific_rejected',
                            child: Text('مرفوض علميًا'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            reviewFilter = v;
                            _load();
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<List<Map<String, Object?>>>(
                  future: _records,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Text('تعذر تحميل السجلات: ${snapshot.error}'));
                    }
                    final records = snapshot.data ?? [];
                    if (records.isEmpty) {
                      return const Center(child: Text('لا توجد سجلات مطابقة للتصفية.'));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: records.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final record = records[index];
                        final scientificallyApproved =
                            record['review_status'] == 'scientifically_approved';
                        final sourceText = record['source_title'] == null
                            ? 'لم يربط مصدر محدد بعد'
                            : '${record['source_title']} – ${record['source_year'] ?? ''}';
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${record['exercise_name']} · ${record['age_group']}',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    Chip(label: Text(record['suitability_status'].toString())),
                                    Chip(label: Text(_scientificLabel(record['review_status']))),
                                    Chip(label: Text(_coachLabel(record['coach_approval_status']))),
                                  ],
                                ),
                                Text('المستوى والخبرة: ${record['training_level_guidance']}'),
                                const SizedBox(height: 4),
                                Text('المتطلبات: ${record['prerequisites']}'),
                                const SizedBox(height: 4),
                                Text('المصدر: $sourceText'),
                                if (record['source_page'] != null)
                                  Text('الصفحة: ${record['source_page']}'),
                                if (record['source_section'] != null)
                                  Text('القسم: ${record['source_section']}'),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: sourceSnapshot.connectionState == ConnectionState.done &&
                                              sources.isNotEmpty
                                          ? () => _scientificReview(record, sources)
                                          : null,
                                      icon: const Icon(Icons.science_outlined),
                                      label: const Text('مراجعة علمية'),
                                    ),
                                    if (scientificallyApproved &&
                                        record['suitability_status'] != 'غير موصى به حاليًا')
                                      FilledButton.icon(
                                        onPressed: () => _coachReview(record, 'coach_approved'),
                                        icon: const Icon(Icons.verified_outlined),
                                        label: const Text('اعتماد المدرب'),
                                      ),
                                    if (scientificallyApproved)
                                      TextButton(
                                        onPressed: () => _coachReview(record, 'coach_rejected'),
                                        child: const Text('رفض المدرب'),
                                      ),
                                  ],
                                ),
                                ExpansionTile(
                                  tilePadding: EdgeInsets.zero,
                                  title: const Text('مبررات الملاءمة وسجل المراجعة'),
                                  children: [
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Text(record['rationale'].toString()),
                                    ),
                                    FutureBuilder<List<Map<String, Object?>>>(
                                      future: AppDatabase.instance.getExercisePopulationReviewHistory(
                                        record['id'] as int,
                                      ),
                                      builder: (context, historySnapshot) {
                                        final history = historySnapshot.data ?? [];
                                        if (history.isEmpty) {
                                          return const ListTile(
                                            dense: true,
                                            title: Text('لا توجد مراجعات مسجلة بعد.'),
                                          );
                                        }
                                        return Column(
                                          children: history.map((entry) => ListTile(
                                            dense: true,
                                            title: Text(
                                              '${entry['review_stage'] == 'scientific' ? 'مراجعة علمية' : 'قرار المدرب'}: ${entry['new_status']}',
                                            ),
                                            subtitle: Text(
                                              '${entry['reviewer_name']} · ${entry['reviewed_at']}\n${entry['notes'] ?? ''}',
                                            ),
                                          )).toList(),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
).hasMatch(locator.text.trim()) ||
                  locator.text.trim().startsWith('ص ')
              ? null
              : locator.text.trim(),
          notes: notes.text,
        );
        _message('تم حفظ نتيجة المراجعة العلمية وتسجيلها في السجل.');
        _refresh();
      } catch (error) {
        _message(error.toString());
      }
    }
    reviewer.dispose();
    locator.dispose();
    notes.dispose();
  }

  Future<void> _coachReview(Map<String, Object?> record, String status) async {
    final coach = TextEditingController();
    final notes = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(status == 'coach_approved' ? 'اعتماد المدرب للملاءمة' : 'رفض المدرب للملاءمة'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('التدريب: ${record['exercise_name']} – ${record['age_group']}'),
              const SizedBox(height: 12),
              TextField(
                controller: coach,
                decoration: const InputDecoration(labelText: 'اسم المدرب *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'ملاحظات المدرب'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (result == true) {
      try {
        await AppDatabase.instance.reviewExercisePopulationByCoach(
          suitabilityId: record['id'] as int,
          approvalStatus: status,
          coachName: coach.text,
          notes: notes.text,
        );
        _message('تم تسجيل قرار المدرب.');
        _refresh();
      } catch (error) {
        _message(error.toString());
      }
    }
    coach.dispose();
    notes.dispose();
  }

  String _scientificLabel(Object? value) {
    switch (value) {
      case 'scientifically_approved':
        return 'مراجع علميًا';
      case 'scientific_rejected':
        return 'مرفوض علميًا';
      default:
        return 'بانتظار المراجعة العلمية';
    }
  }

  String _coachLabel(Object? value) {
    switch (value) {
      case 'coach_approved':
        return 'اعتماد المدرب مكتمل';
      case 'coach_rejected':
        return 'رفض المدرب';
      default:
        return 'بانتظار اعتماد المدرب';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('مراجعة الملاءمة العمرية'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: _sources,
        builder: (context, sourceSnapshot) {
          final sources = sourceSnapshot.data ?? const <Map<String, Object?>>[];
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      width: 150,
                      child: DropdownButtonFormField<String>(
                        value: ageGroup,
                        decoration: const InputDecoration(labelText: 'الفئة العمرية'),
                        items: const ['الكل', 'براعم', 'ناشئين']
                            .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            ageGroup = v;
                            _load();
                          });
                        },
                      ),
                    ),
                    SizedBox(
                      width: 210,
                      child: DropdownButtonFormField<String>(
                        value: reviewFilter,
                        decoration: const InputDecoration(labelText: 'حالة المراجعة العلمية'),
                        items: const [
                          DropdownMenuItem(value: 'الكل', child: Text('كل الحالات')),
                          DropdownMenuItem(
                            value: 'pending_scientific_review',
                            child: Text('بانتظار المراجعة'),
                          ),
                          DropdownMenuItem(
                            value: 'scientifically_approved',
                            child: Text('مراجع علميًا'),
                          ),
                          DropdownMenuItem(
                            value: 'scientific_rejected',
                            child: Text('مرفوض علميًا'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            reviewFilter = v;
                            _load();
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<List<Map<String, Object?>>>(
                  future: _records,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Text('تعذر تحميل السجلات: ${snapshot.error}'));
                    }
                    final records = snapshot.data ?? [];
                    if (records.isEmpty) {
                      return const Center(child: Text('لا توجد سجلات مطابقة للتصفية.'));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: records.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final record = records[index];
                        final scientificallyApproved =
                            record['review_status'] == 'scientifically_approved';
                        final sourceText = record['source_title'] == null
                            ? 'لم يربط مصدر محدد بعد'
                            : '${record['source_title']} – ${record['source_year'] ?? ''}';
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${record['exercise_name']} · ${record['age_group']}',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    Chip(label: Text(record['suitability_status'].toString())),
                                    Chip(label: Text(_scientificLabel(record['review_status']))),
                                    Chip(label: Text(_coachLabel(record['coach_approval_status']))),
                                  ],
                                ),
                                Text('المستوى والخبرة: ${record['training_level_guidance']}'),
                                const SizedBox(height: 4),
                                Text('المتطلبات: ${record['prerequisites']}'),
                                const SizedBox(height: 4),
                                Text('المصدر: $sourceText'),
                                if (record['source_page'] != null)
                                  Text('الصفحة: ${record['source_page']}'),
                                if (record['source_section'] != null)
                                  Text('القسم: ${record['source_section']}'),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: sourceSnapshot.connectionState == ConnectionState.done &&
                                              sources.isNotEmpty
                                          ? () => _scientificReview(record, sources)
                                          : null,
                                      icon: const Icon(Icons.science_outlined),
                                      label: const Text('مراجعة علمية'),
                                    ),
                                    if (scientificallyApproved &&
                                        record['suitability_status'] != 'غير موصى به حاليًا')
                                      FilledButton.icon(
                                        onPressed: () => _coachReview(record, 'coach_approved'),
                                        icon: const Icon(Icons.verified_outlined),
                                        label: const Text('اعتماد المدرب'),
                                      ),
                                    if (scientificallyApproved)
                                      TextButton(
                                        onPressed: () => _coachReview(record, 'coach_rejected'),
                                        child: const Text('رفض المدرب'),
                                      ),
                                  ],
                                ),
                                ExpansionTile(
                                  tilePadding: EdgeInsets.zero,
                                  title: const Text('مبررات الملاءمة وسجل المراجعة'),
                                  children: [
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Text(record['rationale'].toString()),
                                    ),
                                    FutureBuilder<List<Map<String, Object?>>>(
                                      future: AppDatabase.instance.getExercisePopulationReviewHistory(
                                        record['id'] as int,
                                      ),
                                      builder: (context, historySnapshot) {
                                        final history = historySnapshot.data ?? [];
                                        if (history.isEmpty) {
                                          return const ListTile(
                                            dense: true,
                                            title: Text('لا توجد مراجعات مسجلة بعد.'),
                                          );
                                        }
                                        return Column(
                                          children: history.map((entry) => ListTile(
                                            dense: true,
                                            title: Text(
                                              '${entry['review_stage'] == 'scientific' ? 'مراجعة علمية' : 'قرار المدرب'}: ${entry['new_status']}',
                                            ),
                                            subtitle: Text(
                                              '${entry['reviewer_name']} · ${entry['reviewed_at']}\n${entry['notes'] ?? ''}',
                                            ),
                                          )).toList(),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
).hasMatch(locator.text.trim())
              ? locator.text.trim()
              : (locator.text.trim().startsWith('ص ')
                  ? locator.text.trim().substring(2)
                  : null),
          sourceSection: RegExp(r'^\\d+(?:[-–]\\d+)?$').hasMatch(locator.text.trim()) ||
                  locator.text.trim().startsWith('ص ')
              ? null
              : locator.text.trim(),
          notes: notes.text,
        );
        _message('تم حفظ نتيجة المراجعة العلمية وتسجيلها في السجل.');
        _refresh();
      } catch (error) {
        _message(error.toString());
      }
    }
    reviewer.dispose();
    locator.dispose();
    notes.dispose();
  }

  Future<void> _coachReview(Map<String, Object?> record, String status) async {
    final coach = TextEditingController();
    final notes = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(status == 'coach_approved' ? 'اعتماد المدرب للملاءمة' : 'رفض المدرب للملاءمة'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('التدريب: ${record['exercise_name']} – ${record['age_group']}'),
              const SizedBox(height: 12),
              TextField(
                controller: coach,
                decoration: const InputDecoration(labelText: 'اسم المدرب *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'ملاحظات المدرب'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (result == true) {
      try {
        await AppDatabase.instance.reviewExercisePopulationByCoach(
          suitabilityId: record['id'] as int,
          approvalStatus: status,
          coachName: coach.text,
          notes: notes.text,
        );
        _message('تم تسجيل قرار المدرب.');
        _refresh();
      } catch (error) {
        _message(error.toString());
      }
    }
    coach.dispose();
    notes.dispose();
  }

  String _scientificLabel(Object? value) {
    switch (value) {
      case 'scientifically_approved':
        return 'مراجع علميًا';
      case 'scientific_rejected':
        return 'مرفوض علميًا';
      default:
        return 'بانتظار المراجعة العلمية';
    }
  }

  String _coachLabel(Object? value) {
    switch (value) {
      case 'coach_approved':
        return 'اعتماد المدرب مكتمل';
      case 'coach_rejected':
        return 'رفض المدرب';
      default:
        return 'بانتظار اعتماد المدرب';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('مراجعة الملاءمة العمرية'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: _sources,
        builder: (context, sourceSnapshot) {
          final sources = sourceSnapshot.data ?? const <Map<String, Object?>>[];
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      width: 150,
                      child: DropdownButtonFormField<String>(
                        value: ageGroup,
                        decoration: const InputDecoration(labelText: 'الفئة العمرية'),
                        items: const ['الكل', 'براعم', 'ناشئين']
                            .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            ageGroup = v;
                            _load();
                          });
                        },
                      ),
                    ),
                    SizedBox(
                      width: 210,
                      child: DropdownButtonFormField<String>(
                        value: reviewFilter,
                        decoration: const InputDecoration(labelText: 'حالة المراجعة العلمية'),
                        items: const [
                          DropdownMenuItem(value: 'الكل', child: Text('كل الحالات')),
                          DropdownMenuItem(
                            value: 'pending_scientific_review',
                            child: Text('بانتظار المراجعة'),
                          ),
                          DropdownMenuItem(
                            value: 'scientifically_approved',
                            child: Text('مراجع علميًا'),
                          ),
                          DropdownMenuItem(
                            value: 'scientific_rejected',
                            child: Text('مرفوض علميًا'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            reviewFilter = v;
                            _load();
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<List<Map<String, Object?>>>(
                  future: _records,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Text('تعذر تحميل السجلات: ${snapshot.error}'));
                    }
                    final records = snapshot.data ?? [];
                    if (records.isEmpty) {
                      return const Center(child: Text('لا توجد سجلات مطابقة للتصفية.'));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: records.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final record = records[index];
                        final scientificallyApproved =
                            record['review_status'] == 'scientifically_approved';
                        final sourceText = record['source_title'] == null
                            ? 'لم يربط مصدر محدد بعد'
                            : '${record['source_title']} – ${record['source_year'] ?? ''}';
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${record['exercise_name']} · ${record['age_group']}',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    Chip(label: Text(record['suitability_status'].toString())),
                                    Chip(label: Text(_scientificLabel(record['review_status']))),
                                    Chip(label: Text(_coachLabel(record['coach_approval_status']))),
                                  ],
                                ),
                                Text('المستوى والخبرة: ${record['training_level_guidance']}'),
                                const SizedBox(height: 4),
                                Text('المتطلبات: ${record['prerequisites']}'),
                                const SizedBox(height: 4),
                                Text('المصدر: $sourceText'),
                                if (record['source_page'] != null)
                                  Text('الصفحة: ${record['source_page']}'),
                                if (record['source_section'] != null)
                                  Text('القسم: ${record['source_section']}'),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: sourceSnapshot.connectionState == ConnectionState.done &&
                                              sources.isNotEmpty
                                          ? () => _scientificReview(record, sources)
                                          : null,
                                      icon: const Icon(Icons.science_outlined),
                                      label: const Text('مراجعة علمية'),
                                    ),
                                    if (scientificallyApproved &&
                                        record['suitability_status'] != 'غير موصى به حاليًا')
                                      FilledButton.icon(
                                        onPressed: () => _coachReview(record, 'coach_approved'),
                                        icon: const Icon(Icons.verified_outlined),
                                        label: const Text('اعتماد المدرب'),
                                      ),
                                    if (scientificallyApproved)
                                      TextButton(
                                        onPressed: () => _coachReview(record, 'coach_rejected'),
                                        child: const Text('رفض المدرب'),
                                      ),
                                  ],
                                ),
                                ExpansionTile(
                                  tilePadding: EdgeInsets.zero,
                                  title: const Text('مبررات الملاءمة وسجل المراجعة'),
                                  children: [
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Text(record['rationale'].toString()),
                                    ),
                                    FutureBuilder<List<Map<String, Object?>>>(
                                      future: AppDatabase.instance.getExercisePopulationReviewHistory(
                                        record['id'] as int,
                                      ),
                                      builder: (context, historySnapshot) {
                                        final history = historySnapshot.data ?? [];
                                        if (history.isEmpty) {
                                          return const ListTile(
                                            dense: true,
                                            title: Text('لا توجد مراجعات مسجلة بعد.'),
                                          );
                                        }
                                        return Column(
                                          children: history.map((entry) => ListTile(
                                            dense: true,
                                            title: Text(
                                              '${entry['review_stage'] == 'scientific' ? 'مراجعة علمية' : 'قرار المدرب'}: ${entry['new_status']}',
                                            ),
                                            subtitle: Text(
                                              '${entry['reviewer_name']} · ${entry['reviewed_at']}\n${entry['notes'] ?? ''}',
                                            ),
                                          )).toList(),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
).hasMatch(locator.text.trim())
              ? locator.text.trim()
              : (locator.text.trim().startsWith('ص ')
                  ? locator.text.trim().substring(2)
                  : null),
          sourceSection: RegExp(r'^\\d+(?:[-–]\\d+)?
          notes: notes.text,
        );
        _message('تم حفظ نتيجة المراجعة العلمية وتسجيلها في السجل.');
        _refresh();
      } catch (error) {
        _message(error.toString());
      }
    }
    reviewer.dispose();
    locator.dispose();
    notes.dispose();
  }

  Future<void> _coachReview(Map<String, Object?> record, String status) async {
    final coach = TextEditingController();
    final notes = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(status == 'coach_approved' ? 'اعتماد المدرب للملاءمة' : 'رفض المدرب للملاءمة'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('التدريب: ${record['exercise_name']} – ${record['age_group']}'),
              const SizedBox(height: 12),
              TextField(
                controller: coach,
                decoration: const InputDecoration(labelText: 'اسم المدرب *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'ملاحظات المدرب'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (result == true) {
      try {
        await AppDatabase.instance.reviewExercisePopulationByCoach(
          suitabilityId: record['id'] as int,
          approvalStatus: status,
          coachName: coach.text,
          notes: notes.text,
        );
        _message('تم تسجيل قرار المدرب.');
        _refresh();
      } catch (error) {
        _message(error.toString());
      }
    }
    coach.dispose();
    notes.dispose();
  }

  String _scientificLabel(Object? value) {
    switch (value) {
      case 'scientifically_approved':
        return 'مراجع علميًا';
      case 'scientific_rejected':
        return 'مرفوض علميًا';
      default:
        return 'بانتظار المراجعة العلمية';
    }
  }

  String _coachLabel(Object? value) {
    switch (value) {
      case 'coach_approved':
        return 'اعتماد المدرب مكتمل';
      case 'coach_rejected':
        return 'رفض المدرب';
      default:
        return 'بانتظار اعتماد المدرب';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('مراجعة الملاءمة العمرية'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: _sources,
        builder: (context, sourceSnapshot) {
          final sources = sourceSnapshot.data ?? const <Map<String, Object?>>[];
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      width: 150,
                      child: DropdownButtonFormField<String>(
                        value: ageGroup,
                        decoration: const InputDecoration(labelText: 'الفئة العمرية'),
                        items: const ['الكل', 'براعم', 'ناشئين']
                            .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            ageGroup = v;
                            _load();
                          });
                        },
                      ),
                    ),
                    SizedBox(
                      width: 210,
                      child: DropdownButtonFormField<String>(
                        value: reviewFilter,
                        decoration: const InputDecoration(labelText: 'حالة المراجعة العلمية'),
                        items: const [
                          DropdownMenuItem(value: 'الكل', child: Text('كل الحالات')),
                          DropdownMenuItem(
                            value: 'pending_scientific_review',
                            child: Text('بانتظار المراجعة'),
                          ),
                          DropdownMenuItem(
                            value: 'scientifically_approved',
                            child: Text('مراجع علميًا'),
                          ),
                          DropdownMenuItem(
                            value: 'scientific_rejected',
                            child: Text('مرفوض علميًا'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            reviewFilter = v;
                            _load();
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<List<Map<String, Object?>>>(
                  future: _records,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Text('تعذر تحميل السجلات: ${snapshot.error}'));
                    }
                    final records = snapshot.data ?? [];
                    if (records.isEmpty) {
                      return const Center(child: Text('لا توجد سجلات مطابقة للتصفية.'));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: records.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final record = records[index];
                        final scientificallyApproved =
                            record['review_status'] == 'scientifically_approved';
                        final sourceText = record['source_title'] == null
                            ? 'لم يربط مصدر محدد بعد'
                            : '${record['source_title']} – ${record['source_year'] ?? ''}';
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${record['exercise_name']} · ${record['age_group']}',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    Chip(label: Text(record['suitability_status'].toString())),
                                    Chip(label: Text(_scientificLabel(record['review_status']))),
                                    Chip(label: Text(_coachLabel(record['coach_approval_status']))),
                                  ],
                                ),
                                Text('المستوى والخبرة: ${record['training_level_guidance']}'),
                                const SizedBox(height: 4),
                                Text('المتطلبات: ${record['prerequisites']}'),
                                const SizedBox(height: 4),
                                Text('المصدر: $sourceText'),
                                if (record['source_page'] != null)
                                  Text('الصفحة: ${record['source_page']}'),
                                if (record['source_section'] != null)
                                  Text('القسم: ${record['source_section']}'),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: sourceSnapshot.connectionState == ConnectionState.done &&
                                              sources.isNotEmpty
                                          ? () => _scientificReview(record, sources)
                                          : null,
                                      icon: const Icon(Icons.science_outlined),
                                      label: const Text('مراجعة علمية'),
                                    ),
                                    if (scientificallyApproved &&
                                        record['suitability_status'] != 'غير موصى به حاليًا')
                                      FilledButton.icon(
                                        onPressed: () => _coachReview(record, 'coach_approved'),
                                        icon: const Icon(Icons.verified_outlined),
                                        label: const Text('اعتماد المدرب'),
                                      ),
                                    if (scientificallyApproved)
                                      TextButton(
                                        onPressed: () => _coachReview(record, 'coach_rejected'),
                                        child: const Text('رفض المدرب'),
                                      ),
                                  ],
                                ),
                                ExpansionTile(
                                  tilePadding: EdgeInsets.zero,
                                  title: const Text('مبررات الملاءمة وسجل المراجعة'),
                                  children: [
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Text(record['rationale'].toString()),
                                    ),
                                    FutureBuilder<List<Map<String, Object?>>>(
                                      future: AppDatabase.instance.getExercisePopulationReviewHistory(
                                        record['id'] as int,
                                      ),
                                      builder: (context, historySnapshot) {
                                        final history = historySnapshot.data ?? [];
                                        if (history.isEmpty) {
                                          return const ListTile(
                                            dense: true,
                                            title: Text('لا توجد مراجعات مسجلة بعد.'),
                                          );
                                        }
                                        return Column(
                                          children: history.map((entry) => ListTile(
                                            dense: true,
                                            title: Text(
                                              '${entry['review_stage'] == 'scientific' ? 'مراجعة علمية' : 'قرار المدرب'}: ${entry['new_status']}',
                                            ),
                                            subtitle: Text(
                                              '${entry['reviewer_name']} · ${entry['reviewed_at']}\n${entry['notes'] ?? ''}',
                                            ),
                                          )).toList(),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
).hasMatch(locator.text.trim()) ||
                  locator.text.trim().startsWith('ص ')
              ? null
              : locator.text.trim(),
          notes: notes.text,
        );
        _message('تم حفظ نتيجة المراجعة العلمية وتسجيلها في السجل.');
        _refresh();
      } catch (error) {
        _message(error.toString());
      }
    }
    reviewer.dispose();
    locator.dispose();
    notes.dispose();
  }

  Future<void> _coachReview(Map<String, Object?> record, String status) async {
    final coach = TextEditingController();
    final notes = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(status == 'coach_approved' ? 'اعتماد المدرب للملاءمة' : 'رفض المدرب للملاءمة'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('التدريب: ${record['exercise_name']} – ${record['age_group']}'),
              const SizedBox(height: 12),
              TextField(
                controller: coach,
                decoration: const InputDecoration(labelText: 'اسم المدرب *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'ملاحظات المدرب'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (result == true) {
      try {
        await AppDatabase.instance.reviewExercisePopulationByCoach(
          suitabilityId: record['id'] as int,
          approvalStatus: status,
          coachName: coach.text,
          notes: notes.text,
        );
        _message('تم تسجيل قرار المدرب.');
        _refresh();
      } catch (error) {
        _message(error.toString());
      }
    }
    coach.dispose();
    notes.dispose();
  }

  String _scientificLabel(Object? value) {
    switch (value) {
      case 'scientifically_approved':
        return 'مراجع علميًا';
      case 'scientific_rejected':
        return 'مرفوض علميًا';
      default:
        return 'بانتظار المراجعة العلمية';
    }
  }

  String _coachLabel(Object? value) {
    switch (value) {
      case 'coach_approved':
        return 'اعتماد المدرب مكتمل';
      case 'coach_rejected':
        return 'رفض المدرب';
      default:
        return 'بانتظار اعتماد المدرب';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('مراجعة الملاءمة العمرية'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: _sources,
        builder: (context, sourceSnapshot) {
          final sources = sourceSnapshot.data ?? const <Map<String, Object?>>[];
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      width: 150,
                      child: DropdownButtonFormField<String>(
                        value: ageGroup,
                        decoration: const InputDecoration(labelText: 'الفئة العمرية'),
                        items: const ['الكل', 'براعم', 'ناشئين']
                            .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            ageGroup = v;
                            _load();
                          });
                        },
                      ),
                    ),
                    SizedBox(
                      width: 210,
                      child: DropdownButtonFormField<String>(
                        value: reviewFilter,
                        decoration: const InputDecoration(labelText: 'حالة المراجعة العلمية'),
                        items: const [
                          DropdownMenuItem(value: 'الكل', child: Text('كل الحالات')),
                          DropdownMenuItem(
                            value: 'pending_scientific_review',
                            child: Text('بانتظار المراجعة'),
                          ),
                          DropdownMenuItem(
                            value: 'scientifically_approved',
                            child: Text('مراجع علميًا'),
                          ),
                          DropdownMenuItem(
                            value: 'scientific_rejected',
                            child: Text('مرفوض علميًا'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            reviewFilter = v;
                            _load();
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<List<Map<String, Object?>>>(
                  future: _records,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Text('تعذر تحميل السجلات: ${snapshot.error}'));
                    }
                    final records = snapshot.data ?? [];
                    if (records.isEmpty) {
                      return const Center(child: Text('لا توجد سجلات مطابقة للتصفية.'));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: records.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final record = records[index];
                        final scientificallyApproved =
                            record['review_status'] == 'scientifically_approved';
                        final sourceText = record['source_title'] == null
                            ? 'لم يربط مصدر محدد بعد'
                            : '${record['source_title']} – ${record['source_year'] ?? ''}';
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${record['exercise_name']} · ${record['age_group']}',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    Chip(label: Text(record['suitability_status'].toString())),
                                    Chip(label: Text(_scientificLabel(record['review_status']))),
                                    Chip(label: Text(_coachLabel(record['coach_approval_status']))),
                                  ],
                                ),
                                Text('المستوى والخبرة: ${record['training_level_guidance']}'),
                                const SizedBox(height: 4),
                                Text('المتطلبات: ${record['prerequisites']}'),
                                const SizedBox(height: 4),
                                Text('المصدر: $sourceText'),
                                if (record['source_page'] != null)
                                  Text('الصفحة: ${record['source_page']}'),
                                if (record['source_section'] != null)
                                  Text('القسم: ${record['source_section']}'),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: sourceSnapshot.connectionState == ConnectionState.done &&
                                              sources.isNotEmpty
                                          ? () => _scientificReview(record, sources)
                                          : null,
                                      icon: const Icon(Icons.science_outlined),
                                      label: const Text('مراجعة علمية'),
                                    ),
                                    if (scientificallyApproved &&
                                        record['suitability_status'] != 'غير موصى به حاليًا')
                                      FilledButton.icon(
                                        onPressed: () => _coachReview(record, 'coach_approved'),
                                        icon: const Icon(Icons.verified_outlined),
                                        label: const Text('اعتماد المدرب'),
                                      ),
                                    if (scientificallyApproved)
                                      TextButton(
                                        onPressed: () => _coachReview(record, 'coach_rejected'),
                                        child: const Text('رفض المدرب'),
                                      ),
                                  ],
                                ),
                                ExpansionTile(
                                  tilePadding: EdgeInsets.zero,
                                  title: const Text('مبررات الملاءمة وسجل المراجعة'),
                                  children: [
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Text(record['rationale'].toString()),
                                    ),
                                    FutureBuilder<List<Map<String, Object?>>>(
                                      future: AppDatabase.instance.getExercisePopulationReviewHistory(
                                        record['id'] as int,
                                      ),
                                      builder: (context, historySnapshot) {
                                        final history = historySnapshot.data ?? [];
                                        if (history.isEmpty) {
                                          return const ListTile(
                                            dense: true,
                                            title: Text('لا توجد مراجعات مسجلة بعد.'),
                                          );
                                        }
                                        return Column(
                                          children: history.map((entry) => ListTile(
                                            dense: true,
                                            title: Text(
                                              '${entry['review_stage'] == 'scientific' ? 'مراجعة علمية' : 'قرار المدرب'}: ${entry['new_status']}',
                                            ),
                                            subtitle: Text(
                                              '${entry['reviewer_name']} · ${entry['reviewed_at']}\n${entry['notes'] ?? ''}',
                                            ),
                                          )).toList(),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
