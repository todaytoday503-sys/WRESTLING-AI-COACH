import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../models/athlete.dart';

class AthleteResponseScreen extends StatefulWidget {
  const AthleteResponseScreen({super.key, this.athleteId, this.programId, this.sessionId, this.initialStage = 'pre', this.plannedDurationMinutes});
  final int? athleteId;
  final int? programId;
  final int? sessionId;
  final String initialStage;
  final int? plannedDurationMinutes;
  @override
  State<AthleteResponseScreen> createState() => _AthleteResponseScreenState();
}
class _AthleteResponseScreenState extends State<AthleteResponseScreen> {
  List<Athlete> _athletes=[];
  List<Map<String,Object?>> _programs=[];
  int? _athleteId, _programId, _sessionId;
  String _stage='pre';
  int _fatigue=2, _readiness=4, _sleep=4, _mood=4, _soreness=1, _pain=0;
  double _rpe=5;
  final _actualDuration=TextEditingController(text:'90');
  final _painLocation=TextEditingController();
  final _symptoms=TextEditingController();
  final _notes=TextEditingController();
  bool _loading=true, _saving=false;
  String? _error;

  @override
  void initState(){super.initState();_athleteId=widget.athleteId;_programId=widget.programId;_sessionId=widget.sessionId;_stage=widget.initialStage;_actualDuration.text=(widget.plannedDurationMinutes??90).toString();_load();}
  @override
  void dispose(){_painLocation.dispose();_symptoms.dispose();_notes.dispose();_actualDuration.dispose();super.dispose();}
  Future<void> _load() async {
    try {
      final a=await AppDatabase.instance.getAthletes();
      final selected=a.any((x)=>x.id==_athleteId)?_athleteId:(a.isEmpty?null:a.first.id);
      if(!mounted)return;
      setState((){_athletes=a;_athleteId=selected;_loading=false;});
      await _loadProgramsForAthlete(selected);
    } catch(e) {
      if(mounted)setState((){_error=e.toString();_loading=false;});
    }
  }

  Future<void> _loadProgramsForAthlete(int? athleteId) async {
    if(athleteId==null){
      if(mounted)setState(()=>_programs=[]);
      return;
    }
    try{
      final programs=await AppDatabase.instance.getTrainingProgramsForAthlete(athleteId);
      if(!mounted||_athleteId!=athleteId)return;
      final requestedProgramId=_programId;
      final requestedProgramExists=programs.any((p)=>p['id']==requestedProgramId);
      setState((){
        _programs=programs;
        _programId=requestedProgramExists
            ?requestedProgramId:(programs.isEmpty?null:programs.first['id'] as int);
        // Preserve the unit only when its original program belongs to this athlete.
        if(!requestedProgramExists) _sessionId=null;
      });
    }catch(e){
      if(mounted)setState(()=>_error=e.toString());
    }
  }
  void _reset(){
    setState((){
      _fatigue=2;_readiness=4;_sleep=4;_mood=4;_soreness=1;_pain=0;_rpe=5;_actualDuration.text=(widget.plannedDurationMinutes??90).toString();
      _painLocation.clear();_symptoms.clear();_notes.clear();
    });
  }
  Future<void> _save() async {
    if(_athleteId==null||_sessionId==null)return;
    if(_pain>0&&_painLocation.text.trim().isEmpty){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('حدد مكان الألم أو اكتب وصفًا له')));return;
    }
    setState(()=>_saving=true);
    try{
      final actualMinutes=_stage=='post'?int.tryParse(_actualDuration.text.trim()):null;
      if(_stage=='post'&&(actualMinutes==null||actualMinutes<=0)){
        setState(()=>_saving=false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('أدخل مدة التنفيذ الفعلية بالدقائق بصورة صحيحة')));
        return;
      }
      if(_stage=='post'){
        await AppDatabase.instance.savePostSessionResponseAndLoad(
          athleteId:_athleteId!,sessionId:_sessionId!,
          fatigueLevel:_fatigue,sorenessLevel:_soreness,painScore:_pain,
          rpe:_rpe,actualDurationMinutes:actualMinutes!,
          painLocation:_painLocation.text,symptoms:_symptoms.text,
          responseNotes:_notes.text,
          loadNotes:_notes.text.trim().isEmpty?null:_notes.text.trim());
      }else{
        await AppDatabase.instance.saveAthleteResponse(
          athleteId:_athleteId!,sessionId:_sessionId!,responseStage:'pre',
          fatigueLevel:_fatigue,readinessLevel:_readiness,
          sleepQuality:_sleep,moodLevel:_mood,
          sorenessLevel:_soreness,painScore:_pain,painLocation:_painLocation.text,
          symptoms:_symptoms.text,notes:_notes.text);
      }
      if(!mounted)return;
      setState(()=>_saving=false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(_stage=='post'?'تم حفظ الاستجابة وRPE والحمل الداخلي للوحدة':'تم حفظ استجابة ما قبل الوحدة')));
      _reset();
    }catch(e){
      if(mounted){setState(()=>_saving=false);ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر الحفظ: $e')));}
    }
  }
  Widget _rating(String title,int value,ValueChanged<int> change,{String low='منخفض',String high='مرتفع'}){
    return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('$title: $value / 5',style:const TextStyle(fontWeight:FontWeight.bold)),
      Slider(value:value.toDouble(),min:1,max:5,divisions:4,label:'$value',onChanged:(v)=>change(v.round())),
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
        Text(low,style:const TextStyle(fontSize:11,color:Colors.blueGrey)),
        Text(high,style:const TextStyle(fontSize:11,color:Colors.blueGrey)),
      ]),
    ])));
  }
  @override
  Widget build(BuildContext context){
    if(_loading)return Scaffold(appBar:AppBar(title:const Text('استجابة المصارع')),body:const Center(child:CircularProgressIndicator()));
    if(_error!=null)return Scaffold(appBar:AppBar(title:const Text('استجابة المصارع')),body:Center(child:Text('تعذر تحميل البيانات: $_error')));
    return Scaffold(
      appBar:AppBar(title:const Text('استجابة المصارع والاستشفاء'),actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh))]),
      body:RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.all(14),children:[
        const Card(child:Padding(padding:EdgeInsets.all(12),child:Text('يسجل المصارع شعوره بنفسه، ويراجع المدرب البيانات. هذه المؤشرات للمراقبة وليست تشخيصًا طبيًا أو قرارًا آليًا لتغيير الحمل.'))),
        if(_athletes.isEmpty)
          const Card(child:Padding(padding:EdgeInsets.all(12),child:Text('أضف مصارعًا أولاً.')))
        else ...[
          DropdownButtonFormField<int>(value:_athleteId,isExpanded:true,decoration:const InputDecoration(labelText:'المصارع'),
            items:_athletes.map((a)=>DropdownMenuItem<int>(value:a.id,child:Text(a.name))).toList(),
            onChanged:(v){
              setState((){_athleteId=v;_programId=null;_sessionId=null;_programs=[];});
              _loadProgramsForAthlete(v);
            }),
          const SizedBox(height:10),
          if(_programs.isEmpty)
            const Card(child:Padding(padding:EdgeInsets.all(12),child:Text('هذا المصارع غير مرتبط بأي برنامج تدريبي. أضف المصارع إلى قائمة البرنامج أولاً.')))
          else ...[
          DropdownButtonFormField<int>(value:_programId,isExpanded:true,decoration:const InputDecoration(labelText:'برنامج المصارع'),
            items:_programs.map((p)=>DropdownMenuItem<int>(value:p['id'] as int,child:Text(p['name'] as String))).toList(),
            onChanged:(v){setState((){_programId=v;_sessionId=null;});}),
          if(_programId!=null)FutureBuilder<List<Map<String,Object?>>>(
            key:ValueKey(_programId),future:AppDatabase.instance.getTrainingSessions(_programId!),
            builder:(context,snap){
              if(!snap.hasData)return const LinearProgressIndicator();
              final sessions=snap.data!;
              if(sessions.isEmpty)return const Padding(padding:EdgeInsets.all(12),child:Text('لا توجد وحدات في هذا البرنامج.'));
              final selected=sessions.any((s)=>s['id']==_sessionId)?_sessionId:sessions.first['id'] as int;
              if(_sessionId!=selected)WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)setState(()=>_sessionId=selected);});
              return DropdownButtonFormField<int>(value:selected,isExpanded:true,decoration:const InputDecoration(labelText:'الوحدة المرتبطة بالقياس'),
                items:sessions.map((s){
                  final date=DateTime.tryParse(s['session_date'] as String);
                  final label=date==null?'':'${date.day}/${date.month}/${date.year} • ';
                  return DropdownMenuItem<int>(value:s['id'] as int,child:Text(label+(s['objective']?.toString()??''),overflow:TextOverflow.ellipsis));
                }).toList(),onChanged:(v)=>setState(()=>_sessionId=v));
            }),
          const SizedBox(height:14),
          SegmentedButton<String>(segments:const[
            ButtonSegment(value:'pre',label:Text('قبل الوحدة')),
            ButtonSegment(value:'post',label:Text('بعد الوحدة')),
          ],selected:{_stage},onSelectionChanged:(v)=>setState(()=>_stage=v.first)),
          const SizedBox(height:8),
          Text(_stage=='pre'?'يسجل المصارع حالته قبل بدء التدريب.':'يسجل المصارع حالته بعد انتهاء التدريب، ويُسجل المدرب RPE والمدة الفعلية هنا مرة واحدة.',style:const TextStyle(color:Colors.blueGrey)),
          _rating('التعب الحالي',_fatigue,(v)=>setState(()=>_fatigue=v),low:'قليل',high:'شديد'),
          if(_stage=='pre')...[
            _rating('الاستعداد للتدريب',_readiness,(v)=>setState(()=>_readiness=v),low:'غير مستعد',high:'مستعد جدًا'),
            _rating('جودة النوم',_sleep,(v)=>setState(()=>_sleep=v),low:'سيئة',high:'جيدة جدًا'),
            _rating('الحالة المزاجية',_mood,(v)=>setState(()=>_mood=v),low:'منخفضة',high:'جيدة جدًا'),
          ],
          if(_stage=='post')...[
            Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text('الجهد المدرك RPE: ${_rpe.toStringAsFixed(1)} / 10',style:const TextStyle(fontWeight:FontWeight.bold)),
              Slider(value:_rpe,min:0,max:10,divisions:20,label:_rpe.toStringAsFixed(1),onChanged:(v)=>setState(()=>_rpe=v)),
              TextField(controller:_actualDuration,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'مدة التنفيذ الفعلية بالدقائق'),onChanged:(_)=>setState((){})),
              const SizedBox(height:4),
              Text('الحمل الداخلي المحسوب: ${(_rpe*(int.tryParse(_actualDuration.text)??0)).toStringAsFixed(1)} AU',style:const TextStyle(fontWeight:FontWeight.w600)),
            ]))),
          ],
          _rating('الألم العضلي العام',_soreness,(v)=>setState(()=>_soreness=v),low:'لا يكاد يذكر',high:'شديد'),
          Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('شدة الألم الموضعي: $_pain / 10',style:const TextStyle(fontWeight:FontWeight.bold)),
            Slider(value:_pain.toDouble(),min:0,max:10,divisions:10,label:'$_pain',onChanged:(v)=>setState(()=>_pain=v.round())),
            TextField(controller:_painLocation,decoration:const InputDecoration(labelText:'مكان الألم (إلزامي إذا كانت الدرجة أكبر من صفر)')),
            TextField(controller:_symptoms,maxLines:2,decoration:const InputDecoration(labelText:'أعراض أخرى أو وصف الألم')),
          ]))),
          TextField(controller:_notes,maxLines:2,decoration:const InputDecoration(labelText:'ملاحظات المدرب (اختياري)')),
          const SizedBox(height:12),
          FilledButton.icon(onPressed:_saving||_sessionId==null?null:_save,icon:const Icon(Icons.save),label:Text(_saving?'جارٍ الحفظ...':'حفظ استجابة المصارع')),
          ],
          const SizedBox(height:20),
          const Text('آخر سجلات الاستجابة',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
          if(_athleteId!=null)FutureBuilder<List<Map<String,Object?>>>(
            key:ValueKey('responses-$_athleteId'),future:AppDatabase.instance.getAthleteResponses(_athleteId!),
            builder:(context,snap){
              if(!snap.hasData)return const LinearProgressIndicator();
              final rows=snap.data!;
              if(rows.isEmpty)return const Padding(padding:EdgeInsets.all(12),child:Text('لم تسجل استجابات لهذا المصارع بعد.'));
              return Column(children:rows.map((r){
                final pre=r['response_stage']=='pre';
                final date=DateTime.tryParse(r['recorded_at'] as String)?.toLocal();
                final dateText=date==null?'':'${date.day}/${date.month}';
                final pain=r['pain_score'] as int? ?? 0;
                final detail='التعب ${r['fatigue_level']}/5 • ألم عضلي ${r['soreness_level']}/5 • ألم موضعي $pain/10';
                final extra=pre?' • الاستعداد ${r['readiness_level']}/5 • النوم ${r['sleep_quality']}/5':'';
                final location=(r['pain_location']?.toString().isNotEmpty??false)?'\nمكان الألم: ${r['pain_location']}':'';
                return Card(child:ListTile(title:Text((pre?'قبل الوحدة':'بعد الوحدة')+' • '+dateText),subtitle:Text(detail+extra+location)));
              }).toList());
            }),
        ],
      ])),
    );
  }
}
