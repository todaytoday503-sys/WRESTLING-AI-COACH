import 'package:flutter/material.dart';
import '../database/app_database.dart';

class TestCatalogScreen extends StatefulWidget {
  const TestCatalogScreen({super.key});
  @override
  State<TestCatalogScreen> createState() => _TestCatalogScreenState();
}

class _TestCatalogScreenState extends State<TestCatalogScreen> {
  List<Map<String, Object?>> _tests = [];
  bool _loading = true;
  bool _showArchived = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await AppDatabase.instance.getCustomTests(includeArchived: _showArchived);
    if (!mounted) return;
    setState(() { _tests = rows; _loading = false; });
  }

  Future<void> _edit([Map<String, Object?>? row]) async {
    final name = TextEditingController(text: row?['name']?.toString() ?? '');
    final category = TextEditingController(text: row?['category']?.toString() ?? 'قدرات بدنية خاصة');
    final unit = TextEditingController(text: row?['unit']?.toString() ?? '');
    final protocol = TextEditingController(text: row?['protocol']?.toString() ?? '');
    final suitability = TextEditingController(text: row?['suitability']?.toString() ?? 'براعم وناشئون وفق ملاءمة الاختبار');
    var attempts = int.tryParse('${row?['attempts'] ?? 1}') ?? 1;
    var lower = (row?['lower_is_better'] as num?)?.toInt() == 1;
    var age = row?['age_group']?.toString() ?? 'براعم وناشئون';
    var style = row?['wrestling_style']?.toString() ?? 'كلاهما';
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(context: context, builder: (dialogContext) =>
      StatefulBuilder(builder: (context, refresh) => AlertDialog(
        title: Text(row == null ? 'إضافة اختبار جديد' : 'تعديل الاختبار'),
        content: SizedBox(width: 520, child: SingleChildScrollView(child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(controller: name, decoration: const InputDecoration(labelText: 'اسم الاختبار'), validator: (v) => v == null || v.trim().isEmpty ? 'الاسم مطلوب' : null),
          TextFormField(controller: category, decoration: const InputDecoration(labelText: 'مجال الاختبار'), validator: (v) => v == null || v.trim().isEmpty ? 'المجال مطلوب' : null),
          TextFormField(controller: unit, decoration: const InputDecoration(labelText: 'وحدة القياس'), validator: (v) => v == null || v.trim().isEmpty ? 'الوحدة مطلوبة' : null),
          DropdownButtonFormField<int>(value: attempts, decoration: const InputDecoration(labelText: 'عدد المحاولات'), items: [1,2,3].map((v)=>DropdownMenuItem(value:v,child:Text('$v'))).toList(), onChanged:(v)=>refresh(()=>attempts=v??1)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('الأقل أفضل (مثل الزمن)'), value: lower, onChanged:(v)=>refresh(()=>lower=v)),
          DropdownButtonFormField<String>(value: age, decoration: const InputDecoration(labelText: 'الفئة العمرية'), items: const ['براعم','ناشئين','براعم وناشئون'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(), onChanged:(v)=>refresh(()=>age=v??'براعم وناشئون')),
          DropdownButtonFormField<String>(value: style, decoration: const InputDecoration(labelText: 'نوع المصارعة'), items: const ['كلاهما','حرة','رومانية'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(), onChanged:(v)=>refresh(()=>style=v??'كلاهما')),
          TextFormField(controller: protocol, maxLines: 3, decoration: const InputDecoration(labelText: 'بروتوكول الأداء'), validator: (v) => v == null || v.trim().isEmpty ? 'البروتوكول مطلوب' : null),
          TextFormField(controller: suitability, maxLines: 2, decoration: const InputDecoration(labelText: 'الملاءمة والتحذيرات')),
        ])))),
        actions: [
          TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:const Text('إلغاء')),
          FilledButton(onPressed:(){
            if (!formKey.currentState!.validate()) return;
            Navigator.pop(dialogContext,true);
          },child:const Text('حفظ')),
        ],
      )));
    if (saved == true) {
      try {
        final db = AppDatabase.instance;
        final args = {
          'name':name.text,'category':category.text,'unit':unit.text,
          'lowerIsBetter':lower,'attempts':attempts,'protocol':protocol.text,
          'suitability':suitability.text,'ageGroup':age,'wrestlingStyle':style,
        };
        if (row == null) {
          await db.addCustomTest(name:args['name'] as String, category:args['category'] as String, unit:args['unit'] as String,
            lowerIsBetter:lower, attempts:attempts, protocol:protocol.text, suitability:suitability.text, ageGroup:age, wrestlingStyle:style);
        } else {
          await db.updateCustomTest(id:row['id'] as int, name:name.text, category:category.text, unit:unit.text,
            lowerIsBetter:lower, attempts:attempts, protocol:protocol.text, suitability:suitability.text, ageGroup:age, wrestlingStyle:style);
        }
        await _load();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر الحفظ: $e')));
      }
    }
    name.dispose(); category.dispose(); unit.dispose(); protocol.dispose(); suitability.dispose();
  }

  Future<void> _toggle(Map<String,Object?> row) async {
    await AppDatabase.instance.setCustomTestActive(id:row['id'] as int, active:(row['is_active'] as num).toInt()!=1);
    await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title:const Text('إدارة الاختبارات المخصصة'), actions:[
      IconButton(tooltip:'إضافة اختبار',icon:const Icon(Icons.add),onPressed:()=>_edit()),
    ]),
    body: _loading ? const Center(child:CircularProgressIndicator()) : ListView(padding:const EdgeInsets.all(16),children:[
      const Text('أضف اختباراتك الخاصة أو عدّلها وأرشفها دون حذف نتائج القياسات السابقة.',style:TextStyle(color:Colors.blueGrey)),
      SwitchListTile(title:const Text('عرض الاختبارات المؤرشفة'),value:_showArchived,onChanged:(v){setState(()=>_showArchived=v);_load();}),
      if (_tests.isEmpty) const Padding(padding:EdgeInsets.all(24),child:Text('لا توجد اختبارات مخصصة حتى الآن.',textAlign:TextAlign.center)),
      ..._tests.map((row)=>Card(child:ListTile(
        title:Text(row['name'].toString()),
        subtitle:Text('${row['category']} • ${row['unit']} • ${row['age_group']} • ${row['wrestling_style']}\n${row['protocol']}'),
        isThreeLine:true,
        trailing:PopupMenuButton<String>(onSelected:(v){if(v=='edit')_edit(row);if(v=='toggle')_toggle(row);},itemBuilder:(_)=>[
          const PopupMenuItem(value:'edit',child:Text('تعديل')),
          PopupMenuItem(value:'toggle',child:Text((row['is_active'] as num).toInt()==1?'أرشفة':'إعادة تفعيل')),
        ]),
      ))),
      const SizedBox(height:12),
      const Text('ملاحظة: إضافة الاختبار لا تثبت صدقه أو ثباته ولا تجعله معيارًا مرجعيًا. وثّق بروتوكوله وتحقق من ملاءمته قبل تفسير نتائجه.',style:TextStyle(color:Colors.deepOrange)),
    ]),
  );
}
