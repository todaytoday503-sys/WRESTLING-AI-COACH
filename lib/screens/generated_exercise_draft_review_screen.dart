import 'package:flutter/material.dart';

import '../services/generated_exercise_draft_repository.dart';

class GeneratedExerciseDraftReviewScreen extends StatefulWidget {
  const GeneratedExerciseDraftReviewScreen({super.key});

  @override
  State<GeneratedExerciseDraftReviewScreen> createState() =>
      _GeneratedExerciseDraftReviewScreenState();
}

class _GeneratedExerciseDraftReviewScreenState
    extends State<GeneratedExerciseDraftReviewScreen> {
  final _repository = GeneratedExerciseDraftRepository.instance;
  late Future<List<Map<String, Object?>>> _drafts;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _drafts = _repository.getDrafts();
  }

  String _value(Object? value, [String fallback = 'غير محدد']) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  String _statusLabel(Object? status) => switch (status?.toString()) {
        'approved' => 'معتمد',
        'rejected' => 'مرفوض',
        _ => 'بانتظار المراجعة',
      };

  Color _statusColor(Object? status) => switch (status?.toString()) {
        'approved' => Colors.green,
        'rejected' => Colors.red,
        _ => Colors.orange,
      };

  Future<void> _review(
    Map<String, Object?> draft, {
    required String reviewType,
  }) async {
    final id = (draft['id'] as num).toInt();
    final scientificStatus = draft['scientific_review_status']?.toString();
    if (reviewType == 'coach' && scientificStatus != 'approved') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يجب إتمام المراجعة العلمية أولًا.')),
      );
      return;
    }

    final reviewer = TextEditingController();
    final rationale = TextEditingController();
    final sourceTitle = TextEditingController(
      text: draft['scientific_source_title']?.toString() ?? '',
    );
    final sourceAuthor = TextEditingController(
      text: draft['scientific_source_author']?.toString() ?? '',
    );
    final sourceYear = TextEditingController(
      text: draft['scientific_source_year']?.toString() ?? '',
    );
    final sourcePage = TextEditingController(
      text: draft['scientific_source_page']?.toString() ?? '',
    );
    final sourceUrl = TextEditingController(
      text: draft['scientific_source_url']?.toString() ?? '',
    );
    String decision = 'approved';
    final isScientific = reviewType == 'scientific';

    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(isScientific ? 'المراجعة العلمية' : 'اعتماد المدرب'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: reviewer,
                    decoration: const InputDecoration(
                      labelText: 'اسم المراجع *',
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: decision,
                    decoration: const InputDecoration(labelText: 'القرار'),
                    items: const [
                      DropdownMenuItem(
                        value: 'approved',
                        child: Text('اعتماد'),
                      ),
                      DropdownMenuItem(
                        value: 'rejected',
                        child: Text('رفض'),
                      ),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => decision = value ?? decision),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: rationale,
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'مبرر القرار وملاحظات المراجعة *',
                    ),
                  ),
                  if (isScientific && decision == 'approved') ...[
                    const Divider(height: 24),
                    const Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'مرجع التحقق العلمي — مطلوب للاعتماد',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    TextField(
                      controller: sourceTitle,
                      decoration: const InputDecoration(
                        labelText: 'عنوان المرجع *',
                      ),
                    ),
                    TextField(
                      controller: sourceAuthor,
                      decoration: const InputDecoration(labelText: 'المؤلفون'),
                    ),
                    TextField(
                      controller: sourceYear,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'السنة'),
                    ),
                    TextField(
                      controller: sourcePage,
                      decoration: const InputDecoration(
                        labelText: 'الصفحة أو القسم المحدد *',
                      ),
                    ),
                    TextField(
                      controller: sourceUrl,
                      decoration: const InputDecoration(labelText: 'رابط المرجع'),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'لا تكتب بيانات مرجع غير مفحوص. اعتماد وصف التدريب لا يثبت جرعته.',
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 12, color: Colors.deepOrange),
                      ),
                    ),
                  ],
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
              child: const Text('حفظ القرار'),
            ),
          ],
        ),
      ),
    );

    if (accepted == true) {
      try {
        await _repository.updateReview(
          id: id,
          reviewType: reviewType,
          status: decision,
          reviewerName: reviewer.text,
          rationale: rationale.text,
          sourceTitle: isScientific ? sourceTitle.text : null,
          sourceAuthor: isScientific ? sourceAuthor.text : null,
          sourceYear: isScientific ? int.tryParse(sourceYear.text) : null,
          sourcePage: isScientific ? sourcePage.text : null,
          sourceUrl: isScientific ? sourceUrl.text : null,
        );
        if (!mounted) return;
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              decision == 'approved'
                  ? 'تم حفظ قرار المراجعة.'
                  : 'تم تسجيل رفض المسودة.',
            ),
          ),
        );
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ المراجعة: $error')),
        );
      }
    }

    reviewer.dispose();
    rationale.dispose();
    sourceTitle.dispose();
    sourceAuthor.dispose();
    sourceYear.dispose();
    sourcePage.dispose();
    sourceUrl.dispose();
  }

  Widget _statusChip(String title, Object? status) => Chip(
        label: Text('$title: ${_statusLabel(status)}'),
        backgroundColor: _statusColor(status).withOpacity(0.12),
        side: BorderSide(color: _statusColor(status).withOpacity(0.4)),
      );

  Future<void> _retryPromotion(int draftId) async {
    try {
      final exerciseId = await _repository.promoteApprovedDraftToLibrary(draftId);
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تمت الإضافة إلى المكتبة بالمعرّف: $exerciseId')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذرت الإضافة إلى المكتبة: $error')),
      );
    }
  }

  Widget _reviewHistory(int draftId) => FutureBuilder<List<Map<String, Object?>>>(
        future: _repository.getReviewHistory(draftId),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.all(8),
              child: LinearProgressIndicator(),
            );
          }
          if (snapshot.hasError) {
            return Text('تعذر تحميل سجل المراجعة: ${snapshot.error}');
          }
          final history = snapshot.data ?? const [];
          if (history.isEmpty) return const Text('لم تُسجل مراجعات بعد.');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: history.map((entry) => ListTile(
              dense: true,
              title: Text(
                '${entry['review_stage'] == 'scientific' ? 'مراجعة علمية' : 'اعتماد المدرب'} — ${_statusLabel(entry['new_status'])}',
                textAlign: TextAlign.right,
              ),
              subtitle: Text(
                '${_value(entry['reviewer_name'])} • ${_value(entry['reviewed_at'])}\\n${_value(entry['rationale'])}',
                textAlign: TextAlign.right,
              ),
            )).toList(),
          );
        },
      );

  Widget _draftCard(Map<String, Object?> draft) {
    final exercise = draft['exercise'] is Map
        ? Map<String, Object?>.from(draft['exercise'] as Map)
        : <String, Object?>{};
    final id = draft['id'];
    final promoted = draft['catalog_exercise_id'] != null;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${_value(draft['name'], 'مسودة تدريب')}  •  #$id',
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 6,
              children: [
                _statusChip('المراجعة العلمية', draft['scientific_review_status']),
                _statusChip('اعتماد المدرب', draft['coach_approval_status']),
              ],
            ),
            const Divider(),
            _detail('التصنيف', exercise['category']),
            _detail('الهدف', exercise['target_capacities']),
            _detail('الفئة / الخبرة', '${_value(exercise['age_group'])} • ${_value(exercise['training_level'])}'),
            _detail('الأسلوب', exercise['wrestling_style']),
            _detail('وصف المهمة', exercise['task_description']),
            _detail('السلامة', exercise['safety_note']),
            _detail('حالة الجرعة', 'غير مثبتة علميًا — لا تُنشأ جرعة تلقائية من هذه المراجعة'),
            if (promoted)
              Text(
                'أضيف إلى المكتبة بالمعرّف الداخلي ${draft['catalog_exercise_id']}',
                textAlign: TextAlign.right,
                style: const TextStyle(color: Colors.green),
              ),
            if (!promoted &&
                draft['scientific_review_status'] == 'approved' &&
                draft['coach_approval_status'] == 'approved')
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: () => _retryPromotion((id as num).toInt()),
                  icon: const Icon(Icons.library_add_check),
                  label: const Text('إعادة محاولة الإضافة إلى المكتبة'),
                ),
              ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('سجل المراجعة والقرارات'),
              children: [_reviewHistory((id as num).toInt())],
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  onPressed: draft['scientific_review_status'] == 'approved'
                      ? null
                      : () => _review(draft, reviewType: 'scientific'),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('مراجعة علمية'),
                ),
                FilledButton.tonalIcon(
                  onPressed: draft['scientific_review_status'] == 'approved' &&
                          draft['coach_approval_status'] != 'approved'
                      ? () => _review(draft, reviewType: 'coach')
                      : null,
                  icon: const Icon(Icons.verified_user_outlined),
                  label: const Text('اعتماد المدرب'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _detail(String label, Object? value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: RichText(
          textAlign: TextAlign.right,
          text: TextSpan(
            style: DefaultTextStyle.of(context).style,
            children: [
              TextSpan(
                text: '$label: ',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              TextSpan(text: _value(value)),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('مراجعة التدريبات المولّدة'),
          actions: [
            IconButton(
              tooltip: 'تحديث القائمة',
              onPressed: () => setState(_reload),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: FutureBuilder<List<Map<String, Object?>>>(
          future: _drafts,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('تعذر تحميل المسودات: ${snapshot.error}'));
            }
            final drafts = snapshot.data ?? const [];
            if (drafts.isEmpty) {
              return const Center(
                child: Text('لا توجد مسودات تدريبات مولّدة حتى الآن.'),
              );
            }
            return ListView.builder(
              itemCount: drafts.length,
              itemBuilder: (context, index) => _draftCard(drafts[index]),
            );
          },
        ),
      );
}
