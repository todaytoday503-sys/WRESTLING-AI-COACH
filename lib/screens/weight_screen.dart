import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../models/athlete.dart';
class WeightScreen extends StatefulWidget {final Athlete athlete;const WeightScreen({super.key,required this.athlete});@override State<WeightScreen> createState()=>_WeightScreenState();}
class _WeightScreenState extends State<WeightScreen>{
 late Future<List<Map<String,Object?>>> records;final weight=TextEditingController();final notes=TextEditingController();DateTime date=DateTime.now();
 @override void initState(){super.initState();load();}void load()=>records=AppDatabase.instance.getWeights(widget.athlete.id!);
 Future<void> save()async{final v=double.tryParse(weight.text.trim().replaceAll(',','.'));if(v==null||v<=0){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('أدخل وزنًا صحيحًا')));return;}await AppDatabase.instance.addWeight(athleteId:widget.athlete.id!,weightKg:v,measuredAt:date.toIso8601String(),notes:notes.text.trim().isEmpty?null:notes.text.trim());weight.clear();notes.clear();if(mounted)setState(load);}
 @override void dispose(){weight.dispose();notes.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text('سجل وزن '+widget.athlete.name)),body:ListView(padding:const EdgeInsets.all(16),children:[
 TextField(controller:weight,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'الوزن بالكيلوجرام')),
 OutlinedButton(onPressed:()async{final d=await showDatePicker(context:context,initialDate:date,firstDate:DateTime(2000),lastDate:DateTime.now());if(d!=null)setState(()=>date=d);},child:Text('تاريخ القياس: '+date.day.toString()+'/'+date.month.toString()+'/'+date.year.toString())),
 TextField(controller:notes,decoration:const InputDecoration(labelText:'ملاحظات')),FilledButton(onPressed:save,child:const Text('حفظ قياس الوزن')),const Divider(height:30),const Text('السجل التاريخي للوزن',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
 FutureBuilder(future:records,builder:(c,s){if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Text('لا توجد قياسات مسجلة');return Column(children:s.data!.map((r){final d=DateTime.parse(r['measured_at'] as String).toLocal();return Card(child:ListTile(title:Text(r['weight_kg'].toString()+' كجم'),subtitle:Text(d.day.toString()+'/'+d.month.toString()+'/'+d.year.toString())));}).toList());})
 ]));
}