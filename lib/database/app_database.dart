import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/athlete.dart';
class AppDatabase {
 AppDatabase._(); static final AppDatabase instance=AppDatabase._(); Database? _database;
 Future<Database> get database async {
  if(_database!=null)return _database!; final p=join(await getDatabasesPath(),'wrestling_ai_coach.db');
  _database=await openDatabase(p,version:2,onCreate:(db,v)async{
   await db.execute('CREATE TABLE teams(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL UNIQUE,season TEXT,created_at TEXT NOT NULL)');
   await db.execute("CREATE TABLE athletes(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL,birth_date TEXT,height_cm REAL,biological_maturity TEXT,notes TEXT,created_at TEXT NOT NULL,team_id INTEGER,wrestling_style TEXT NOT NULL DEFAULT 'حرة')");
   await db.execute('CREATE TABLE weight_records(id INTEGER PRIMARY KEY AUTOINCREMENT,athlete_id INTEGER NOT NULL,weight_kg REAL NOT NULL,measured_at TEXT NOT NULL,notes TEXT,FOREIGN KEY(athlete_id) REFERENCES athletes(id) ON DELETE CASCADE)');
   await db.execute('CREATE TABLE test_records(id INTEGER PRIMARY KEY AUTOINCREMENT,athlete_id INTEGER NOT NULL,test_name TEXT NOT NULL,values_json TEXT NOT NULL,result_value REAL,unit TEXT,recorded_at TEXT NOT NULL,notes TEXT,FOREIGN KEY(athlete_id) REFERENCES athletes(id) ON DELETE CASCADE)');
  },onUpgrade:(db,o,n)async{if(o<2){await db.execute('CREATE TABLE teams(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL UNIQUE,season TEXT,created_at TEXT NOT NULL)');await db.execute('ALTER TABLE athletes ADD COLUMN team_id INTEGER');await db.execute("ALTER TABLE athletes ADD COLUMN wrestling_style TEXT NOT NULL DEFAULT 'حرة'");}});
  await _database!.execute('PRAGMA foreign_keys=ON');return _database!;
 }
 Future<int> addAthlete(Athlete a)async=>(await database).insert('athletes',a.toMap());
 Future<List<Athlete>> getAthletes()async{final r=await(await database).rawQuery('SELECT athletes.*,teams.name AS team_name FROM athletes LEFT JOIN teams ON teams.id=athletes.team_id ORDER BY athletes.name COLLATE NOCASE');return r.map(Athlete.fromMap).toList();}
 Future<int> addTeam(String name,{String? season})async=>(await database).insert('teams',{'name':name.trim(),'season':season,'created_at':DateTime.now().toIso8601String()});
 Future<List<Map<String,Object?>>> getTeams()async=>(await database).query('teams',orderBy:'name');
 Future<int> addWeight({required int athleteId,required double weightKg,required String measuredAt,String? notes})async=>(await database).insert('weight_records',{'athlete_id':athleteId,'weight_kg':weightKg,'measured_at':measuredAt,'notes':notes});
 Future<List<Map<String,Object?>>> getWeights(int id)async=>(await database).query('weight_records',where:'athlete_id=?',whereArgs:[id],orderBy:'measured_at DESC');
 Future<int> addTestRecord({required int athleteId,required String testName,required String valuesJson,required double? resultValue,required String unit,required String recordedAt,String? notes})async=>(await database).insert('test_records',{'athlete_id':athleteId,'test_name':testName,'values_json':valuesJson,'result_value':resultValue,'unit':unit,'recorded_at':recordedAt,'notes':notes});
 Future<List<Map<String,Object?>>> getTests(int id)async=>(await database).query('test_records',where:'athlete_id=?',whereArgs:[id],orderBy:'recorded_at DESC');
}