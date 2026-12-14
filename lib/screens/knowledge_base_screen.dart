import 'package:flutter/material.dart';
import '../database/app_database.dart';

class KnowledgeBaseScreen extends StatefulWidget {
  final int? initialReferenceId;
  final String? initialSourcePage;
  final String? initialEvidenceExcerpt;

  const KnowledgeBaseScreen({
    super.key,
    this.initialReferenceId,
    this.initialSourcePage,
    this.initialEvidenceExcerpt,
  });
  @override
  State<KnowledgeBaseScreen> createState() => _KnowledgeBaseScreenState();
}

class _KnowledgeBaseScreenState extends State<KnowledgeBaseScreen> {
  final search = TextEditingController();
  late Future<List<Map<String, Object?>>> rules;
  String status = 'الكل';
  String ageGroup = 'كل الفئات';
  String wrestlingStyle = 'كلاهما';

  @override
  void initState() {
    super.initState();
    load();
    if (widget.initialReferenceId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) addRule();
      });
    }
  }
  @override
  void dispose() { search.dispose(); super.dispose(); }
  void load() {
    rules = AppDatabase.instance.getKnowledgeRules(
      search: search.text,
      reviewStatus: status == 'الكل' ? null : status,
      ageGroup: ageGroup,
      wrestlingStyle: wrestlingStyle,
    );
  }
  void message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }
  String statusLabel(String value) {
    switch (value) {
      case 'approved': return 'معتمدة';
      case 'pending_review': return 'قيد المراجعة';
      case 'rejected': return 'مرفوضة';
      default: return 'مسودة';
    }
  }

  Future<void> addRule() async {
    final refs = await AppDatabase.instance.getScientificReferences(reviewStatus: 'approved');
    if (!mounted) return;
    if (refs.isEmpty) {
      message('لا توجد مراجع معتمدة. اعتمد مرجعًا موثقًا أولاً.');
      return;
    }
    final fields = <String, TextEditingController>{
      'title': TextEditingController(), 'rule': TextEditingController(),
      'domain': TextEditingController(), 'capacity': TextEditingController(),
      'conditions': TextEditingController(), 'cautions': TextEditingController(),
      'page': TextEditingController(text: widget.initialSourcePage ?? ''),
      'note': TextEditingController(text: widget.initialEvidenceExcerpt ?? ''),
    };
    final preferredReference = refs.where((r) => r['id'] == widget.initialReferenceId);
    int referenceId = preferredReference.isNotEmpty
        ? preferredReference.first['id'] as int
        : refs.first['id'] as int;
    String age = 'براعم وناشئون', style = 'كلاهما', evidence = 'غير محدد';
    final ok = await showDialog<bool>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('إضافة قاعدة علمية'),
        content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: fields['title'], decoration: const InputDecoration(labelText: 'عنوان القاعدة *')),
            TextField(controller: fields['rule'], maxLines: 4, decoration: const InputDecoration(labelText: 'نص القاعدة / المبدأ *')),
            TextField(controller: fields['domain'], decoration: const InputDecoration(labelText: 'المجال (قوة، سرعة، مهارة، حمل...) *')),
            TextField(controller: fields['capacity'], decoration: const InputDecoration(labelText: 'القدرة أو العنصر المستهدف')),
            DropdownButtonFormField<String>(value: age, decoration: const InputDecoration(labelText: 'الفئة العمرية'), items: const ['براعم وناشئون','براعم','ناشئون'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(), onChanged:(v)=>setDialog(()=>age=v??age)),
            DropdownButtonFormField<String>(value: style, decoration: const InputDecoration(labelText: 'أسلوب المصارعة'), items: const ['كلاهما','حرة','رومانية'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(), onChanged:(v)=>setDialog(()=>style=v??style)),
            TextField(controller: fields['conditions'], maxLines: 2, decoration: const InputDecoration(labelText: 'شروط التطبيق وحدوده *')),
            TextField(controller: fields['cautions'], maxLines: 2, decoration: const InputDecoration(labelText: 'التحذيرات وموانع التطبيق')),
            DropdownButtonFormField<String>(value:evidence, decoration:const InputDecoration(labelText:'قوة الدليل (تقدير المراجع)'), items:const ['غير محدد','مباشر في المصارعة','دليل رياضي عام','إرشاد/توافق رسمي','دليل محدود'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(), onChanged:(v)=>setDialog(()=>evidence=v??evidence)),
            DropdownButtonFormField<int>(value:referenceId, isExpanded:true, decoration:const InputDecoration(labelText:'المرجع المعتمد *'), items:refs.map((r)=>DropdownMenuItem(value:r['id'] as int, child:Text('${r['title']} — ${r['authors']}', overflow:TextOverflow.ellipsis))).toList(), onChanged:(v)=>setDialog(()=>referenceId=v??referenceId)),
            TextField(controller: fields['page'], decoration: const InputDecoration(labelText: 'رقم الصفحة / الفصل / القسم *')),
            TextField(controller: fields['note'], maxLines: 2, decoration: const InputDecoration(labelText: 'كيف يدعم المصدر هذه القاعدة؟')),
            const SizedBox(height:8),
            const Text('تحفظ القاعدة كمسودة. لا تستخدم في توليد البرامج أو الجرعات، ولا تعتمد إلا بعد مراجعة المدرب للمصدر والصفحة والشروط.', style:TextStyle(color:Colors.deepOrange)),
          ],
        ))),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
          FilledButton(onPressed:()=>Navigator.pop(ctx,fields['title']!.text.trim().isNotEmpty && fields['rule']!.text.trim().isNotEmpty && fields['domain']!.text.trim().isNotEmpty && fields['conditions']!.text.trim().isNotEmpty && fields['page']!.text.trim().isNotEmpty),child:const Text('حفظ كمسودة')),
        ],
      )),
    );
    if (ok == true) {
      try {
        await AppDatabase.instance.addKnowledgeRule(
          title:fields['title']!.text, ruleText:fields['rule']!.text,
          domain:fields['domain']!.text, targetCapacity:fields['capacity']!.text,
          ageGroup:age, wrestlingStyle:style,
          applicationConditions:fields['conditions']!.text,
          cautions:fields['cautions']!.text, evidenceLevel:evidence,
          referenceId:referenceId, sourcePage:fields['page']!.text,
          evidenceNote:fields['note']!.text,
        );
        if(mounted) setState(load);
        message('حُفظت القاعدة كمسودة مرتبطة بمرجع معتمد');
      } catch(e) { message('تعذر حفظ القاعدة: $e'); }
    }
    for(final f in fields.values) { f.dispose(); }
  }


  Future<void> showRuleDetails(Map<String, Object?> item) async {
    final ruleId = item['id'] as int;
    final sources = await AppDatabase.instance.getKnowledgeRuleSources(ruleId);
    final reviewHistory = await AppDatabase.instance.getKnowledgeRuleReviews(ruleId);
    final versions = await AppDatabase.instance.getKnowledgeRuleVersions(ruleId);
    final changeLog = await AppDatabase.instance.getKnowledgeRuleChangeLog(ruleId);
    if (!mounted) return;
    showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Text(item['title']?.toString() ?? ''),
      content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(item['rule_text']?.toString() ?? ''),
          const SizedBox(height: 12),
          Text('المجال: ${item['domain']}'),
          Text('الفئة العمرية: ${item['age_group']}'),
          Text('أسلوب المصارعة: ${item['wrestling_style']}'),
          const SizedBox(height: 8),
          const Text('شروط التطبيق', style: TextStyle(fontWeight: FontWeight.bold)),
          Text(item['application_conditions']?.toString() ?? 'غير مسجلة'),
          const SizedBox(height: 8),
          const Text('التحذيرات', style: TextStyle(fontWeight: FontWeight.bold)),
          Text((item['cautions']?.toString().isNotEmpty ?? false) ? item['cautions'].toString() : 'لا توجد تحذيرات مسجلة'),
          const SizedBox(height: 8),
          Text('قوة الدليل: ${item['evidence_level']}'),
          const Divider(),
          const Text('المراجع والصفحات الداعمة', style: TextStyle(fontWeight: FontWeight.bold)),
          if (sources.isEmpty) const Text('لا توجد إحالات مصدرية مسجلة.'),
          ...sources.map((source) => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(source['reference_title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
              Text('المؤلفون: ${source['authors'] ?? 'غير محدد'}'),
              Text('سنة النشر: ${source['publication_year'] ?? 'غير محددة'}'),
              Text('الصفحة / الفصل: ${source['source_page']}'),
              if ((source['reference_status']?.toString() ?? '') != 'approved')
                const Text('تنبيه: حالة المرجع ليست «معتمدًا» حاليًا.', style: TextStyle(color: Colors.deepOrange)),
              if ((source['evidence_note']?.toString() ?? '').isNotEmpty)
                Text('وجه الاستدلال: ${source['evidence_note']}'),
            ]),
          )),
          const Divider(),
          const Text('سجل إصدارات القاعدة', style: TextStyle(fontWeight: FontWeight.bold)),
          if (versions.isEmpty) const Text('لا توجد نسخ سابقة محفوظة؛ ستظهر هنا النسخ قبل أي تعديل لاحق.'),
          ...versions.map((version) => Card(
            margin: const EdgeInsets.only(top: 6),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('نسخة سابقة — ${version['created_at']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('العنوان: ${version['title']}'),
                Text('الحالة السابقة: ${statusLabel(version['previous_review_status']?.toString() ?? 'draft')}'),
                Text('المعتمد السابق: ${version['previous_approved_by'] ?? 'لا يوجد'}'),
                Text('عدّل بواسطة: ${version['changed_by'] ?? 'غير محدد'}'),
                Text('سبب التعديل: ${version['change_reason'] ?? 'غير مسجل'}'),
              ]),
            ),
          )),
          const Divider(),
          const Text('سجل تغييرات القاعدة', style: TextStyle(fontWeight: FontWeight.bold)),
          if (changeLog.isEmpty) const Text('لا توجد تغييرات مسجلة.'),
          ...changeLog.map((entry) => Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text('${entry['action']} — ${entry['changed_by']} — ${entry['created_at']}\\nالسبب: ${entry['change_reason']}'),
          )),
          const Divider(),
          const Text('سجل المراجعة والاعتماد', style: TextStyle(fontWeight: FontWeight.bold)),
          if (reviewHistory.isEmpty) const Text('لم تسجل مراجعات سابقة.'),
          ...reviewHistory.map((entry) => Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${statusLabel(entry['action']?.toString() ?? 'draft')} — ${entry['reviewer']} — ${entry['created_at']}${(entry['notes']?.toString() ?? '').isEmpty ? '' : '\\n${entry['notes']}'}'),
          )),
          if ((item['review_notes']?.toString() ?? '').isNotEmpty) ...[
            const Divider(),
            const Text('ملاحظات المراجعة', style: TextStyle(fontWeight: FontWeight.bold)),
            Text(item['review_notes'].toString()),
          ],
        ],
      ))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق'))],
    ));
  }

  Future<void> editRule(Map<String,Object?> item) async {
    final fields = <String, TextEditingController>{
      'title': TextEditingController(text:item['title']?.toString()??''),
      'rule': TextEditingController(text:item['rule_text']?.toString()??''),
      'domain': TextEditingController(text:item['domain']?.toString()??''),
      'capacity': TextEditingController(text:item['target_capacity']?.toString()??''),
      'conditions': TextEditingController(text:item['application_conditions']?.toString()??''),
      'cautions': TextEditingController(text:item['cautions']?.toString()??''),
      'reviewer': TextEditingController(),
      'reason': TextEditingController(),
    };
    String age = item['age_group']?.toString()??'براعم وناشئون';
    String style = item['wrestling_style']?.toString()??'كلاهما';
    String evidence = item['evidence_level']?.toString()??'غير محدد';
    final ok = await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('تعديل القاعدة العلمية'),
      content:SizedBox(width:520,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:fields['title'],decoration:const InputDecoration(labelText:'عنوان القاعدة *')),
        TextField(controller:fields['rule'],maxLines:4,decoration:const InputDecoration(labelText:'نص القاعدة *')),
        TextField(controller:fields['domain'],decoration:const InputDecoration(labelText:'المجال *')),
        TextField(controller:fields['capacity'],decoration:const InputDecoration(labelText:'القدرة المستهدفة')),
        DropdownButtonFormField<String>(value:age,decoration:const InputDecoration(labelText:'الفئة العمرية'),items:const ['براعم وناشئون','براعم','ناشئون'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setDialog(()=>age=v??age)),
        DropdownButtonFormField<String>(value:style,decoration:const InputDecoration(labelText:'أسلوب المصارعة'),items:const ['كلاهما','حرة','رومانية'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setDialog(()=>style=v??style)),
        TextField(controller:fields['conditions'],maxLines:2,decoration:const InputDecoration(labelText:'شروط التطبيق *')),
        TextField(controller:fields['cautions'],maxLines:2,decoration:const InputDecoration(labelText:'التحذيرات')),
        TextField(controller:fields['reviewer'],decoration:const InputDecoration(labelText:'اسم من أجرى التعديل *')),
        TextField(controller:fields['reason'],maxLines:2,decoration:const InputDecoration(labelText:'سبب التعديل *')),
      ]))),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,fields['title']!.text.trim().isNotEmpty && fields['rule']!.text.trim().isNotEmpty && fields['domain']!.text.trim().isNotEmpty && fields['conditions']!.text.trim().isNotEmpty && fields['reviewer']!.text.trim().isNotEmpty && fields['reason']!.text.trim().isNotEmpty),child:const Text('حفظ التعديل')),
      ],
    )));
    if(ok==true) {
      try {
        await AppDatabase.instance.reviseKnowledgeRule(
          id:item['id'] as int, title:fields['title']!.text, ruleText:fields['rule']!.text,
          domain:fields['domain']!.text, targetCapacity:fields['capacity']!.text,
          ageGroup:age,wrestlingStyle:style,applicationConditions:fields['conditions']!.text,
          cautions:fields['cautions']!.text,evidenceLevel:evidence,
          changedBy:fields['reviewer']!.text,changeReason:fields['reason']!.text,
        );
        if(mounted)setState(load);
        message('حُفظ التعديل وأُلغي الاعتماد السابق. يجب إعادة مراجعة القاعدة واعتمادها.');
      } catch(e) { message('تعذر تعديل القاعدة: $e'); }
    }
    for(final f in fields.values){f.dispose();}
  }

  Future<void> review(Map<String,Object?> item) async {
    final reviewer = TextEditingController();
    final notes = TextEditingController(text:item['review_notes']?.toString()??'');
    String next = item['review_status'] as String? ?? 'draft';
    final result = await showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('مراجعة القاعدة العلمية'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('يجب إدخال اسم المراجع لتوثيق الإجراء في سجل القاعدة.'),
        Text(item['title']?.toString()??''),
        TextField(controller:reviewer,decoration:const InputDecoration(labelText:'اسم المدرب / المراجع *')),
        DropdownButtonFormField<String>(value:next,decoration:const InputDecoration(labelText:'الحالة'),items:const [
          DropdownMenuItem(value:'draft',child:Text('مسودة')),
          DropdownMenuItem(value:'pending_review',child:Text('قيد المراجعة')),
          DropdownMenuItem(value:'approved',child:Text('اعتماد القاعدة')),
          DropdownMenuItem(value:'rejected',child:Text('رفض القاعدة')),
        ],onChanged:(v)=>setDialog(()=>next=v??next)),
        TextField(controller:notes,maxLines:3,decoration:const InputDecoration(labelText:'ملاحظات المراجعة')),
      ]),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إلغاء')),
        FilledButton(onPressed:()=> reviewer.text.trim().isNotEmpty ? Navigator.pop(ctx,next) : setDialog(() {}),child:const Text('حفظ')),
      ],
    )));
    if(result!=null) {
      try {
        await AppDatabase.instance.updateKnowledgeRuleStatus(
          item['id'] as int, reviewStatus:result,
          reviewer:reviewer.text, notes:notes.text,
        );
        if(mounted) setState(load);
        message('تم تحديث حالة القاعدة');
      } catch(e) { message('لم يتم تحديث الحالة: $e'); }
    }
    reviewer.dispose(); notes.dispose();
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('قاعدة المعرفة التدريبية')),
    floatingActionButton:FloatingActionButton.extended(onPressed:addRule,icon:const Icon(Icons.add),label:const Text('إضافة قاعدة')),
    body:Column(children:[
      Padding(padding:const EdgeInsets.all(12),child:Column(children:[
        TextField(controller:search,decoration:const InputDecoration(prefixIcon:Icon(Icons.search),labelText:'بحث في القواعد'),onChanged:(_)=>setState(load)),
        const SizedBox(height:8),
        DropdownButtonFormField<String>(value:status,decoration:const InputDecoration(labelText:'حالة القاعدة'),items:const ['الكل','draft','pending_review','approved','rejected'].map((v)=>DropdownMenuItem(value:v,child:Text(v=='الكل'?'كل الحالات':({'draft':'مسودة','pending_review':'قيد المراجعة','approved':'معتمدة','rejected':'مرفوضة'}[v]??v)))).toList(),onChanged:(v){setState((){status=v??'الكل';load();});}),
        const SizedBox(height:8),
        Row(children:[
          Expanded(child:DropdownButtonFormField<String>(value:ageGroup,isExpanded:true,decoration:const InputDecoration(labelText:'الفئة العمرية'),items:const ['كل الفئات','براعم وناشئون','براعم','ناشئون'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){setState((){ageGroup=v??'كل الفئات';load();});})),
          const SizedBox(width:8),
          Expanded(child:DropdownButtonFormField<String>(value:wrestlingStyle,decoration:const InputDecoration(labelText:'أسلوب المصارعة'),items:const ['كلاهما','حرة','رومانية'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){setState((){wrestlingStyle=v??'كلاهما';load();});})),
        ]),
      ])),
      Expanded(child:FutureBuilder<List<Map<String,Object?>>>(future:rules,builder:(ctx,snap){
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError)return Center(child:Text('تعذر تحميل القواعد: ${snap.error}'));
        final items=snap.data??[];
        if(items.isEmpty)return const Center(child:Text('لا توجد قواعد علمية مسجلة بعد'));
        return ListView.builder(
           primary:false,
           physics:const AlwaysScrollableScrollPhysics(parent:BouncingScrollPhysics()),
           keyboardDismissBehavior:ScrollViewKeyboardDismissBehavior.onDrag,
           itemCount:items.length,itemBuilder:(ctx,i){
          final item=items[i]; final state=item['review_status']?.toString()??'draft';
          return Card(child:ListTile(
            leading:const Icon(Icons.rule),
            title:Text(item['title']?.toString()??'',style:const TextStyle(fontWeight:FontWeight.bold)),
            subtitle:Text('${item['domain']} • ${item['age_group']} • ${item['source_count']} مرجع/إحالة'),
            trailing:PopupMenuButton<String>(onSelected:(value){if(value=='edit')editRule(item);else review(item);},itemBuilder:(_)=>const [
              PopupMenuItem(value:'edit',child:Text('تعديل القاعدة')),
              PopupMenuItem(value:'review',child:Text('مراجعة وتحديث الحالة')),
            ]),
            isThreeLine:true,
            onTap:()=>showRuleDetails(item),
          ));
        });
      })),
    ]),
  );
}
