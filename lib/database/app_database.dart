import 'dart:convert';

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
      version: 3,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createCurrentTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Upgrade safely from earlier app versions without assuming that
        // every table from an intermediate build was already created.
        await _ensureAthleteColumns(db);
        await _createCurrentTables(db);
      },
    );

    return _database!;
  }

  Future<void> _createCurrentTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS teams(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        season TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS athletes(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        birth_date TEXT,
        height_cm REAL,
        biological_maturity TEXT,
        notes TEXT,
        created_at TEXT NOT NULL,
        team_id INTEGER,
        wrestling_style TEXT NOT NULL DEFAULT 'حرة'
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS weight_records(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        athlete_id INTEGER NOT NULL,
        weight_kg REAL NOT NULL,
        measured_at TEXT NOT NULL,
        notes TEXT,
        FOREIGN KEY(athlete_id) REFERENCES athletes(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS test_records(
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
  }

  Future<void> _ensureAthleteColumns(DatabaseExecutor db) async {
    final tables = await db.rawQuery('PRAGMA table_info(athletes)');
    if (tables.isEmpty) return;

    final columns = tables.map((row) => row['name'] as String).toSet();
    if (!columns.contains('team_id')) {
      await db.execute('ALTER TABLE athletes ADD COLUMN team_id INTEGER');
    }
    if (!columns.contains('wrestling_style')) {
      await db.execute(
        "ALTER TABLE athletes ADD COLUMN wrestling_style TEXT NOT NULL DEFAULT 'حرة'",
      );
    }
  }


  Future<String> exportBackupJson() async {
    final db = await database;
    final teams = await db.query('teams', orderBy: 'id');
    final athletes = await db.query('athletes', orderBy: 'id');
    final weights = await db.query('weight_records', orderBy: 'id');
    final tests = await db.query('test_records', orderBy: 'id');
    return jsonEncode({
      'format': 'WRESTLING_AI_COACH_BACKUP',
      'version': 1,
      'created_at': DateTime.now().toIso8601String(),
      'teams': teams,
      'athletes': athletes,
      'weight_records': weights,
      'test_records': tests,
    });
  }

  Future<void> importBackupJson(String source) async {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != 'WRESTLING_AI_COACH_BACKUP' ||
        decoded['version'] != 1) {
      throw const FormatException('ملف النسخة الاحتياطية غير معروف أو غير مدعوم');
    }

    List<Map<String, Object?>> rows(String key) {
      final value = decoded[key];
      if (value is! List) throw FormatException('بيانات $key غير صالحة');
      return value.map((item) {
        if (item is! Map) throw FormatException('سجل غير صالح داخل $key');
        return Map<String, Object?>.from(item);
      }).toList();
    }

    final teams = rows('teams');
    final athletes = rows('athletes');
    final weights = rows('weight_records');
    final tests = rows('test_records');

    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('test_records');
      await txn.delete('weight_records');
      await txn.delete('athletes');
      await txn.delete('teams');

      for (final row in teams) {
        await txn.insert('teams', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in athletes) {
        await txn.insert('athletes', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in weights) {
        await txn.insert('weight_records', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in tests) {
        await txn.insert('test_records', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<int> addAthlete(Athlete athlete) async {
    return (await database).insert('athletes', athlete.toMap());
  }

  Future<int> updateAthlete(Athlete athlete) async {
    return (await database).update('athletes', athlete.toMap()..remove('id')..remove('created_at'), where: 'id = ?', whereArgs: [athlete.id]);
  }

  /// Deletes the athlete and all linked historical measurements and test records.
  Future<int> deleteAthlete(int athleteId) async {
    final db = await database;
    return db.transaction((txn) async {
      await txn.delete('weight_records', where: 'athlete_id = ?', whereArgs: [athleteId]);
      await txn.delete('test_records', where: 'athlete_id = ?', whereArgs: [athleteId]);
      return txn.delete('athletes', where: 'id = ?', whereArgs: [athleteId]);
    });
  }

  Future<List<Athlete>> getAthletes() async {
    final rows = await (await database).rawQuery('''
      SELECT athletes.*, teams.name AS team_name
      FROM athletes
      LEFT JOIN teams ON teams.id = athletes.team_id
      ORDER BY athletes.name COLLATE NOCASE
    ''');
    return rows.map(Athlete.fromMap).toList();
  }

  Future<int> addTeam(String name, {String? season}) async {
    return (await database).insert('teams', {
      'name': name.trim(),
      'season': season,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<int> updateTeam(int id, String name, {String? season}) async {
    return (await database).update('teams', {'name': name.trim(), 'season': season}, where: 'id = ?', whereArgs: [id]);
  }

  Future<bool> deleteTeam(int id) async {
    final db = await database;
    return db.transaction((txn) async {
      final linked = await txn.query('athletes', columns: ['id'], where: 'team_id = ?', whereArgs: [id], limit: 1);
      if (linked.isNotEmpty) return false;
      await txn.delete('teams', where: 'id = ?', whereArgs: [id]);
      return true;
    });
  }

  Future<List<Map<String, Object?>>> getTeams() async {
    return (await database).query('teams', orderBy: 'name');
  }

  Future<int> addWeight({
    required int athleteId,
    required double weightKg,
    required String measuredAt,
    String? notes,
  }) async {
    return (await database).insert('weight_records', {
      'athlete_id': athleteId,
      'weight_kg': weightKg,
      'measured_at': measuredAt,
      'notes': notes,
    });
  }

  Future<List<Map<String, Object?>>> getWeights(int athleteId) async {
    return (await database).query(
      'weight_records',
      where: 'athlete_id = ?',
      whereArgs: [athleteId],
      orderBy: 'measured_at DESC',
    );
  }

  Future<int> addTestRecord({
    required int athleteId,
    required String testName,
    required String valuesJson,
    required double? resultValue,
    required String unit,
    required String recordedAt,
    String? notes,
  }) async {
    return (await database).insert('test_records', {
      'athlete_id': athleteId,
      'test_name': testName,
      'values_json': valuesJson,
      'result_value': resultValue,
      'unit': unit,
      'recorded_at': recordedAt,
      'notes': notes,
    });
  }

  Future<List<Map<String, Object?>>> getTests(int athleteId) async {
    return (await database).query(
      'test_records',
      where: 'athlete_id = ?',
      whereArgs: [athleteId],
      orderBy: 'recorded_at DESC',
    );
  }
}
