import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/athlete.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final dbPath = join(await getDatabasesPath(), 'wrestling_ai_coach.db');
    _database = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE athletes(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            birth_date TEXT,
            height_cm REAL,
            biological_maturity TEXT,
            notes TEXT,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE weight_records(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            athlete_id INTEGER NOT NULL,
            weight_kg REAL NOT NULL,
            measured_at TEXT NOT NULL,
            notes TEXT,
            FOREIGN KEY(athlete_id) REFERENCES athletes(id) ON DELETE CASCADE
          )
        ''');
        await db.execute('''
          CREATE TABLE test_records(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            athlete_id INTEGER NOT NULL,
            test_name TEXT NOT NULL,
            values_json TEXT NOT NULL,
            result_value REAL,
            unit TEXT,
            recorded_at TEXT NOT NULL,
            notes TEXT,
            FOREIGN KEY(athlete_id) REFERENCES athletes(id) ON DELETE CASCADE
          )
        ''');
      },
    );
    return _database!;
  }

  Future<int> addAthlete(Athlete athlete) async =>
      (await database).insert('athletes', athlete.toMap());

  Future<List<Athlete>> getAthletes() async {
    final rows = await (await database).query('athletes', orderBy: 'name COLLATE NOCASE');
    return rows.map(Athlete.fromMap).toList();
  }

  Future<int> addWeight({
    required int athleteId,
    required double weightKg,
    required String measuredAt,
    String? notes,
  }) async => (await database).insert('weight_records', {
    'athlete_id': athleteId,
    'weight_kg': weightKg,
    'measured_at': measuredAt,
    'notes': notes,
  });

  Future<List<Map<String, Object?>>> getWeights(int athleteId) async =>
      (await database).query('weight_records',
        where: 'athlete_id = ?', whereArgs: [athleteId], orderBy: 'measured_at DESC');

  Future<int> addTestRecord({
    required int athleteId,
    required String testName,
    required String valuesJson,
    required double? resultValue,
    required String unit,
    required String recordedAt,
    String? notes,
  }) async => (await database).insert('test_records', {
    'athlete_id': athleteId,
    'test_name': testName,
    'values_json': valuesJson,
    'result_value': resultValue,
    'unit': unit,
    'recorded_at': recordedAt,
    'notes': notes,
  });
}
