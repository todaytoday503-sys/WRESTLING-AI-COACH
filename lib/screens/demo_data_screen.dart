import 'package:flutter/material.dart';
import '../database/app_database.dart';

class DemoDataScreen extends StatefulWidget {
  const DemoDataScreen({super.key});
  @override
  State<DemoDataScreen> createState() => _DemoDataScreenState();
}
class _DemoDataScreenState extends State<DemoDataScreen> {
  late Future<Map<String,Object?>> _summary;
  bool _working=false;
  @override
  void initState(){super.initState();_reload();}
  void _reload(){_summary=AppDatabase.instance.getDemoDatasetSummary();}
  Future<void> _refresh() async {setState(_reload);await _summary;}
  Future<void> _delete() async {
    final ok=await showDialog<bool>(context:context,builder:(context)=>AlertDialog(
      title:const Text('حذف النموذج التجريبي'),
      content:const Text('سيتم حذف الفريق التجريبي والمصارعين العشرة وسجلات الوزن والاختبارات المرتبطة بهم فقط. لن تُحذف بياناتك الحقيقية أو المراجع أو مكتبة التمرينات.'),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('إلغاء')),
        FilledButton(style:FilledButton.styleFrom(backgroundColor:Colors.red),onPressed:()=>Navigator.pop(context,true),child:const Text('حذف النموذج')),
      ],
    ));
    if(ok!=true)return;
    setState(()=>_working=true);
    try{await AppDatabase.instance.deleteDemoDataset();if(!mounted)return;setState(_reload);ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم حذف بيانات النموذج التجريبي فقط')));}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر حذف النموذج: $e')));}
    finally{if(mounted)setState(()=>_working=false);}
  }
  Future<void> _recreate() async {
    setState(()=>_working=true);
    try{await AppDatabase.instance.ensureDemoDataset();if(!mounted)return;setState(_reload);ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('النموذج التجريبي جاهز')));}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر تجهيز النموذج: $e')));}
    finally{if(mounted)setState(()=>_working=false);}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('النموذج التجريبي')),
    body:FutureBuilder<Map<String,Object?>>(future:_summary,builder:(context,snapshot){
      if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(snapshot.hasError)return Center(child:Text('تعذر تحميل البيانات: '+snapshot.error.toString()));
      final data=snapshot.data??const <String,Object?>{};
      final exists=data['exists']==true;
      final athletes=(data['athlete_count'] as int?)??0;
      final tests=(data['test_count'] as int?)??0;
      final weights=(data['weight_count'] as int?)??0;
      return ListView(padding:const EdgeInsets.all(16),children:[
        Card(color:Theme.of(context).colorScheme.surfaceContainerHighest,child:const Padding(
          padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(children:[Icon(Icons.science_outlined),SizedBox(width:8),Expanded(child:Text('بيانات افتراضية للتجربة فقط',style:TextStyle(fontWeight:FontWeight.bold,fontSize:17)))]),
            SizedBox(height:8),
            Text('هذه السجلات ليست للاعبين حقيقيين، ولا تمثل معايير مرجعية أو نتائج بحثية. لا تستخدمها لتصنيف مستوى لاعب أو لاتخاذ قرار تدريبي.'),
          ]),
        )),
        const SizedBox(height:12),
        Card(child:Column(children:[
          ListTile(leading:const Icon(Icons.groups),title:Text((data['team_name'] as String?)??AppDatabase.demoTeamName),subtitle:Text(exists?'النموذج مُضاف إلى قاعدة البيانات':'النموذج غير موجود حاليًا'),trailing:Icon(exists?Icons.check_circle:Icons.info_outline,color:exists?Colors.green:null)),
          const Divider(height:1),
          ListTile(leading:const Icon(Icons.people_alt_outlined),title:const Text('المصارعون التجريبيون'),trailing:Text('$athletes / 10',style:const TextStyle(fontWeight:FontWeight.bold))),
          ListTile(leading:const Icon(Icons.fact_check_outlined),title:const Text('سجلات الاختبارات البدنية والمهارية'),trailing:Text('$tests',style:const TextStyle(fontWeight:FontWeight.bold))),
          ListTile(leading:const Icon(Icons.monitor_weight_outlined),title:const Text('سجلات الوزن'),trailing:Text('$weights',style:const TextStyle(fontWeight:FontWeight.bold))),
        ])),
        const SizedBox(height:12),
        const Text('يتضمن النموذج البراعم والناشئين، والمصارعة الحرة والرومانية، وثلاث فترات قياس تجريبية لعرض سجل النتائج ومقارنة القياسات داخل التطبيق.'),
        const SizedBox(height:18),
        if(!exists)FilledButton.icon(onPressed:_working?null:_recreate,icon:const Icon(Icons.add_circle_outline),label:const Text('إنشاء النموذج التجريبي'))
        else OutlinedButton.icon(onPressed:_working?null:_delete,icon:const Icon(Icons.delete_outline),label:const Text('حذف النموذج التجريبي فقط')),
        if(_working)const Padding(padding:EdgeInsets.all(12),child:Center(child:CircularProgressIndicator())),
        const SizedBox(height:8),
        TextButton.icon(onPressed:_working?null:_refresh,icon:const Icon(Icons.refresh),label:const Text('تحديث البيانات المعروضة')),
      ]);
    }),
  );
}
