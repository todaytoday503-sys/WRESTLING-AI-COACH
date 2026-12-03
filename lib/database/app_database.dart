import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/athlete.dart';
import '../services/training_compatibility_engine.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    final dbPath = join(await getDatabasesPath(), 'wrestling_ai_coach.db');
    _database = await openDatabase(
      dbPath,
      version: 29,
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
        await _ensureExerciseColumns(db);
        await _createCurrentTables(db);
        await _ensureSessionReviewColumns(db);
        await _ensureProgramReviewColumns(db);
        await _ensureSessionTimingColumns(db);
        await _ensureReferenceFileColumns(db);
        await _ensureApprovalSnapshotColumns(db);
        await _ensureApprovalHistoryTable(db);
      },
    );

    // Seed the isolated sample roster once; the registry prevents duplicates.
    await ensureTrainingCapacityDefaults();
    await ensureDemoDataset();
    await ensureReferenceCatalogEntries();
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
      CREATE TABLE IF NOT EXISTS demo_seed_registry(
        seed_key TEXT NOT NULL, entity_type TEXT NOT NULL,
        entity_id INTEGER NOT NULL, created_at TEXT NOT NULL,
        PRIMARY KEY(seed_key, entity_type, entity_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS athletes(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        birth_date TEXT,
        height_cm REAL,
        training_experience_years REAL,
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
      CREATE TABLE IF NOT EXISTS training_programs(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        season TEXT,
        start_date TEXT NOT NULL,
        end_date TEXT,
        objective TEXT,
        status TEXT NOT NULL DEFAULT 'نشط',
        review_status TEXT NOT NULL DEFAULT 'draft',
        approved_by TEXT,
        approved_at TEXT,
        review_notes TEXT,
        approved_content_snapshot TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS training_program_reviews(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        program_id INTEGER NOT NULL,
        action TEXT NOT NULL CHECK(action IN ('submitted','approved','rejected','approval_revoked')),
        coach_name TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY(program_id) REFERENCES training_programs(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS training_program_athletes(
        program_id INTEGER NOT NULL,
        athlete_id INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        PRIMARY KEY(program_id, athlete_id),
        FOREIGN KEY(program_id) REFERENCES training_programs(id) ON DELETE CASCADE,
        FOREIGN KEY(athlete_id) REFERENCES athletes(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS program_athlete_objectives(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        program_id INTEGER NOT NULL,
        athlete_id INTEGER NOT NULL,
        capacity_name TEXT NOT NULL,
        selection_source TEXT NOT NULL DEFAULT 'coach',
        selection_reason TEXT,
        created_at TEXT NOT NULL,
        UNIQUE(program_id, athlete_id, capacity_name),
        FOREIGN KEY(program_id, athlete_id)
          REFERENCES training_program_athletes(program_id, athlete_id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_program_athlete_objectives
      ON program_athlete_objectives(program_id, athlete_id)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS training_sessions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        program_id INTEGER NOT NULL,
        session_date TEXT NOT NULL,
        phase TEXT NOT NULL,
        objective TEXT NOT NULL,
        duration_minutes INTEGER NOT NULL,
        intensity TEXT NOT NULL,
        warmup TEXT,
        main_content TEXT NOT NULL,
        cooldown TEXT,
        warmup_minutes INTEGER,
        main_minutes INTEGER,
        cooldown_minutes INTEGER,
        notes TEXT,
        actual_rpe REAL,
        completed INTEGER NOT NULL DEFAULT 0,
        review_status TEXT NOT NULL DEFAULT 'draft',
        approved_by TEXT,
        approved_at TEXT,
        review_notes TEXT,
        approved_content_snapshot TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY(program_id) REFERENCES training_programs(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS training_session_reviews(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER NOT NULL,
        action TEXT NOT NULL CHECK(action IN ('submitted','approved','rejected','approval_revoked')),
        coach_name TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY(session_id) REFERENCES training_sessions(id) ON DELETE CASCADE
      )
    ''');

    await _ensureApprovalHistoryTable(db);

    await db.execute('''
      CREATE TABLE IF NOT EXISTS training_methodology_templates(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        template_type TEXT NOT NULL CHECK(template_type IN ('program','unit','time_distribution')),
        title TEXT NOT NULL,
        content_json TEXT NOT NULL,
        source_notes TEXT,
        status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','approved','archived')),
        version_number INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        approved_at TEXT,
        approved_by TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS training_load_records(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER NOT NULL,
        athlete_id INTEGER NOT NULL,
        rpe REAL NOT NULL CHECK(rpe >= 0 AND rpe <= 10),
        actual_duration_minutes INTEGER NOT NULL CHECK(actual_duration_minutes > 0),
        session_load REAL NOT NULL,
        notes TEXT,
        recorded_at TEXT NOT NULL,
        UNIQUE(session_id, athlete_id),
        FOREIGN KEY(session_id) REFERENCES training_sessions(id) ON DELETE CASCADE,
        FOREIGN KEY(athlete_id) REFERENCES athletes(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS athlete_response_records(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        athlete_id INTEGER NOT NULL,
        session_id INTEGER NOT NULL,
        response_stage TEXT NOT NULL CHECK(response_stage IN ('pre','post')),
        fatigue_level INTEGER NOT NULL CHECK(fatigue_level BETWEEN 1 AND 5),
        readiness_level INTEGER,
        sleep_quality INTEGER,
        mood_level INTEGER,
        soreness_level INTEGER NOT NULL CHECK(soreness_level BETWEEN 1 AND 5),
        pain_score INTEGER NOT NULL CHECK(pain_score BETWEEN 0 AND 10),
        pain_location TEXT,
        symptoms TEXT,
        notes TEXT,
        recorded_at TEXT NOT NULL,
        UNIQUE(athlete_id, session_id, response_stage),
        FOREIGN KEY(athlete_id) REFERENCES athletes(id) ON DELETE CASCADE,
        FOREIGN KEY(session_id) REFERENCES training_sessions(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS exercise_library(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exercise_name TEXT NOT NULL,
        category TEXT NOT NULL,
        description TEXT,
        execution_steps TEXT,
        target_capacities TEXT,
        age_group TEXT NOT NULL DEFAULT 'براعم وناشئون',
        wrestling_style TEXT NOT NULL DEFAULT 'كلاهما',
        equipment TEXT,
        dosage_notes TEXT,
        safety_notes TEXT,
        source_title TEXT,
        source_author TEXT,
        source_year INTEGER,
        source_page TEXT,
        source_url TEXT,
        review_status TEXT NOT NULL DEFAULT 'needs_review',
        coach_notes TEXT,
        wrestling_situation TEXT,
        technical_focus TEXT,
        common_errors TEXT,
        progression TEXT,
        regression TEXT,
        contraindications TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS exercise_review_history(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exercise_id INTEGER NOT NULL,
        reviewer_name TEXT NOT NULL,
        previous_status TEXT NOT NULL,
        new_status TEXT NOT NULL,
        reviewed_at TEXT NOT NULL,
        source_title TEXT,
        source_author TEXT,
        source_year INTEGER,
        source_page TEXT,
        coach_notes TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_exercise_review_history
      ON exercise_review_history(exercise_id, reviewed_at DESC, id DESC)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS session_exercises(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER NOT NULL,
        exercise_id INTEGER NOT NULL,
        order_index INTEGER NOT NULL DEFAULT 0,
        objective_link TEXT,
        sets INTEGER,
        reps TEXT,
        work_seconds INTEGER,
        rest_seconds INTEGER,
        intensity TEXT,
        coach_notes TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY(session_id) REFERENCES training_sessions(id) ON DELETE CASCADE,
        FOREIGN KEY(exercise_id) REFERENCES exercise_library(id) ON DELETE RESTRICT,
        UNIQUE(session_id, exercise_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS session_exercise_athlete_assignments(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_exercise_id INTEGER NOT NULL,
        session_id INTEGER NOT NULL,
        program_id INTEGER NOT NULL,
        athlete_id INTEGER NOT NULL,
        objective_name TEXT NOT NULL,
        assignment_source TEXT NOT NULL DEFAULT 'coach',
        coach_notes TEXT,
        created_at TEXT NOT NULL,
        UNIQUE(session_exercise_id, athlete_id),
        FOREIGN KEY(session_exercise_id) REFERENCES session_exercises(id) ON DELETE CASCADE,
        FOREIGN KEY(session_id) REFERENCES training_sessions(id) ON DELETE CASCADE,
        FOREIGN KEY(program_id, athlete_id)
          REFERENCES training_program_athletes(program_id, athlete_id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_session_exercise_athlete_assignments
      ON session_exercise_athlete_assignments(session_id, athlete_id)
    ''');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS trg_session_exercise_athlete_assignment_insert
      BEFORE INSERT ON session_exercise_athlete_assignments
      WHEN NOT EXISTS(
        SELECT 1
        FROM session_exercises se
        JOIN training_sessions s ON s.id = se.session_id
        WHERE se.id = NEW.session_exercise_id
          AND se.session_id = NEW.session_id
          AND s.program_id = NEW.program_id
      )
      BEGIN
        SELECT RAISE(ABORT, 'تعارض الوحدة أو البرنامج المرتبط بالتدريب الفردي');
      END
    ''');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS trg_session_exercise_athlete_assignment_update
      BEFORE UPDATE ON session_exercise_athlete_assignments
      WHEN NOT EXISTS(
        SELECT 1
        FROM session_exercises se
        JOIN training_sessions s ON s.id = se.session_id
        WHERE se.id = NEW.session_exercise_id
          AND se.session_id = NEW.session_id
          AND s.program_id = NEW.program_id
      )
      BEGIN
        SELECT RAISE(ABORT, 'تعارض الوحدة أو البرنامج المرتبط بالتدريب الفردي');
      END
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS scientific_references(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        authors TEXT NOT NULL,
        publication_year INTEGER,
        publisher TEXT,
        reference_type TEXT NOT NULL,
        topic TEXT NOT NULL,
        age_scope TEXT,
        wrestling_relevance TEXT,
        page_range TEXT,
        doi TEXT,
        source_url TEXT,
        quality_notes TEXT,
        file_path TEXT,
        file_name TEXT,
        file_size INTEGER,
        processing_status TEXT NOT NULL DEFAULT 'metadata_only',
        extracted_character_count INTEGER NOT NULL DEFAULT 0,
        review_status TEXT NOT NULL DEFAULT 'pending_review'
          CHECK(review_status IN ('pending_review','source_verified','approved','rejected')),
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS scientific_reference_pages(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        reference_id INTEGER NOT NULL,
        page_number INTEGER NOT NULL,
        page_text TEXT NOT NULL,
        FOREIGN KEY(reference_id) REFERENCES scientific_references(id) ON DELETE CASCADE,
        UNIQUE(reference_id, page_number)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS knowledge_rules(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        rule_text TEXT NOT NULL,
        domain TEXT NOT NULL,
        target_capacity TEXT,
        age_group TEXT NOT NULL DEFAULT 'براعم وناشئون',
        wrestling_style TEXT NOT NULL DEFAULT 'كلاهما',
        application_conditions TEXT,
        cautions TEXT,
        evidence_level TEXT NOT NULL DEFAULT 'غير محدد',
        review_status TEXT NOT NULL DEFAULT 'draft'
          CHECK(review_status IN ('draft','pending_review','approved','rejected')),
        review_notes TEXT,
        approved_by TEXT,
        approved_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS exercise_knowledge_links(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exercise_id INTEGER NOT NULL,
        rule_id INTEGER NOT NULL,
        coach_note TEXT,
        created_at TEXT NOT NULL,
        UNIQUE(exercise_id, rule_id),
        FOREIGN KEY(exercise_id) REFERENCES exercise_library(id) ON DELETE CASCADE,
        FOREIGN KEY(rule_id) REFERENCES knowledge_rules(id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS knowledge_rule_sources(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        rule_id INTEGER NOT NULL,
        reference_id INTEGER NOT NULL,
        source_page TEXT NOT NULL,
        evidence_note TEXT,
        FOREIGN KEY(rule_id) REFERENCES knowledge_rules(id) ON DELETE CASCADE,
        FOREIGN KEY(reference_id) REFERENCES scientific_references(id) ON DELETE RESTRICT,
        UNIQUE(rule_id, reference_id, source_page)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS knowledge_rule_reviews(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        rule_id INTEGER NOT NULL,
        action TEXT NOT NULL CHECK(action IN ('draft','pending_review','approved','rejected')),
        reviewer TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY(rule_id) REFERENCES knowledge_rules(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS knowledge_rule_versions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        rule_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        rule_text TEXT NOT NULL,
        domain TEXT NOT NULL,
        target_capacity TEXT,
        age_group TEXT NOT NULL,
        wrestling_style TEXT NOT NULL,
        application_conditions TEXT,
        cautions TEXT,
        evidence_level TEXT NOT NULL,
        previous_review_status TEXT NOT NULL,
        previous_approved_by TEXT,
        previous_approved_at TEXT,
        changed_by TEXT NOT NULL,
        change_reason TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY(rule_id) REFERENCES knowledge_rules(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS knowledge_rule_change_log(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        rule_id INTEGER NOT NULL,
        action TEXT NOT NULL,
        changed_by TEXT NOT NULL,
        change_reason TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY(rule_id) REFERENCES knowledge_rules(id) ON DELETE CASCADE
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

    await db.execute('''
      CREATE TABLE IF NOT EXISTS training_capacity_catalog(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        code TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        domain TEXT NOT NULL CHECK(domain IN ('physical','skill','tactical','motor')),
        description TEXT,
        measurement_method TEXT,
        age_group TEXT NOT NULL DEFAULT 'براعم وناشئون',
        wrestling_style TEXT NOT NULL DEFAULT 'كلاهما',
        is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1)),
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS training_capacity_change_log(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        capacity_id INTEGER NOT NULL,
        action TEXT NOT NULL,
        changed_by TEXT NOT NULL,
        change_reason TEXT NOT NULL,
        old_data_json TEXT,
        new_data_json TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY(capacity_id) REFERENCES training_capacity_catalog(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_capacity_catalog_domain_active
      ON training_capacity_catalog(domain, is_active, sort_order, name)
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS custom_test_catalog(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        unit TEXT NOT NULL,
        lower_is_better INTEGER NOT NULL DEFAULT 0,
        attempts INTEGER NOT NULL DEFAULT 1,
        protocol TEXT NOT NULL,
        suitability TEXT NOT NULL,
        age_group TEXT NOT NULL DEFAULT 'براعم وناشئون',
        wrestling_style TEXT NOT NULL DEFAULT 'كلاهما',
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS test_capacity_mappings(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        test_name TEXT NOT NULL,
        capacity_id INTEGER NOT NULL,
        measurement_unit TEXT NOT NULL,
        lower_is_better INTEGER NOT NULL DEFAULT 0,
        age_group TEXT NOT NULL DEFAULT 'براعم وناشئون',
        wrestling_style TEXT NOT NULL DEFAULT 'كلاهما',
        interpretation_method TEXT NOT NULL DEFAULT 'descriptive'
          CHECK(interpretation_method IN ('normative','within_athlete','descriptive')),
        mapping_rationale TEXT NOT NULL,
        source_reference_id INTEGER,
        source_page TEXT,
        evidence_note TEXT,
        review_status TEXT NOT NULL DEFAULT 'draft'
          CHECK(review_status IN ('draft','pending_review','approved','rejected')),
        reviewer_name TEXT,
        reviewed_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY(capacity_id) REFERENCES training_capacity_catalog(id) ON DELETE RESTRICT,
        FOREIGN KEY(source_reference_id) REFERENCES scientific_references(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_test_capacity_mapping_test ON test_capacity_mappings(test_name, age_group, wrestling_style, review_status)');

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
    if (!columns.contains('training_experience_years')) {
      await db.execute(
        'ALTER TABLE athletes ADD COLUMN training_experience_years REAL',
      );
    }
  }

  
  Future<void> _ensureExerciseColumns(DatabaseExecutor db) async {
    final tables = await db.rawQuery('PRAGMA table_info(exercise_library)');
    if (tables.isEmpty) return;
    final columns = tables.map((row) => row['name'] as String).toSet();
    const additions = <String, String>{
      'wrestling_situation': 'TEXT',
      'technical_focus': 'TEXT',
      'common_errors': 'TEXT',
      'progression': 'TEXT',
      'regression': 'TEXT',
      'contraindications': 'TEXT',
    };
    for (final entry in additions.entries) {
      if (!columns.contains(entry.key)) {
        await db.execute('ALTER TABLE exercise_library ADD COLUMN ${entry.key} ${entry.value}');
      }
    }
  }

  Future<void> _ensureProgramReviewColumns(DatabaseExecutor db) async {
    final tables = await db.rawQuery('PRAGMA table_info(training_programs)');
    if (tables.isEmpty) return;
    final columns = tables.map((row) => row['name'] as String).toSet();
    const additions = <String, String>{
      'review_status': "TEXT NOT NULL DEFAULT 'draft'",
      'approved_by': 'TEXT',
      'approved_at': 'TEXT',
      'review_notes': 'TEXT',
    };
    for (final entry in additions.entries) {
      if (!columns.contains(entry.key)) {
        await db.execute('ALTER TABLE training_programs ADD COLUMN ${entry.key} ${entry.value}');
      }
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS training_program_reviews(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        program_id INTEGER NOT NULL,
        action TEXT NOT NULL CHECK(action IN ('submitted','approved','rejected','approval_revoked')),
        coach_name TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY(program_id) REFERENCES training_programs(id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _ensureSessionReviewColumns(DatabaseExecutor db) async {
    final tables = await db.rawQuery('PRAGMA table_info(training_sessions)');
    if (tables.isEmpty) return;
    final columns = tables.map((row) => row['name'] as String).toSet();
    const additions = <String, String>{
      'review_status': "TEXT NOT NULL DEFAULT 'draft'",
      'approved_by': 'TEXT',
      'approved_at': 'TEXT',
      'review_notes': 'TEXT',
    };
    for (final entry in additions.entries) {
      if (!columns.contains(entry.key)) {
        await db.execute('ALTER TABLE training_sessions ADD COLUMN ${entry.key} ${entry.value}');
      }
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS training_session_reviews(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER NOT NULL,
        action TEXT NOT NULL CHECK(action IN ('submitted','approved','rejected','approval_revoked')),
        coach_name TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY(session_id) REFERENCES training_sessions(id) ON DELETE CASCADE
      )
    ''');
  }


  Future<void> _ensureSessionTimingColumns(DatabaseExecutor db) async {
    final rows = await db.rawQuery('PRAGMA table_info(training_sessions)');
    final columns = rows.map((row) => row['name'] as String).toSet();
    const additions = <String, String>{
      'warmup_minutes': 'INTEGER',
      'main_minutes': 'INTEGER',
      'cooldown_minutes': 'INTEGER',
    };
    for (final entry in additions.entries) {
      if (!columns.contains(entry.key)) {
        await db.execute('ALTER TABLE training_sessions ADD COLUMN ${entry.key} ${entry.value}');
      }
    }
  }

  Future<void> _ensureApprovalHistoryTable(DatabaseExecutor db) async {
    // Keep historical audit records independent from editable program rows.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS training_approval_history(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_type TEXT NOT NULL CHECK(entity_type IN ('program','session')),
        entity_id INTEGER NOT NULL,
        parent_program_id INTEGER,
        coach_name TEXT NOT NULL,
        approved_at TEXT NOT NULL,
        declaration_text TEXT NOT NULL,
        acknowledged_read INTEGER NOT NULL CHECK(acknowledged_read IN (0,1)),
        accepted_responsibility INTEGER NOT NULL CHECK(accepted_responsibility IN (0,1)),
        content_snapshot TEXT NOT NULL,
        review_notes TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_training_approval_history_entity
      ON training_approval_history(entity_type, entity_id, approved_at DESC)
    ''');
  }

  Future<void> _ensureApprovalSnapshotColumns(DatabaseExecutor db) async {
    for (final table in ['training_programs', 'training_sessions']) {
      final rows = await db.rawQuery('PRAGMA table_info($table)');
      if (rows.isEmpty) continue;
      final columns = rows.map((row) => row['name'] as String).toSet();
      if (!columns.contains('approved_content_snapshot')) {
        await db.execute('ALTER TABLE $table ADD COLUMN approved_content_snapshot TEXT');
      }
    }
  }

  Future<void> _ensureReferenceFileColumns(DatabaseExecutor db) async {
    final rows = await db.rawQuery('PRAGMA table_info(scientific_references)');
    final columns = rows.map((row) => row['name'] as String).toSet();
    const additions = <String, String>{
      'file_path': 'TEXT',
      'file_name': 'TEXT',
      'file_size': 'INTEGER',
      'processing_status': "TEXT NOT NULL DEFAULT 'metadata_only'",
      'extracted_character_count': 'INTEGER NOT NULL DEFAULT 0',
    };
    for (final entry in additions.entries) {
      if (!columns.contains(entry.key)) {
        await db.execute('ALTER TABLE scientific_references ADD COLUMN ${entry.key} ${entry.value}');
      }
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS scientific_reference_pages(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        reference_id INTEGER NOT NULL,
        page_number INTEGER NOT NULL,
        page_text TEXT NOT NULL,
        FOREIGN KEY(reference_id) REFERENCES scientific_references(id) ON DELETE CASCADE,
        UNIQUE(reference_id, page_number)
      )
    ''');
  }


  static const List<Map<String, String>> _defaultTrainingCapacities = [
    {'code':'physical_strength','name':'القوة العضلية','domain':'physical','description':'القدرة على إنتاج القوة وفق متطلبات المصارعة.'},
    {'code':'physical_power','name':'القدرة العضلية','domain':'physical','description':'إنتاج القوة بسرعة في مواقف المصارعة.'},
    {'code':'physical_speed','name':'السرعة','domain':'physical','description':'سرعة الأداء والاستجابة الحركية المرتبطة بالموقف المصارعي.'},
    {'code':'physical_endurance','name':'التحمل','domain':'physical','description':'القدرة على الاستمرار في الأداء وفق متطلبات الجهد.'},
    {'code':'physical_agility','name':'الرشاقة','domain':'physical','description':'تغيير الاتجاه والوضع بسرعة وتحكم.'},
    {'code':'physical_flexibility','name':'المرونة','domain':'physical','description':'مدى الحركة المناسب لمتطلبات الأداء.'},
    {'code':'physical_coordination','name':'التوافق','domain':'physical','description':'تنظيم الحركات والأجزاء الجسمية أثناء الأداء.'},
    {'code':'skill_stance','name':'الوقفة والتحرك المصارعي','domain':'skill','description':'المحافظة على الوقفة والتحرك والتمركز.'},
    {'code':'skill_attack','name':'الهجوم والاختراق','domain':'skill','description':'تنفيذ مداخل الهجوم والاختراق وفق الموقف.'},
    {'code':'skill_defense','name':'الدفاع وإحباط الهجوم','domain':'skill','description':'الدفاع عن المحاولات الهجومية للمنافس.'},
    {'code':'skill_takedowns','name':'الإسقاط والرميات','domain':'skill','description':'تنفيذ المهارات الهجومية المناسبة لأسلوب المصارعة.'},
    {'code':'skill_mat_control','name':'السيطرة والعمل الأرضي','domain':'skill','description':'التحكم وتنفيذ المهارات في أوضاع الأرض.'},
    {'code':'skill_transition','name':'الانتقال بين الهجوم والدفاع','domain':'skill','description':'التحول الملائم بين الأدوار الهجومية والدفاعية.'},
    {'code':'tactical_decision','name':'اتخاذ القرار الخططي','domain':'tactical','description':'اختيار الاستجابة المناسبة وفق تغير الموقف.'},
    {'code':'tactical_distance','name':'إدارة المسافة والتوقيت','domain':'tactical','description':'إدارة المسافة واختيار توقيت المبادرة.'},
    {'code':'motor_balance','name':'الاتزان والتحكم الحركي','domain':'motor','description':'التحكم في مركز الثقل والاتزان أثناء المواقف.'},
    {'code':'motor_reaction','name':'سرعة الاستجابة الحركية','domain':'motor','description':'الاستجابة للمثيرات والمواقف المتغيرة.'},
  ];

  Future<void> ensureTrainingCapacityDefaults() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (var i = 0; i < _defaultTrainingCapacities.length; i++) {
        final item = _defaultTrainingCapacities[i];
        await txn.insert('training_capacity_catalog', {
          ...item,'age_group':'براعم وناشئون','wrestling_style':'كلاهما',
          'is_active':1,'sort_order':i,'created_at':now,'updated_at':now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  Future<List<Map<String, Object?>>> getTrainingCapacities({String? domain, bool includeArchived = false}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (domain != null && domain != 'all') { where.add('domain = ?'); args.add(domain); }
    if (!includeArchived) where.add('is_active = 1');
    return (await database).query('training_capacity_catalog',
      where:where.isEmpty ? null : where.join(' AND '),
      whereArgs:args.isEmpty ? null : args,
      orderBy:'domain ASC, sort_order ASC, name COLLATE NOCASE ASC');
  }

  Future<int> addTrainingCapacity({
    required String name, required String domain, String? description,
    String? measurementMethod, String ageGroup = 'براعم وناشئون',
    String wrestlingStyle = 'كلاهما', required String changedBy, required String changeReason,
  }) async {
    const domains = {'physical','skill','tactical','motor'};
    if (!domains.contains(domain)) throw ArgumentError('مجال العنصر غير صحيح');
    if (name.trim().isEmpty || changedBy.trim().isEmpty || changeReason.trim().isEmpty) {
      throw ArgumentError('اسم العنصر واسم المراجع وسبب الإضافة مطلوبة');
    }
    final db = await database;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final id = await txn.insert('training_capacity_catalog', {
        'code':'custom_' + DateTime.now().microsecondsSinceEpoch.toString(),
        'name':name.trim(),'domain':domain,'description':description?.trim(),
        'measurement_method':measurementMethod?.trim(),'age_group':ageGroup,
        'wrestling_style':wrestlingStyle,'is_active':1,'sort_order':999,
        'created_at':now,'updated_at':now,
      });
      final current = await txn.query('training_capacity_catalog', where:'id = ?', whereArgs:[id], limit:1);
      await txn.insert('training_capacity_change_log', {
        'capacity_id':id,'action':'added','changed_by':changedBy.trim(),
        'change_reason':changeReason.trim(),'old_data_json':null,
        'new_data_json':jsonEncode(current.first),'created_at':now,
      });
      return id;
    });
  }

  Future<int> updateTrainingCapacity({
    required int id, required String name, required String domain,
    String? description, String? measurementMethod,
    required String ageGroup, required String wrestlingStyle,
    required String changedBy, required String changeReason,
  }) async {
    const domains = {'physical','skill','tactical','motor'};
    if (!domains.contains(domain)) throw ArgumentError('مجال العنصر غير صحيح');
    if (name.trim().isEmpty || changedBy.trim().isEmpty || changeReason.trim().isEmpty) {
      throw ArgumentError('اسم العنصر واسم المراجع وسبب التعديل مطلوبة');
    }
    final db = await database;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final oldRows = await txn.query('training_capacity_catalog', where:'id = ?', whereArgs:[id], limit:1);
      if (oldRows.isEmpty) throw StateError('العنصر غير موجود');
      final oldData = oldRows.first;
      await txn.update('training_capacity_catalog', {
        'name':name.trim(),'domain':domain,'description':description?.trim(),
        'measurement_method':measurementMethod?.trim(),'age_group':ageGroup,
        'wrestling_style':wrestlingStyle,'updated_at':now,
      }, where:'id = ?', whereArgs:[id]);
      final newRows = await txn.query('training_capacity_catalog', where:'id = ?', whereArgs:[id], limit:1);
      await txn.insert('training_capacity_change_log', {
        'capacity_id':id,'action':'updated','changed_by':changedBy.trim(),
        'change_reason':changeReason.trim(),'old_data_json':jsonEncode(oldData),
        'new_data_json':jsonEncode(newRows.first),'created_at':now,
      });
      return 1;
    });
  }

  Future<int> setTrainingCapacityActive({
    required int id, required bool active, required String changedBy, required String changeReason,
  }) async {
    if (changedBy.trim().isEmpty || changeReason.trim().isEmpty) throw ArgumentError('اسم المراجع وسبب التعديل مطلوبان');
    final db = await database;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final oldRows = await txn.query('training_capacity_catalog', where:'id = ?', whereArgs:[id], limit:1);
      if (oldRows.isEmpty) throw StateError('العنصر غير موجود');
      final oldData = oldRows.first;
      await txn.update('training_capacity_catalog', {'is_active':active ? 1 : 0,'updated_at':now},
        where:'id = ?', whereArgs:[id]);
      final newRows = await txn.query('training_capacity_catalog', where:'id = ?', whereArgs:[id], limit:1);
      await txn.insert('training_capacity_change_log', {
        'capacity_id':id,'action':active ? 'restored' : 'archived',
        'changed_by':changedBy.trim(),'change_reason':changeReason.trim(),
        'old_data_json':jsonEncode(oldData),'new_data_json':jsonEncode(newRows.first),'created_at':now,
      });
      return 1;
    });
  }

  Future<List<Map<String, Object?>>> getTrainingCapacityHistory(int capacityId) async =>
      (await database).query('training_capacity_change_log',
        where:'capacity_id = ?', whereArgs:[capacityId], orderBy:'created_at DESC, id DESC');


  Future<void> _ensureUniqueCustomTestName(String name, {int? exceptId}) async {
    final rows = await (await database).rawQuery(
      'SELECT id FROM custom_test_catalog WHERE lower(trim(name)) = lower(?)',
      [name.trim()],
    );
    if (rows.any((row) => row['id'] != exceptId)) {
      throw StateError('يوجد اختبار مسجل بهذا الاسم بالفعل؛ استخدم اسمًا مميزًا لتجنب اختلاط النتائج.');
    }
  }

  Future<List<Map<String, Object?>>> getCustomTests({bool includeArchived = false}) async {
    return (await database).query('custom_test_catalog',
      where: includeArchived ? null : 'is_active = 1',
      orderBy: 'category COLLATE NOCASE, name COLLATE NOCASE');
  }

  Future<int> addCustomTest({
    required String name, required String category, required String unit,
    required bool lowerIsBetter, required int attempts, required String protocol,
    required String suitability, required String ageGroup, required String wrestlingStyle,
  }) async {
    if (name.trim().isEmpty || category.trim().isEmpty || unit.trim().isEmpty || protocol.trim().isEmpty) {
      throw ArgumentError('اسم الاختبار ومجاله ووحدته وبروتوكوله مطلوبة');
    }
    if (attempts < 1 || attempts > 3) throw ArgumentError('عدد المحاولات يجب أن يكون من 1 إلى 3');
    await _ensureUniqueCustomTestName(name);
    final now = DateTime.now().toIso8601String();
    return (await database).insert('custom_test_catalog', {
      'name':name.trim(),'category':category.trim(),'unit':unit.trim(),
      'lower_is_better':lowerIsBetter ? 1 : 0,'attempts':attempts,
      'protocol':protocol.trim(),'suitability':suitability.trim(),
      'age_group':ageGroup,'wrestling_style':wrestlingStyle,
      'is_active':1,'created_at':now,'updated_at':now,
    });
  }

  Future<int> updateCustomTest({
    required int id, required String name, required String category, required String unit,
    required bool lowerIsBetter, required int attempts, required String protocol,
    required String suitability, required String ageGroup, required String wrestlingStyle,
  }) async {
    if (name.trim().isEmpty || category.trim().isEmpty || unit.trim().isEmpty || protocol.trim().isEmpty) {
      throw ArgumentError('اسم الاختبار ومجاله ووحدته وبروتوكوله مطلوبة');
    }
    if (attempts < 1 || attempts > 3) throw ArgumentError('عدد المحاولات يجب أن يكون من 1 إلى 3');
    await _ensureUniqueCustomTestName(name, exceptId: id);
    return (await database).update('custom_test_catalog', {
      'name':name.trim(),'category':category.trim(),'unit':unit.trim(),
      'lower_is_better':lowerIsBetter ? 1 : 0,'attempts':attempts,
      'protocol':protocol.trim(),'suitability':suitability.trim(),
      'age_group':ageGroup,'wrestling_style':wrestlingStyle,
      'updated_at':DateTime.now().toIso8601String(),
    }, where:'id = ?', whereArgs:[id]);
  }

  Future<int> setCustomTestActive({required int id, required bool active}) async =>
      (await database).update('custom_test_catalog', {
        'is_active':active ? 1 : 0,'updated_at':DateTime.now().toIso8601String(),
      }, where:'id = ?', whereArgs:[id]);

  /// Test-to-capacity links remain descriptive until a reviewer verifies the
  /// protocol, age/style fit, evidence source, and interpretation method.
  Future<int> addTestCapacityMapping({
    required String testName,
    required int capacityId,
    required String measurementUnit,
    required bool lowerIsBetter,
    required String ageGroup,
    required String wrestlingStyle,
    required String interpretationMethod,
    required String mappingRationale,
    int? sourceReferenceId,
    String? sourcePage,
    String? evidenceNote,
  }) async {
    const methods = {'normative', 'within_athlete', 'descriptive'};
    if (testName.trim().isEmpty || measurementUnit.trim().isEmpty ||
        mappingRationale.trim().isEmpty || !methods.contains(interpretationMethod)) {
      throw ArgumentError('اسم الاختبار ووحدة القياس ومبرر الربط وطريقة التفسير مطلوبة');
    }
    final now = DateTime.now().toIso8601String();
    return (await database).insert('test_capacity_mappings', {
      'test_name': testName.trim(), 'capacity_id': capacityId,
      'measurement_unit': measurementUnit.trim(),
      'lower_is_better': lowerIsBetter ? 1 : 0,
      'age_group': ageGroup, 'wrestling_style': wrestlingStyle,
      'interpretation_method': interpretationMethod,
      'mapping_rationale': mappingRationale.trim(),
      'source_reference_id': sourceReferenceId,
      'source_page': sourcePage?.trim(), 'evidence_note': evidenceNote?.trim(),
      'review_status': 'draft', 'created_at': now, 'updated_at': now,
    });
  }

  Future<List<Map<String, Object?>>> getTestCapacityMappings({
    String? testName, bool approvedOnly = false,
  }) async {
    if (approvedOnly) {
      final clauses = <String>[
        "m.review_status = 'approved'",
        "m.source_reference_id IS NOT NULL",
        "TRIM(COALESCE(m.source_page, '')) <> ''",
        "r.review_status = 'approved'",
      ];
      final args = <Object?>[];
      if (testName != null) {
        clauses.add('m.test_name = ?');
        args.add(testName);
      }
      return (await database).rawQuery('''
        SELECT m.*, c.name AS capacity_name, r.title AS source_title,
          r.authors AS source_authors, r.publication_year AS source_year,
          r.doi AS source_doi
        FROM test_capacity_mappings m
        INNER JOIN scientific_references r ON r.id = m.source_reference_id
        LEFT JOIN training_capacity_catalog c ON c.id = m.capacity_id
        WHERE ${clauses.join(' AND ')}
        ORDER BY m.test_name COLLATE NOCASE, m.id DESC
      ''', args);
    }
    final where = <String>[];
    final args = <Object?>[];
    if (testName != null) {
      where.add('test_name = ?');
      args.add(testName);
    }
    return (await database).query('test_capacity_mappings',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'test_name COLLATE NOCASE, id DESC');
  }

  Future<int> reviewTestCapacityMapping({
    required int id, required String reviewerName,
    required String reviewStatus, String? evidenceNote,
  }) async {
    const statuses = {'draft', 'pending_review', 'approved', 'rejected'};
    if (!statuses.contains(reviewStatus) || reviewerName.trim().isEmpty) {
      throw ArgumentError('حالة المراجعة واسم المراجع مطلوبان');
    }
    final db = await database;
    final rows = await db.query('test_capacity_mappings',
      where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) throw StateError('ربط الاختبار بعنصر التطوير غير موجود');
    final row = rows.first;
    if (reviewStatus == 'approved') {
      if (row['source_reference_id'] == null ||
          (row['source_page']?.toString().trim().isEmpty ?? true)) {
        throw StateError('لا يمكن اعتماد الربط دون مرجع علمي وصفحة أو قسم محدد');
      }
      final refs = await db.query('scientific_references',
        where: "id = ? AND review_status = 'approved'",
        whereArgs: [row['source_reference_id']], limit: 1);
      if (refs.isEmpty) throw StateError('يجب اعتماد المرجع العلمي أولاً');
    }
    return db.update('test_capacity_mappings', {
      'review_status': reviewStatus,
      'reviewer_name': reviewerName.trim(),
      'reviewed_at': DateTime.now().toIso8601String(),
      'evidence_note': evidenceNote?.trim() ?? row['evidence_note'],
      'updated_at': DateTime.now().toIso8601String(),
    }, where: 'id = ?', whereArgs: [id]);
  }

  static const String _demoSeedKey = 'wac_demo_roster_v1';
  static const String demoTeamName = 'WAC • نموذج تجريبي • 10 مصارعين';

  Future<void> ensureDemoDataset() async {
    final db = await database;
    await db.transaction((txn) async {
      final marker = await txn.query('demo_seed_registry', columns: ['entity_id'],
        where: 'seed_key = ? AND entity_type = ?', whereArgs: [_demoSeedKey, 'seed'], limit: 1);
      if (marker.isNotEmpty) return;
      final now = DateTime.now().toIso8601String();
      var teamName = demoTeamName;
      final collision = await txn.query('teams', columns: ['id'], where: 'name = ?', whereArgs: [teamName], limit: 1);
      if (collision.isNotEmpty) teamName = '$demoTeamName (نسخة التطبيق)';
      final teamId = await txn.insert('teams', {'name': teamName, 'season': 'نموذج تجريبي - ليس فريقًا حقيقيًا', 'created_at': now});
      await txn.insert('demo_seed_registry', {'seed_key': _demoSeedKey, 'entity_type': 'team', 'entity_id': teamId, 'created_at': now});

      const roster = <Map<String, Object>>[
        {'name':'لاعب تجريبي 01','birth':'2014-03-12','height':139.0,'experience':0.5,'style':'حرة','stage':'براعم'},
        {'name':'لاعب تجريبي 02','birth':'2014-09-21','height':142.0,'experience':1.0,'style':'رومانية','stage':'براعم'},
        {'name':'لاعب تجريبي 03','birth':'2015-01-08','height':136.0,'experience':0.5,'style':'حرة','stage':'براعم'},
        {'name':'لاعب تجريبي 04','birth':'2014-06-17','height':145.0,'experience':1.5,'style':'رومانية','stage':'براعم'},
        {'name':'لاعب تجريبي 05','birth':'2015-04-03','height':138.0,'experience':0.5,'style':'حرة','stage':'براعم'},
        {'name':'لاعب تجريبي 06','birth':'2012-03-14','height':157.0,'experience':2.0,'style':'رومانية','stage':'ناشئين'},
        {'name':'لاعب تجريبي 07','birth':'2011-08-25','height':163.0,'experience':3.0,'style':'حرة','stage':'ناشئين'},
        {'name':'لاعب تجريبي 08','birth':'2012-10-02','height':154.0,'experience':1.5,'style':'رومانية','stage':'ناشئين'},
        {'name':'لاعب تجريبي 09','birth':'2011-05-19','height':168.0,'experience':3.5,'style':'حرة','stage':'ناشئين'},
        {'name':'لاعب تجريبي 10','birth':'2012-01-30','height':160.0,'experience':2.5,'style':'رومانية','stage':'ناشئين'},
      ];
      final ids = <int>[];
      for (final x in roster) {
        final id = await txn.insert('athletes', {
          'name':x['name'],'birth_date':x['birth'],'height_cm':x['height'],
          'training_experience_years':x['experience'],'biological_maturity':null,
          'notes':'بيانات تجريبية افتراضية للاختبار فقط؛ ليست بيانات لاعب حقيقي ولا تستخدم لاتخاذ قرار تدريبي.',
          'created_at':now,'team_id':teamId,'wrestling_style':x['style'],
        });
        ids.add(id);
        await txn.insert('demo_seed_registry', {'seed_key':_demoSeedKey,'entity_type':'athlete','entity_id':id,'created_at':now});
      }
      const tests = <Map<String, Object>>[
        {'name':'الوثب العريض من الثبات','category':'القدرة العضلية العامة','unit':'سم','base':130.0,'step':3.2,'gain':2.2,'lower':false,'protocol':'بروتوكول توضيحي افتراضي للاختبار فقط.'},
        {'name':'الوثب العمودي','category':'القدرة العضلية العامة','unit':'سم','base':22.0,'step':1.15,'gain':0.9,'lower':false,'protocol':'بروتوكول توضيحي افتراضي للاختبار فقط.'},
        {'name':'رمي الكرة الطبية من الجلوس','category':'القدرة العضلية العامة','unit':'م','base':2.8,'step':0.12,'gain':0.08,'lower':false,'protocol':'قيمة افتراضية؛ وزن الكرة غير موثق لقياس ميداني.'},
        {'name':'قوة القبضة - اليد اليمنى','category':'القوة العضلية العامة','unit':'كجم','base':14.0,'step':1.25,'gain':0.55,'lower':false,'protocol':'قيمة افتراضية؛ القياس الحقيقي يتطلب جهازًا معايرًا.'},
        {'name':'اختبار الضغط','category':'تحمل القوة العامة','unit':'تكرار','base':8.0,'step':1.6,'gain':1.0,'lower':false,'protocol':'تكرارات افتراضية وليست حدودًا معيارية للعمر.'},
        {'name':'الثبات الأمامي Plank','category':'تحمل القوة العامة','unit':'ثانية','base':25.0,'step':4.8,'gain':3.0,'lower':false,'protocol':'مدة افتراضية لتجربة التطبيق فقط.'},
        {'name':'عدو 10 أمتار','category':'السرعة العامة','unit':'ثانية','base':2.45,'step':-0.035,'gain':-0.025,'lower':true,'protocol':'توقيت افتراضي؛ القياس الحقيقي يتطلب طريقة موحدة.'},
        {'name':'التحرك في وضع المصارعة - مسار محدد','category':'السرعة والرشاقة الخاصة','unit':'ثانية','base':8.8,'step':-0.12,'gain':-0.08,'lower':true,'protocol':'مسار توضيحي افتراضي وليس بروتوكولًا معياريًا.'},
      ];
      const dates = <String>['2026-09-01','2026-10-01','2026-11-01'];
      const shared = <Map<String,String>>[
        {'name':'الوقفة الأساسية والتحكم في المسافة','category':'مهارات مشتركة'},
        {'name':'التحرك والتمركز على البساط','category':'مهارات مشتركة'},
        {'name':'مسك المنافس والتحكم في الذراعين','category':'مهارات مشتركة'},
        {'name':'تغيير المستوى والخداع الحركي','category':'مهارات مشتركة'},
        {'name':'الانتقال بين الهجوم والدفاع','category':'التحولات واتخاذ القرار'},
      ];
      for (var ai=0; ai<roster.length; ai++) {
        final athlete=roster[ai]; final athleteId=ids[ai]; final style=athlete['style'] as String;
        final weightBase=(athlete['stage']=='براعم'?32.0:48.0)+ai*2.1;
        for (var period=0; period<dates.length; period++) {
          final date=DateTime.parse(dates[period]+'T10:00:00').toIso8601String();
          await txn.insert('weight_records', {'athlete_id':athleteId,'weight_kg':double.parse((weightBase+period*0.25).toStringAsFixed(1)),'measured_at':date,'notes':'بيانات تجريبية افتراضية للاختبار فقط.'});
          for (final def in tests) {
            final value=double.parse(((def['base'] as double)+ai*(def['step'] as double)+period*(def['gain'] as double)).toStringAsFixed(2));
            await txn.insert('test_records', {
              'athlete_id':athleteId,'test_name':def['name'],
              'values_json':jsonEncode({
                'category':def['category'],'stage':athlete['stage'],'wrestling_style':style,
                'attempts':[value],'invalidAttempt':false,'attempt_count':1,
                'lower_is_better':def['lower'],'protocol':def['protocol'],
                'suitability':'بيانات افتراضية لتجربة التطبيق فقط؛ ليست توصية باختيار الاختبار.',
                'measurement_conditions':'بيانات تجريبية افتراضية للاختبار فقط؛ ليست قياسًا حقيقيًا.',
                'notes':'لا تستخدم هذه القيمة للحكم على مستوى المصارع أو وصف حمل تدريبي.','demo_data':true,
              }),
              'result_value':value,'unit':def['unit'],'recorded_at':date,'notes':'بيانات تجريبية افتراضية للاختبار فقط.',
            });
          }
          final specific = style=='حرة'
            ? <Map<String,String>>[
                {'name':'الاختراق للهجوم على الرجلين','category':'هجوم من الوقوف'},
                {'name':'الدفاع ضد الاختراق','category':'دفاع وهجوم مضاد'},
              ]
            : <Map<String,String>>[
                {'name':'الرميات من مسك الجذع والذراع','category':'مهارات المصارعة الرومانية'},
                {'name':'الرمي من مسكة الذراع والرأس','category':'مهارات المصارعة الرومانية'},
              ];
          final skills=<Map<String,String>>[...shared,...specific];
          for (var si=0; si<skills.length; si++) {
            final skill=skills[si];
            final ratings=<String,int>{
              'الصحة الفنية':2+((ai+period+si)%4),
              'سرعة التنفيذ':2+((ai+period+si+1)%4),
              'الفاعلية':2+((ai+period+si+2)%4),
              'الثبات والتكرارية':2+((ai+period+si+3)%4),
            };
            final avg=ratings.values.reduce((a,b)=>a+b)/ratings.length;
            await txn.insert('test_records', {
              'athlete_id':athleteId,'test_name':'تقييم مهارة: ${skill['name'] ?? 'مهارة غير محددة'}',
              'values_json':jsonEncode({
                'record_type':'skill_assessment','category':skill['category'],
                'wrestling_style':style,'skill':skill['name'],
                'description':'تقييم وصفي افتراضي لتجربة عرض سجل المهارات فقط.',
                'ratings':ratings,'rating_scale':'1 إلى 5؛ بيانات تجريبية وليست معيارًا مقننًا',
                'assessment_context':'أداء مهاري مع شريك متعاون',
                'notes':'بيانات تجريبية افتراضية للاختبار فقط؛ ليست تقييم مدرب حقيقي.','demo_data':true,
              }),
              'result_value':avg,'unit':'متوسط وصفي / 5','recorded_at':date,
              'notes':'بيانات تجريبية افتراضية للاختبار فقط.',
            });
          }
        }
      }
      await txn.insert('demo_seed_registry', {'seed_key':_demoSeedKey,'entity_type':'seed','entity_id':1,'created_at':now});
    });
  }

  Future<Map<String,Object?>> getDemoDatasetSummary() async {
    final db=await database;
    final marker=await db.query('demo_seed_registry',columns:['entity_id'],where:'seed_key = ? AND entity_type = ?',whereArgs:[_demoSeedKey,'seed'],limit:1);
    if(marker.isEmpty) return {'exists':false,'athlete_count':0,'test_count':0,'weight_count':0,'team_name':demoTeamName};
    final ar=await db.query('demo_seed_registry',columns:['entity_id'],where:'seed_key = ? AND entity_type = ?',whereArgs:[_demoSeedKey,'athlete']);
    final tr=await db.query('demo_seed_registry',columns:['entity_id'],where:'seed_key = ? AND entity_type = ?',whereArgs:[_demoSeedKey,'team'],limit:1);
    final ids=ar.map((r)=>r['entity_id'] as int).toList();
    var tc=0; var wc=0;
    if(ids.isNotEmpty){
      final marks=List.filled(ids.length,'?').join(',');
      final t=await db.rawQuery('SELECT COUNT(*) AS c FROM test_records WHERE athlete_id IN ($marks)',ids);
      final w=await db.rawQuery('SELECT COUNT(*) AS c FROM weight_records WHERE athlete_id IN ($marks)',ids);
      tc=(t.first['c'] as num).toInt(); wc=(w.first['c'] as num).toInt();
    }
    var name=demoTeamName;
    if(tr.isNotEmpty){final row=await db.query('teams',columns:['name'],where:'id = ?',whereArgs:[tr.first['entity_id']],limit:1);if(row.isNotEmpty)name=row.first['name'] as String;}
    return {'exists':true,'athlete_count':ids.length,'test_count':tc,'weight_count':wc,'team_name':name};
  }

  /// Returns only the athletes explicitly registered in the isolated demo dataset.
  /// Real coach rosters are never included in this result.
  Future<List<Map<String, Object?>>> getDemoAthletes() async {
    final db = await database;
    return db.rawQuery('''
      SELECT a.*, t.name AS team_name
      FROM demo_seed_registry r
      JOIN athletes a ON a.id = r.entity_id
      LEFT JOIN teams t ON t.id = a.team_id
      WHERE r.seed_key = ? AND r.entity_type = ?
      ORDER BY a.name COLLATE NOCASE
    ''', [_demoSeedKey, 'athlete']);
  }

  /// Loads a complete demo-only athlete profile after verifying its seed registry entry.
  /// This prevents real athlete IDs from entering the interactive demo workflow.
  Future<Map<String, Object?>> getDemoAthleteScenarioData(int athleteId) async {
    final db = await database;
    final athleteRows = await db.rawQuery('''
      SELECT a.*, t.name AS team_name
      FROM demo_seed_registry r
      INNER JOIN athletes a ON a.id = r.entity_id
      LEFT JOIN teams t ON t.id = a.team_id
      WHERE r.seed_key = ? AND r.entity_type = ? AND r.entity_id = ?
      LIMIT 1
    ''', [_demoSeedKey, 'athlete', athleteId]);
    if (athleteRows.isEmpty) {
      throw StateError('هذا المصارع ليس ضمن مجموعة البيانات التجريبية المعزولة.');
    }
    final tests = await db.query('test_records',
      where: 'athlete_id = ?', whereArgs: [athleteId],
      orderBy: 'recorded_at ASC, id ASC');
    final weights = await db.query('weight_records',
      where: 'athlete_id = ?', whereArgs: [athleteId],
      orderBy: 'measured_at ASC, id ASC');
    return {
      'athlete': athleteRows.first,
      'tests': tests,
      'weights': weights,
      'is_demo': true,
      'persisted_simulation': false,
    };
  }

  Future<void> deleteDemoDataset() async {
    final db=await database;
    await db.transaction((txn) async {
      final entries=await txn.query('demo_seed_registry',where:'seed_key = ?',whereArgs:[_demoSeedKey]);
      final ids=entries.where((r)=>r['entity_type']=='athlete').map((r)=>r['entity_id'] as int).toList();
      for(final id in ids){
        await txn.delete('weight_records',where:'athlete_id = ?',whereArgs:[id]);
        await txn.delete('test_records',where:'athlete_id = ?',whereArgs:[id]);
        await txn.delete('athletes',where:'id = ?',whereArgs:[id]);
      }
      for(final row in entries.where((r)=>r['entity_type']=='team')){
        await txn.delete('teams',where:'id = ?',whereArgs:[row['entity_id']]);
      }
      await txn.delete('demo_seed_registry',where:'seed_key = ?',whereArgs:[_demoSeedKey]);
    });
  }

  Future<String> exportBackupJson() async {
    final db = await database;
    final teams = await db.query('teams', orderBy: 'id');
    final athletes = await db.query('athletes', orderBy: 'id');
    final weights = await db.query('weight_records', orderBy: 'id');
    final tests = await db.query('test_records', orderBy: 'id');
    final programs = await db.query('training_programs', orderBy: 'id');
    final programReviews = await db.query('training_program_reviews', orderBy: 'id');
    final sessions = await db.query('training_sessions', orderBy: 'id');
    final sessionReviews = await db.query('training_session_reviews', orderBy: 'id');
    final approvalHistory = await db.query('training_approval_history', orderBy: 'id');
    final trainingLoads = await db.query('training_load_records', orderBy: 'id');
    final athleteResponses = await db.query('athlete_response_records', orderBy: 'id');
    final methodologyTemplates = await db.query('training_methodology_templates', orderBy: 'id');
    final exerciseLibrary = await db.query('exercise_library', orderBy: 'id');
    final exerciseReviewHistory = await db.query('exercise_review_history', orderBy: 'id');
    final sessionExercises = await db.query('session_exercises', orderBy: 'id');
    final scientificReferences = await db.query('scientific_references', orderBy: 'id');
    final scientificReferencePages = await db.query('scientific_reference_pages', orderBy: 'reference_id, page_number');
    final referencePdfFiles = <Map<String, Object?>>[];
    for (final reference in scientificReferences) {
      final sourcePath = reference['file_path']?.toString();
      if (sourcePath == null || sourcePath.isEmpty) continue;
      final sourceFile = File(sourcePath);
      if (!await sourceFile.exists()) continue;
      referencePdfFiles.add({
        'reference_id': reference['id'],
        'file_name': reference['file_name'] ?? basename(sourcePath),
        'bytes_base64': base64Encode(await sourceFile.readAsBytes()),
      });
    }
    final knowledgeRules = await db.query('knowledge_rules', orderBy: 'id');
    final knowledgeRuleSources = await db.query('knowledge_rule_sources', orderBy: 'id');
    final knowledgeRuleReviews = await db.query('knowledge_rule_reviews', orderBy: 'id');
    final knowledgeRuleVersions = await db.query('knowledge_rule_versions', orderBy: 'id');
    final knowledgeRuleChangeLog = await db.query('knowledge_rule_change_log', orderBy: 'id');
    final exerciseKnowledgeLinks = await db.query('exercise_knowledge_links', orderBy: 'id');
    final demoSeedRegistry = await db.query('demo_seed_registry', orderBy: 'seed_key, entity_type, entity_id');
    final trainingCapacities = await db.query('training_capacity_catalog', orderBy: 'id');
    final trainingCapacityChangeLog = await db.query('training_capacity_change_log', orderBy: 'id');
    final customTests = await db.query('custom_test_catalog', orderBy: 'id');
    final testCapacityMappings = await db.query('test_capacity_mappings', orderBy: 'id');
    return jsonEncode({
      'format': 'WRESTLING_AI_COACH_BACKUP',
      'version': 1,
      'created_at': DateTime.now().toIso8601String(),
      'teams': teams,
      'athletes': athletes,
      'weight_records': weights,
      'test_records': tests,
      'training_programs': programs,
      'training_program_reviews': programReviews,
      'training_sessions': sessions,
      'training_session_reviews': sessionReviews,
      'training_approval_history': approvalHistory,
      'training_load_records': trainingLoads,
      'athlete_response_records': athleteResponses,
      'training_methodology_templates': methodologyTemplates,
      'exercise_library': exerciseLibrary,
      'exercise_review_history': exerciseReviewHistory,
      'session_exercises': sessionExercises,
      'scientific_references': scientificReferences,
      'scientific_reference_pages': scientificReferencePages,
      'reference_pdf_files': referencePdfFiles,
      'knowledge_rules': knowledgeRules,
      'knowledge_rule_sources': knowledgeRuleSources,
      'knowledge_rule_reviews': knowledgeRuleReviews,
      'knowledge_rule_versions': knowledgeRuleVersions,
      'knowledge_rule_change_log': knowledgeRuleChangeLog,
      'exercise_knowledge_links': exerciseKnowledgeLinks,
      'demo_seed_registry': demoSeedRegistry,
      'training_capacity_catalog': trainingCapacities,
      'training_capacity_change_log': trainingCapacityChangeLog,
      'custom_test_catalog': customTests,
      'test_capacity_mappings': testCapacityMappings,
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
    final programs = decoded['training_programs'] == null ? <Map<String, Object?>>[] : rows('training_programs');
    final sessions = decoded['training_sessions'] == null ? <Map<String, Object?>>[] : rows('training_sessions');
    final programReviews = decoded['training_program_reviews'] == null ? <Map<String, Object?>>[] : rows('training_program_reviews');
    final sessionReviews = decoded['training_session_reviews'] == null ? <Map<String, Object?>>[] : rows('training_session_reviews');
    final approvalHistory = decoded['training_approval_history'] == null ? <Map<String, Object?>>[] : rows('training_approval_history');
    final trainingLoads = decoded['training_load_records'] == null ? <Map<String, Object?>>[] : rows('training_load_records');
    final athleteResponses = decoded['athlete_response_records'] == null ? <Map<String, Object?>>[] : rows('athlete_response_records');
    final methodologyTemplates = decoded['training_methodology_templates'] == null ? <Map<String, Object?>>[] : rows('training_methodology_templates');
    final exerciseLibrary = decoded['exercise_library'] == null ? <Map<String, Object?>>[] : rows('exercise_library');
    final exerciseReviewHistory = decoded['exercise_review_history'] == null ? <Map<String, Object?>>[] : rows('exercise_review_history');
    final sessionExercises = decoded['session_exercises'] == null ? <Map<String, Object?>>[] : rows('session_exercises');
    final scientificReferences = decoded['scientific_references'] == null ? <Map<String, Object?>>[] : rows('scientific_references');
    final scientificReferencePages = decoded['scientific_reference_pages'] == null ? <Map<String, Object?>>[] : rows('scientific_reference_pages');
    final referencePdfFiles = decoded['reference_pdf_files'] == null
        ? <Map<String, Object?>>[] : rows('reference_pdf_files');
    final referenceDirectory = Directory(join(await getDatabasesPath(), 'reference_files'));
    await referenceDirectory.create(recursive: true);
    final restoredPdfPaths = <int, String>{};
    for (final pdf in referencePdfFiles) {
      final referenceId = pdf['reference_id'];
      final encoded = pdf['bytes_base64']?.toString();
      if (referenceId is! int || encoded == null || encoded.isEmpty) continue;
      final safeName = basename(pdf['file_name']?.toString() ?? 'reference_$referenceId.pdf')
          .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final targetPath = join(referenceDirectory.path, 'ref_${referenceId}_$safeName');
      await File(targetPath).writeAsBytes(base64Decode(encoded), flush: true);
      restoredPdfPaths[referenceId] = targetPath;
    }
    for (final reference in scientificReferences) {
      final id = reference['id'];
      if (id is int && restoredPdfPaths.containsKey(id)) {
        reference['file_path'] = restoredPdfPaths[id];
      } else if (reference['file_path'] != null) {
        reference['file_path'] = null;
        reference['processing_status'] = 'metadata_only';
      }
    }
    final knowledgeRules = decoded['knowledge_rules'] == null ? <Map<String, Object?>>[] : rows('knowledge_rules');
    final knowledgeRuleSources = decoded['knowledge_rule_sources'] == null ? <Map<String, Object?>>[] : rows('knowledge_rule_sources');
    final knowledgeRuleReviews = decoded['knowledge_rule_reviews'] == null ? <Map<String, Object?>>[] : rows('knowledge_rule_reviews');
    final knowledgeRuleVersions = decoded['knowledge_rule_versions'] == null ? <Map<String, Object?>>[] : rows('knowledge_rule_versions');
    final knowledgeRuleChangeLog = decoded['knowledge_rule_change_log'] == null ? <Map<String, Object?>>[] : rows('knowledge_rule_change_log');
    final exerciseKnowledgeLinks = decoded['exercise_knowledge_links'] == null ? <Map<String, Object?>>[] : rows('exercise_knowledge_links');
    final demoSeedRegistry = decoded['demo_seed_registry'] == null ? <Map<String, Object?>>[] : rows('demo_seed_registry');
    final trainingCapacities = decoded['training_capacity_catalog'] == null ? <Map<String, Object?>>[] : rows('training_capacity_catalog');
    final trainingCapacityChangeLog = decoded['training_capacity_change_log'] == null ? <Map<String, Object?>>[] : rows('training_capacity_change_log');
    final customTests = decoded['custom_test_catalog'] == null ? <Map<String, Object?>>[] : rows('custom_test_catalog');
    final testCapacityMappings = decoded['test_capacity_mappings'] == null ? <Map<String, Object?>>[] : rows('test_capacity_mappings');

    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('athlete_response_records');
      await txn.delete('training_load_records');
      await txn.delete('session_exercises');
      await txn.delete('exercise_knowledge_links');
      await txn.delete('knowledge_rule_change_log');
      await txn.delete('knowledge_rule_versions');
      await txn.delete('knowledge_rule_reviews');
      await txn.delete('knowledge_rule_sources');
      await txn.delete('knowledge_rules');
      // Remove dependent test-capacity links before their referenced records.
      await txn.delete('test_capacity_mappings');
      await txn.delete('scientific_reference_pages');
      await txn.delete('scientific_references');
      await txn.delete('exercise_review_history');
      await txn.delete('exercise_library');
      await txn.delete('training_methodology_templates');
      await txn.delete('training_approval_history');
      await txn.delete('training_session_reviews');
      await txn.delete('training_program_reviews');
      await txn.delete('training_sessions');
      await txn.delete('training_programs');
      await txn.delete('test_records');
      await txn.delete('weight_records');
      await txn.delete('athletes');
      await txn.delete('teams');
      await txn.delete('demo_seed_registry');
      await txn.delete('training_capacity_change_log');
      await txn.delete('training_capacity_catalog');
      await txn.delete('custom_test_catalog');

      for (final row in teams) {
        await txn.insert('teams', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in athletes) {
        await txn.insert('athletes', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in demoSeedRegistry) {
        await txn.insert('demo_seed_registry', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in trainingCapacities) {
        await txn.insert('training_capacity_catalog', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in trainingCapacityChangeLog) {
        await txn.insert('training_capacity_change_log', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in customTests) {
        await txn.insert('custom_test_catalog', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in weights) {
        await txn.insert('weight_records', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in tests) {
        await txn.insert('test_records', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in programs) {
        await txn.insert('training_programs', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in programReviews) {
        await txn.insert('training_program_reviews', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in sessions) {
        final compatible = Map<String,Object?>.from(row);
        final cols = (await txn.rawQuery('PRAGMA table_info(training_sessions)')).map((x)=>x['name'] as String).toSet();
        compatible.removeWhere((key, value) => !cols.contains(key));
        await txn.insert('training_sessions', compatible, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in sessionReviews) {
        await txn.insert('training_session_reviews', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in approvalHistory) {
        await txn.insert('training_approval_history', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in trainingLoads) {
        await txn.insert('training_load_records', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in athleteResponses) {
        await txn.insert('athlete_response_records', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in methodologyTemplates) {
        await txn.insert('training_methodology_templates', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in exerciseLibrary) {
        await txn.insert('exercise_library', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in exerciseReviewHistory) {
        await txn.insert('exercise_review_history', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in sessionExercises) {
        await txn.insert('session_exercises', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in scientificReferences) {
        await txn.insert('scientific_references', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in testCapacityMappings) {
        final compatible = Map<String, Object?>.from(row);
        final cols = (await txn.rawQuery('PRAGMA table_info(test_capacity_mappings)')).map((x) => x['name'] as String).toSet();
        compatible.removeWhere((key, value) => !cols.contains(key));
        await txn.insert('test_capacity_mappings', compatible, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in scientificReferencePages) {
        await txn.insert('scientific_reference_pages', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in knowledgeRules) {
        await txn.insert('knowledge_rules', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in knowledgeRuleSources) {
        await txn.insert('knowledge_rule_sources', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in knowledgeRuleReviews) {
        await txn.insert('knowledge_rule_reviews', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in knowledgeRuleVersions) {
        await txn.insert('knowledge_rule_versions', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in knowledgeRuleChangeLog) {
        await txn.insert('knowledge_rule_change_log', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in exerciseKnowledgeLinks) {
        await txn.insert('exercise_knowledge_links', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    await ensureTrainingCapacityDefaults();
  }



  /// Stores the coach's own training-design examples as structured reference
  /// templates. These are methodology references, not an AI model training job.
  Future<int> addMethodologyTemplate({
    required String templateType,
    required String title,
    required String contentJson,
    String? sourceNotes,
  }) async {
    const allowed = {'program', 'unit', 'time_distribution'};
    if (!allowed.contains(templateType)) {
      throw ArgumentError('نوع النموذج التدريبي غير مدعوم');
    }
    final decoded = jsonDecode(contentJson);
    if (decoded is! Map && decoded is! List) {
      throw const FormatException('محتوى النموذج يجب أن يكون كائنًا أو قائمة JSON');
    }
    final now = DateTime.now().toIso8601String();
    return (await database).insert('training_methodology_templates', {
      'template_type': templateType,
      'title': title.trim(),
      'content_json': contentJson,
      'source_notes': sourceNotes,
      'status': 'draft',
      'version_number': 1,
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<List<Map<String, Object?>>> getMethodologyTemplates({
    String? templateType,
    bool includeArchived = false,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (templateType != null) {
      where.add('template_type = ?');
      args.add(templateType);
    }
    if (!includeArchived) where.add("status != 'archived'");
    return (await database).query(
      'training_methodology_templates',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'template_type ASC, version_number DESC, id DESC',
    );
  }

  Future<int> updateMethodologyTemplateStatus(
    int id, {
    required String status,
    String? approvedBy,
  }) async {
    const allowed = {'draft', 'approved', 'archived'};
    if (!allowed.contains(status)) {
      throw ArgumentError('حالة النموذج غير صحيحة');
    }
    final now = DateTime.now().toIso8601String();
    return (await database).update(
      'training_methodology_templates',
      {
        'status': status,
        'updated_at': now,
        'approved_at': status == 'approved' ? now : null,
        'approved_by': status == 'approved' ? approvedBy : null,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }



  /// Seeds metadata-only entries for the user's already uploaded source files.
  /// File bytes and extracted page text are deliberately not fabricated or assumed.
  static const List<Map<String, String>> _userReferenceCatalog = [
    {'fileName':'Assessing the Feasibility of the Virtual Reality Training Protoco.pdf','topic':'الواقع الافتراضي والتدريب','type':'مصدر إلكتروني'},
    {'fileName':'Complete Guide to TRX SUSPENSION TRAINING.pdf','topic':'التدريب بالمقاومة المعلقة TRX','type':'كتاب'},
    {'fileName':'Conditioning Young Athletes.pdf','topic':'إعداد الناشئين','type':'كتاب'},
    {'fileName':'Dissertation_Michael-Bonfert_VR-Interaction-Fidelity (1).pdf','topic':'الواقع الافتراضي والتفاعل','type':'رسالة علمية'},
    {'fileName':'PERFORMANCE ASSESSMENT FOR FIELD SPORTS.pdf','topic':'تقييم الأداء الرياضي','type':'كتاب'},
    {'fileName':'SPORT AND EXERCISE PHYSIOLOGY TESTING.pdf','topic':'فسيولوجيا واختبارات الجهد','type':'كتاب'},
    {'fileName':'TESTING AND EVALUATION OF STRENGTH AND POWER.pdf','topic':'اختبارات القوة والقدرة','type':'كتاب'},
    {'fileName':'الإعداد_البدني_والإحماء_في_التدريب_الرياضي.pdf','topic':'الإعداد البدني والإحماء','type':'كتاب'},
    {'fileName':'الإعداد_البدني_والإحماء_في_التدريب_الرياضي(1).pdf','topic':'الإعداد البدني والإحماء','type':'كتاب'},
    {'fileName':'الاختبارات البدنية والحركية.pdf','topic':'الاختبارات البدنية والحركية','type':'مصدر إلكتروني'},
    {'fileName':'الاختبارات حاص.pdf','topic':'اختبارات رياضية — يحتاج تصنيفًا','type':'مصدر إلكتروني'},
    {'fileName':'التحليل الحركي 2017.pdf','topic':'التحليل الحركي','type':'كتاب'},
    {'fileName':'الحمل البدني والمتغيرات الفيزيائية والبيوفسيولوجية والجغرافية لتكيف الرياضيين.pdf','topic':'حمل التدريب والتكيف','type':'كتاب'},
    {'fileName':'برنامج تدريبي.pdf','topic':'نماذج البرامج التدريبية','type':'مصدر إلكتروني'},
    {'fileName':'برنامج تدريبي(1).pdf','topic':'نماذج البرامج التدريبية','type':'مصدر إلكتروني'},
    {'fileName':'تخطيط احمال التدريب.pdf','topic':'تخطيط أحمال التدريب','type':'كتاب'},
    {'fileName':'تخطيط احمال التدريب (1).pdf','topic':'تخطيط أحمال التدريب','type':'كتاب'},
    {'fileName':'تخطيط_التدريب_وخطة_التدريب_السنوي.pdf','topic':'التخطيط السنوي للتدريب','type':'كتاب'},
    {'fileName':'تدريب الناشئين في المجال الرياضي.pdf','topic':'تدريب الناشئين','type':'كتاب'},
    {'fileName':'تطبيقات الميكانيكا الحيوية 2027م.pdf','topic':'الميكانيكا الحيوية','type':'كتاب'},
    {'fileName':'تطبيقات الميكانيكا الحيوية 2027م(1).pdf','topic':'الميكانيكا الحيوية','type':'كتاب'},
    {'fileName':'طرق_التدريب_الحديثة_في_المجال_الرياضي (1).pdf','topic':'طرق التدريب الحديثة','type':'كتاب'},
    {'fileName':'فلسفة الميكانيكا الحيوية.pdf','topic':'الميكانيكا الحيوية','type':'كتاب'},
    {'fileName':'قدرات التحمل اشكالها خصائصها طرق تدريبها.pdf','topic':'قدرات التحمل وطرق تدريبها','type':'مصدر إلكتروني'},
    {'fileName':'ملخص_فلسفة_الميكانيكا_الحيوية.pdf','topic':'الميكانيكا الحيوية — ملخص','type':'مصدر إلكتروني'},
    {'fileName':'نماذج_وحدات_تدريب_البراعم_والاشبال.pdf','topic':'وحدات تدريب البراعم والأشبال','type':'مصدر إلكتروني'},
  ];

  Future<void> ensureReferenceCatalogEntries() async {
    final db = _database!;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final source in _userReferenceCatalog) {
        final fileName = source['fileName']!;
        final existing = await txn.query(
          'scientific_references',
          columns: ['id'],
          where: 'file_name = ?',
          whereArgs: [fileName],
          limit: 1,
        );
        if (existing.isNotEmpty) continue;
        final title = fileName.toLowerCase().endsWith('.pdf')
            ? fileName.substring(0, fileName.length - 4)
            : fileName;
        await txn.insert('scientific_references', {
          'title': title,
          'authors': 'بيانات المؤلف غير متحققة بعد',
          'reference_type': source['type'],
          'topic': source['topic'],
          'file_name': fileName,
          'processing_status': 'metadata_only',
          'extracted_character_count': 0,
          'review_status': 'pending_review',
          'quality_notes': 'سجل فهرسة أولي لملف موجود في مكتبة المستخدم. لم يتم إرفاق محتوى الملف أو استخراج صفحاته أو التحقق من بيانات النشر. لا يستخدم كدليل معتمد.',
          'created_at': now,
          'updated_at': now,
        });
      }
    });
  }

  Future<int> addScientificReference({
    required String title,
    required String authors,
    int? publicationYear,
    String? publisher,
    required String referenceType,
    required String topic,
    String? ageScope,
    String? wrestlingRelevance,
    String? pageRange,
    String? doi,
    String? sourceUrl,
    String? qualityNotes,
  }) async {
    if (title.trim().isEmpty || authors.trim().isEmpty || topic.trim().isEmpty) {
      throw ArgumentError('العنوان والمؤلفون والموضوع حقول مطلوبة');
    }
    const types = {'كتاب','بحث محكم','رسالة علمية','دليل/معيار رسمي','تقرير علمي','مصدر إلكتروني'};
    if (!types.contains(referenceType)) throw ArgumentError('نوع المرجع غير صحيح');
    if (publicationYear != null && (publicationYear < 1900 || publicationYear > DateTime.now().year + 1)) {
      throw ArgumentError('سنة النشر غير منطقية');
    }
    final now = DateTime.now().toIso8601String();
    return (await database).insert('scientific_references', {
      'title': title.trim(), 'authors': authors.trim(),
      'publication_year': publicationYear, 'publisher': publisher,
      'reference_type': referenceType, 'topic': topic.trim(),
      'age_scope': ageScope, 'wrestling_relevance': wrestlingRelevance,
      'page_range': pageRange, 'doi': doi, 'source_url': sourceUrl,
      'quality_notes': qualityNotes, 'review_status': 'pending_review',
      'created_at': now, 'updated_at': now,
    });
  }

  Future<void> attachScientificReferencePdf({
    required int referenceId,
    required String filePath,
    required String fileName,
    required int fileSize,
    required List<String> pageTexts,
  }) async {
    final db = await database;
    final usablePages = pageTexts.asMap().entries
        .where((entry) => entry.value.trim().isNotEmpty).toList();
    final totalChars = usablePages.fold<int>(0, (sum, entry) => sum + entry.value.length);
    await db.transaction((txn) async {
      await txn.delete('scientific_reference_pages', where: 'reference_id = ?', whereArgs: [referenceId]);
      for (final entry in usablePages) {
        await txn.insert('scientific_reference_pages', {
          'reference_id': referenceId, 'page_number': entry.key + 1, 'page_text': entry.value,
        });
      }
      await txn.update('scientific_references', {
        'file_path': filePath, 'file_name': fileName, 'file_size': fileSize,
        'processing_status': totalChars > 0 ? 'indexed' : 'needs_ocr',
        'extracted_character_count': totalChars,
        'updated_at': DateTime.now().toIso8601String(),
      }, where: 'id = ?', whereArgs: [referenceId]);
    });
  }

  Future<List<Map<String, Object?>>> getScientificReferencePages(int referenceId) async {
    return (await database).query(
      'scientific_reference_pages',
      columns: ['page_number', 'page_text'],
      where: 'reference_id = ?',
      whereArgs: [referenceId],
      orderBy: 'page_number ASC',
    );
  }

  Future<List<Map<String, Object?>>> getReferencePageMatches(int referenceId, String query) async {
    final term = query.trim();
    if (term.isEmpty) return [];
    return (await database).query('scientific_reference_pages',
      columns: ['page_number', 'page_text'],
      where: 'reference_id = ? AND page_text LIKE ?',
      whereArgs: [referenceId, '%$term%'], orderBy: 'page_number');
  }

  Future<List<Map<String, Object?>>> getScientificReferences({
    String? search,
    String? reviewStatus,
    String? topic,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (search != null && search.trim().isNotEmpty) {
      final q = '%${search.trim()}%';
      where.add('(title LIKE ? OR authors LIKE ? OR topic LIKE ? OR publisher LIKE ? OR id IN (SELECT reference_id FROM scientific_reference_pages WHERE page_text LIKE ?))');
      args.addAll([q,q,q,q,q]);
    }
    if (reviewStatus != null && reviewStatus != 'الكل') {
      where.add('review_status = ?');
      args.add(reviewStatus);
    }
    if (topic != null && topic != 'كل الموضوعات') {
      where.add('topic = ?');
      args.add(topic);
    }
    return (await database).query('scientific_references',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'publication_year DESC, title COLLATE NOCASE ASC');
  }

  Future<int> updateScientificReferenceStatus(
    int id, {required String reviewStatus, String? qualityNotes}
  ) async {
    const allowed = {'pending_review','source_verified','approved','rejected'};
    if (!allowed.contains(reviewStatus)) throw ArgumentError('حالة المرجع غير صحيحة');
    final db = await database;
    final rows = await db.query('scientific_references',
      where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) throw StateError('المرجع غير موجود');
    final item = rows.first;
    if (reviewStatus == 'approved') {
      if (item['review_status'] != 'source_verified') {
        throw StateError('يجب التحقق من المصدر أولاً قبل اعتماده');
      }
      if ((item['authors'] as String).trim().isEmpty ||
          (item['title'] as String).trim().isEmpty ||
          (item['publication_year'] == null && (item['source_url'] == null || (item['source_url'] as String).trim().isEmpty))) {
        throw StateError('بيانات المرجع غير مكتملة');
      }
    }
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final changed = await txn.update('scientific_references', {
        'review_status': reviewStatus,
        'quality_notes': qualityNotes ?? item['quality_notes'],
        'updated_at': now,
      }, where: 'id = ?', whereArgs: [id]);
      // A knowledge rule cannot remain approved when one of its cited
      // references is downgraded or rejected.
      if (item['review_status'] == 'approved' && reviewStatus != 'approved') {
        final linkedRules = await txn.rawQuery(
          "SELECT DISTINCT k.id FROM knowledge_rules k " +
          "JOIN knowledge_rule_sources s ON s.rule_id = k.id " +
          "WHERE s.reference_id = ? AND k.review_status = 'approved'",
          [id],
        );
        for (final linked in linkedRules) {
          final ruleId = linked['id'] as int;
          await txn.update('knowledge_rules', {
            'review_status': 'draft',
            'approved_by': null,
            'approved_at': null,
            'review_notes': 'أُلغي اعتماد القاعدة لأن المرجع الداعم أصبح: $reviewStatus',
            'updated_at': now,
          }, where: 'id = ?', whereArgs: [ruleId]);
          await txn.insert('knowledge_rule_change_log', {
            'rule_id': ruleId,
            'action': 'source_status_changed_approval_revoked',
            'changed_by': 'النظام',
            'change_reason': 'تغيير حالة المرجع رقم $id من معتمد إلى $reviewStatus',
            'created_at': now,
          });
          await txn.insert('knowledge_rule_reviews', {
            'rule_id': ruleId,
            'action': 'draft',
            'reviewer': 'النظام',
            'notes': 'أُلغي اعتماد القاعدة تلقائيًا بعد تغيير حالة المرجع الداعم.',
            'created_at': now,
          });
        }
      }
      return changed;
    });
  }


  /// Knowledge rules are stored separately from references and exercises.
  /// Approval requires at least one approved reference with an exact page/section.
  Future<int> linkApprovedKnowledgeRuleToExercise({
    required int exerciseId,
    required int ruleId,
    String? coachNote,
  }) async {
    final db = await database;
    final exercises = await db.query('exercise_library',
      columns: ['id'], where: "id = ? AND review_status = 'coach_approved'",
      whereArgs: [exerciseId], limit: 1);
    if (exercises.isEmpty) throw StateError('يجب اعتماد التدريب من المدرب أولاً');
    final rules = await db.query('knowledge_rules',
      columns: ['id'], where: "id = ? AND review_status = 'approved'",
      whereArgs: [ruleId], limit: 1);
    if (rules.isEmpty) throw StateError('لا يمكن ربط التدريب إلا بقاعدة علمية معتمدة');
    final now = DateTime.now().toIso8601String();
    return db.insert('exercise_knowledge_links', {
      'exercise_id': exerciseId, 'rule_id': ruleId,
      'coach_note': coachNote?.trim(), 'created_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<List<Map<String, Object?>>> getExerciseKnowledgeLinks(int exerciseId) async =>
      (await database).rawQuery('''
        SELECT l.id AS link_id, l.coach_note, l.created_at,
               k.id AS rule_id, k.title, k.rule_text, k.domain,
               k.application_conditions, k.cautions, k.age_group,
               k.wrestling_style, k.evidence_level,
               ks.source_page, r.title AS reference_title,
               r.authors AS reference_authors,
               r.publication_year AS reference_year,
               r.publisher AS reference_publisher,
               r.doi AS reference_doi, r.source_url AS reference_url
        FROM exercise_knowledge_links l
        JOIN knowledge_rules k ON k.id = l.rule_id
        LEFT JOIN knowledge_rule_sources ks ON ks.rule_id = k.id
        LEFT JOIN scientific_references r ON r.id = ks.reference_id
        WHERE l.exercise_id = ? AND k.review_status = 'approved'
        ORDER BY k.domain, k.title
      ''', [exerciseId]);

  Future<int> unlinkKnowledgeRuleFromExercise(int linkId) async =>
      (await database).delete('exercise_knowledge_links',
        where: 'id = ?', whereArgs: [linkId]);

  Future<int> addKnowledgeRule({
    required String title,
    required String ruleText,
    required String domain,
    required int referenceId,
    required String sourcePage,
    String? targetCapacity,
    String ageGroup = 'براعم وناشئون',
    String wrestlingStyle = 'كلاهما',
    String? applicationConditions,
    String? cautions,
    String evidenceLevel = 'غير محدد',
    String? evidenceNote,
  }) async {
    if (title.trim().isEmpty || ruleText.trim().isEmpty || domain.trim().isEmpty) {
      throw ArgumentError('عنوان القاعدة ونصها ومجالها مطلوبة');
    }
    if (sourcePage.trim().isEmpty) throw ArgumentError('رقم الصفحة أو القسم مطلوب');
    if (!{'حرة','رومانية','كلاهما'}.contains(wrestlingStyle)) {
      throw ArgumentError('أسلوب المصارعة غير صحيح');
    }
    final db = await database;
    final refs = await db.query('scientific_references',
      where: "id = ? AND review_status = 'approved'",
      whereArgs: [referenceId], limit: 1);
    if (refs.isEmpty) throw StateError('لا يمكن ربط القاعدة إلا بمرجع علمي معتمد');
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final id = await txn.insert('knowledge_rules', {
        'title': title.trim(), 'rule_text': ruleText.trim(), 'domain': domain.trim(),
        'target_capacity': targetCapacity?.trim(), 'age_group': ageGroup,
        'wrestling_style': wrestlingStyle,
        'application_conditions': applicationConditions?.trim(),
        'cautions': cautions?.trim(), 'evidence_level': evidenceLevel,
        'review_status': 'draft', 'created_at': now, 'updated_at': now,
      });
      await txn.insert('knowledge_rule_sources', {
        'rule_id': id, 'reference_id': referenceId,
        'source_page': sourcePage.trim(), 'evidence_note': evidenceNote?.trim(),
      });
      return id;
    });
  }

  Future<List<Map<String, Object?>>> getKnowledgeRules({
    String? search, String? reviewStatus, String? domain,
    String? ageGroup, String? wrestlingStyle,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (search != null && search.trim().isNotEmpty) {
      final q = '%${search.trim()}%';
      where.add('(k.title LIKE ? OR k.rule_text LIKE ? OR k.domain LIKE ? OR k.target_capacity LIKE ?)');
      args.addAll([q,q,q,q]);
    }
    if (reviewStatus != null && reviewStatus != 'الكل') {
      where.add('k.review_status = ?'); args.add(reviewStatus);
    }
    // An approved rule is visible to coaches only while at least one linked
    // source remains approved and cites a specific page or section.
    if (reviewStatus == 'approved') {
      where.add('''EXISTS (
        SELECT 1
        FROM knowledge_rule_sources valid_source
        JOIN scientific_references valid_reference
          ON valid_reference.id = valid_source.reference_id
        WHERE valid_source.rule_id = k.id
          AND valid_reference.review_status = 'approved'
          AND TRIM(valid_source.source_page) <> ''
      )''');
    }
    if (domain != null && domain != 'الكل') {
      where.add('k.domain = ?'); args.add(domain);
    }
    if (ageGroup != null && ageGroup != 'كل الفئات') {
      if (ageGroup == 'براعم وناشئون') {
        where.add("k.age_group IN ('براعم','ناشئون','براعم وناشئون')");
      } else {
        where.add("(k.age_group = ? OR k.age_group = 'براعم وناشئون')");
        args.add(ageGroup);
      }
    }
    if (wrestlingStyle != null && wrestlingStyle != 'كلاهما') {
      where.add("(k.wrestling_style = ? OR k.wrestling_style = 'كلاهما')");
      args.add(wrestlingStyle);
    }
    return (await database).rawQuery('''
      SELECT k.*, COUNT(ks.id) AS source_count
      FROM knowledge_rules k
      LEFT JOIN knowledge_rule_sources ks ON ks.rule_id = k.id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      GROUP BY k.id
      ORDER BY k.updated_at DESC, k.id DESC
    ''', args);
  }

  Future<List<Map<String, Object?>>> getKnowledgeRuleSources(int ruleId) async =>
      (await database).rawQuery('''
        SELECT ks.*, r.title AS reference_title, r.authors, r.publication_year,
               r.review_status AS reference_status
        FROM knowledge_rule_sources ks
        JOIN scientific_references r ON r.id = ks.reference_id
        WHERE ks.rule_id = ? ORDER BY ks.id
      ''', [ruleId]);

  /// Saves the previous approved content, then invalidates approval on any substantive edit.
  Future<int> reviseKnowledgeRule({
    required int id,
    required String title,
    required String ruleText,
    required String domain,
    required String applicationConditions,
    required String changedBy,
    required String changeReason,
    String? targetCapacity,
    String? ageGroup,
    String? wrestlingStyle,
    String? cautions,
    String? evidenceLevel,
  }) async {
    if (changedBy.trim().isEmpty) throw ArgumentError('اسم من أجرى التعديل مطلوب');
    if (changeReason.trim().isEmpty) throw ArgumentError('سبب التعديل مطلوب');
    if (title.trim().isEmpty || ruleText.trim().isEmpty || domain.trim().isEmpty ||
        applicationConditions.trim().isEmpty) {
      throw ArgumentError('العنوان ونص القاعدة والمجال وشروط التطبيق مطلوبة');
    }
    if (!{'حرة','رومانية','كلاهما'}.contains(wrestlingStyle ?? 'كلاهما')) {
      throw ArgumentError('أسلوب المصارعة غير صحيح');
    }
    final db = await database;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final rows = await txn.query('knowledge_rules',
        where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) throw StateError('القاعدة غير موجودة');
      final old = rows.first;
      final changed = title.trim() != old['title'] ||
          ruleText.trim() != old['rule_text'] ||
          domain.trim() != old['domain'] ||
          (targetCapacity?.trim() ?? '') != (old['target_capacity']?.toString() ?? '') ||
          (ageGroup ?? old['age_group']) != old['age_group'] ||
          (wrestlingStyle ?? old['wrestling_style']) != old['wrestling_style'] ||
          applicationConditions.trim() != (old['application_conditions']?.toString() ?? '') ||
          (cautions?.trim() ?? '') != (old['cautions']?.toString() ?? '') ||
          (evidenceLevel ?? old['evidence_level']) != old['evidence_level'];
      if (!changed) return 0;

      await txn.insert('knowledge_rule_versions', {
        'rule_id': id,
        'title': old['title'], 'rule_text': old['rule_text'],
        'domain': old['domain'], 'target_capacity': old['target_capacity'],
        'age_group': old['age_group'], 'wrestling_style': old['wrestling_style'],
        'application_conditions': old['application_conditions'],
        'cautions': old['cautions'], 'evidence_level': old['evidence_level'],
        'previous_review_status': old['review_status'],
        'previous_approved_by': old['approved_by'],
        'previous_approved_at': old['approved_at'],
        'changed_by': changedBy.trim(), 'change_reason': changeReason.trim(),
        'created_at': now,
      });
      await txn.update('knowledge_rules', {
        'title': title.trim(), 'rule_text': ruleText.trim(),
        'domain': domain.trim(), 'target_capacity': targetCapacity?.trim(),
        'age_group': ageGroup ?? old['age_group'],
        'wrestling_style': wrestlingStyle ?? old['wrestling_style'],
        'application_conditions': applicationConditions.trim(),
        'cautions': cautions?.trim(),
        'evidence_level': evidenceLevel ?? old['evidence_level'],
        'review_status': 'draft', 'approved_by': null, 'approved_at': null,
        'review_notes': 'أُلغي الاعتماد السابق بسبب تعديل المحتوى: ${changeReason.trim()}',
        'updated_at': now,
      }, where: 'id = ?', whereArgs: [id]);
      await txn.insert('knowledge_rule_change_log', {
        'rule_id': id, 'action': 'content_edited_approval_revoked',
        'changed_by': changedBy.trim(), 'change_reason': changeReason.trim(),
        'created_at': now,
      });
      await txn.insert('knowledge_rule_reviews', {
        'rule_id': id, 'action': 'draft', 'reviewer': changedBy.trim(),
        'notes': 'إلغاء الاعتماد السابق وإعادة القاعدة إلى المسودة بعد تعديل المحتوى: ${changeReason.trim()}',
        'created_at': now,
      });
      return 1;
    });
  }

  Future<List<Map<String, Object?>>> getKnowledgeRuleVersions(int ruleId) async =>
      (await database).query('knowledge_rule_versions',
        where: 'rule_id = ?', whereArgs: [ruleId],
        orderBy: 'created_at DESC, id DESC');

  Future<List<Map<String, Object?>>> getKnowledgeRuleChangeLog(int ruleId) async =>
      (await database).query('knowledge_rule_change_log',
        where: 'rule_id = ?', whereArgs: [ruleId],
        orderBy: 'created_at DESC, id DESC');

  Future<int> updateKnowledgeRuleStatus(
    int id, {required String reviewStatus, required String reviewer, String? notes}
  ) async {
    const allowed = {'draft','pending_review','approved','rejected'};
    if (!allowed.contains(reviewStatus)) throw ArgumentError('حالة القاعدة غير صحيحة');
    if (reviewer.trim().isEmpty) throw ArgumentError('اسم المراجع مطلوب');
    final db = await database;
    final rules = await db.query('knowledge_rules',
      where: 'id = ?', whereArgs: [id], limit: 1);
    if (rules.isEmpty) throw StateError('القاعدة غير موجودة');
    if (reviewStatus == 'approved') {
      final sources = await getKnowledgeRuleSources(id);
      if (sources.isEmpty || sources.any((s) =>
          s['reference_status'] != 'approved' ||
          (s['source_page']?.toString().trim().isEmpty ?? true))) {
        throw StateError('اعتماد القاعدة يتطلب مرجعًا معتمدًا ورقم صفحة/قسم محددًا');
      }
      if ((rules.first['rule_text']?.toString().trim().isEmpty ?? true) ||
          (rules.first['application_conditions']?.toString().trim().isEmpty ?? true)) {
        throw StateError('يجب توضيح نص القاعدة وشروط تطبيقها قبل الاعتماد');
      }
    }
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final changed = await txn.update('knowledge_rules', {
        'review_status': reviewStatus,
        'review_notes': notes?.trim(),
        'approved_by': reviewStatus == 'approved' ? reviewer.trim() : null,
        'approved_at': reviewStatus == 'approved' ? now : null,
        'updated_at': now,
      }, where: 'id = ?', whereArgs: [id]);
      if (changed > 0) {
        await txn.insert('knowledge_rule_reviews', {
          'rule_id': id,
          'action': reviewStatus,
          'reviewer': reviewer.trim(),
          'notes': notes?.trim(),
          'created_at': now,
        });
      }
      return changed;
    });
  }

  Future<List<Map<String, Object?>>> getKnowledgeRuleReviews(int ruleId) async =>
      (await database).query('knowledge_rule_reviews',
        where: 'rule_id = ?', whereArgs: [ruleId],
        orderBy: 'created_at DESC, id DESC');

  /// New entries remain unreviewed until a coach verifies the source and content.
  Future<int> addExerciseLibraryEntry({
    required String exerciseName, required String category,
    String? description, String? executionSteps, String? targetCapacities,
    String ageGroup = 'براعم وناشئون', String wrestlingStyle = 'كلاهما',
    String? equipment, String? dosageNotes, String? safetyNotes,
    String? sourceTitle, String? sourceAuthor, int? sourceYear,
    String? sourcePage, String? sourceUrl, String? coachNotes,
    String? wrestlingSituation, String? technicalFocus, String? commonErrors,
    String? progression, String? regression, String? contraindications,
  }) async {
    const categories = {'قدرات بدنية عامة','قدرات بدنية خاصة','تدريبات وظيفية','مهارات فنية','تدريبات تكتيكية','استشفاء ووقاية'};
    if (!categories.contains(category)) throw ArgumentError('تصنيف التدريب غير صحيح');
    if (exerciseName.trim().isEmpty) throw ArgumentError('اسم التدريب مطلوب');
    final now = DateTime.now().toIso8601String();
    return (await database).insert('exercise_library', {
      'exercise_name': exerciseName.trim(), 'category': category,
      'description': description, 'execution_steps': executionSteps,
      'target_capacities': targetCapacities, 'age_group': ageGroup,
      'wrestling_style': wrestlingStyle, 'equipment': equipment,
      'dosage_notes': dosageNotes, 'safety_notes': safetyNotes,
      'source_title': sourceTitle, 'source_author': sourceAuthor,
      'source_year': sourceYear, 'source_page': sourcePage,
      'source_url': sourceUrl, 'review_status': 'needs_review',
      'coach_notes': coachNotes,
      'wrestling_situation': wrestlingSituation,
      'technical_focus': technicalFocus,
      'common_errors': commonErrors,
      'progression': progression,
      'regression': regression,
      'contraindications': contraindications,
      'created_at': now, 'updated_at': now,
    });
  }

  Future<List<Map<String, Object?>>> getExerciseLibrary({
    String? category, String? wrestlingStyle, String? ageGroup,
    String? reviewStatus, String? search,
    bool approvedOnly = false,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (category != null) { where.add('category = ?'); args.add(category); }
    if (ageGroup != null && ageGroup != 'كل الفئات') {
      if (ageGroup == 'براعم وناشئون') {
        where.add('age_group IN (?, ?, ?)');
        args.addAll(['براعم', 'ناشئون', 'براعم وناشئون']);
      } else {
        where.add("(age_group = ? OR age_group = 'براعم وناشئون')");
        args.add(ageGroup);
      }
    }
    const reviewStatuses = {
      'يحتاج إلى مراجعة': 'needs_review',
      'تم التحقق من المصدر': 'source_verified',
      'اعتماد المدرب': 'coach_approved',
    };
    if (reviewStatus != null && reviewStatus != 'الكل') {
      final value = reviewStatuses[reviewStatus];
      if (value == null) throw ArgumentError('حالة المراجعة غير صحيحة');
      where.add('review_status = ?');
      args.add(value);
    }
    if (approvedOnly) { where.add("review_status = 'coach_approved'"); }
    if (wrestlingStyle != null && wrestlingStyle != 'كلاهما') {
      where.add("(wrestling_style = ? OR wrestling_style = 'كلاهما')");
      args.add(wrestlingStyle);
    }
    if (search != null && search.trim().isNotEmpty) {
      where.add('(exercise_name LIKE ? OR description LIKE ? OR target_capacities LIKE ?)');
      final q = '%' + search.trim() + '%'; args.addAll([q,q,q]);
    }
    return (await database).query('exercise_library',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'category ASC, exercise_name COLLATE NOCASE ASC');
  }

  Future<int> updateExerciseReviewStatus(int id, {
    required String reviewStatus, required String reviewerName,
    String? coachNotes,
  }) async {
    const allowed = {'needs_review','source_verified','coach_approved'};
    if (!allowed.contains(reviewStatus)) throw ArgumentError('حالة المراجعة غير صحيحة');
    if (reviewerName.trim().isEmpty) throw ArgumentError('اسم المراجع / المدرب مطلوب');
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query('exercise_library',
        columns: [
          'source_title','source_author','source_year','source_page',
          'execution_steps','target_capacities','wrestling_situation',
          'technical_focus','safety_notes','review_status',
        ],
        where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) throw StateError('التدريب غير موجود');
      final source = rows.first;
      if (reviewStatus == 'source_verified' || reviewStatus == 'coach_approved') {
        const requiredSource = <String>['source_title','source_author','source_page'];
        final missingSource = requiredSource.where((key) =>
          source[key]?.toString().trim().isNotEmpty != true).toList();
        if (source['source_year'] == null) missingSource.add('source_year');
        if (missingSource.isNotEmpty) {
          throw StateError('لا يمكن التحقق من مصدر التدريب قبل استكمال العنوان والمؤلف وسنة النشر ورقم الصفحة أو القسم بدقة');
        }
      }
      if (reviewStatus == 'coach_approved') {
        if (source['review_status'] != 'source_verified') {
          throw StateError('يجب التحقق من المصدر أولاً ثم اعتماد التدريب من المدرب');
        }
        const requiredContent = <String>[
          'execution_steps','target_capacities','wrestling_situation',
          'technical_focus','safety_notes',
        ];
        final missingContent = requiredContent.where((key) =>
          source[key]?.toString().trim().isNotEmpty != true).toList();
        if (missingContent.isNotEmpty) {
          throw StateError('لا يمكن اعتماد التدريب قبل استكمال خطوات الأداء، والقدرات المستهدفة، والموقف المصارعي، والتركيز الفني، وملاحظات السلامة');
        }
      }
      final now = DateTime.now().toIso8601String();
      final previousStatus = source['review_status']?.toString() ?? 'needs_review';
      final changed = await txn.update('exercise_library', {
        'review_status': reviewStatus, 'coach_notes': coachNotes,
        'updated_at': now,
      }, where: 'id = ?', whereArgs: [id]);
      if (changed > 0) {
        await txn.insert('exercise_review_history', {
          'exercise_id': id,
          'reviewer_name': reviewerName.trim(),
          'previous_status': previousStatus,
          'new_status': reviewStatus,
          'reviewed_at': now,
          'source_title': source['source_title'],
          'source_author': source['source_author'],
          'source_year': source['source_year'],
          'source_page': source['source_page'],
          'coach_notes': coachNotes,
        });
      }
      return changed;
    });
  }

  Future<List<Map<String, Object?>>> getExerciseReviewHistory(int exerciseId) async {
    return (await database).query(
      'exercise_review_history',
      where: 'exercise_id = ?',
      whereArgs: [exerciseId],
      orderBy: 'reviewed_at DESC, id DESC',
    );
  }

  Future<int> updateExerciseLibraryEntry(int id, {
    required String exerciseName, required String category,
    String? description, String? executionSteps, String? targetCapacities,
    String? wrestlingSituation, String? technicalFocus, String? commonErrors,
    String? progression, String? regression, String? contraindications,
    String ageGroup = 'براعم وناشئون', String wrestlingStyle = 'كلاهما',
    String? equipment, String? dosageNotes, String? safetyNotes,
    String? sourceTitle, String? sourceAuthor, int? sourceYear,
    String? sourcePage, String? sourceUrl,
  }) async {
    if (exerciseName.trim().isEmpty) throw ArgumentError('اسم التدريب مطلوب');
    final allowed = {'قدرات بدنية عامة','قدرات بدنية خاصة','تدريبات وظيفية','مهارات فنية','تدريبات تكتيكية','استشفاء ووقاية'};
    if (!allowed.contains(category)) throw ArgumentError('تصنيف التدريب غير صحيح');
    final db = await database;
    return db.transaction((txn) async {
      final changed = await txn.update('exercise_library', {
        'exercise_name': exerciseName.trim(), 'category': category,
        'description': description, 'execution_steps': executionSteps,
        'target_capacities': targetCapacities,
        'age_group': ageGroup, 'wrestling_style': wrestlingStyle,
        'wrestling_situation': wrestlingSituation, 'technical_focus': technicalFocus,
        'common_errors': commonErrors, 'progression': progression,
        'regression': regression, 'contraindications': contraindications,
        'equipment': equipment, 'dosage_notes': dosageNotes, 'safety_notes': safetyNotes,
        'source_title': sourceTitle, 'source_author': sourceAuthor,
        'source_year': sourceYear, 'source_page': sourcePage, 'source_url': sourceUrl,
        'review_status': 'needs_review',
        'updated_at': DateTime.now().toIso8601String(),
      }, where: 'id = ?', whereArgs: [id]);

      if (changed > 0) {
        final linkedRows = await txn.query('session_exercises',
          columns: ['session_id'], where: 'exercise_id = ?', whereArgs: [id],
          orderBy: 'session_id ASC');
        final affectedSessionIds = linkedRows
          .map((row) => row['session_id'] as int).toSet();
        for (final sessionId in affectedSessionIds) {
          await _invalidateSessionReview(txn, sessionId);
        }
      }
      return changed;
    });
  }

  Future<int> addExerciseToSession({
    required int sessionId, required int exerciseId, required int orderIndex,
    String? objectiveLink, int? sets, String? reps, int? workSeconds,
    int? restSeconds, String? intensity, String? coachNotes,
  }) async {
    final db = await database;
    final exercise = await db.query('exercise_library',
      columns: ['id','review_status'], where: 'id = ?', whereArgs: [exerciseId], limit: 1);
    if (exercise.isEmpty || exercise.first['review_status'] != 'coach_approved') {
      throw StateError('لا يمكن ربط تدريب بالوحدة قبل اعتماد المدرب له');
    }
    return db.transaction((txn) async {
      final result = await txn.insert('session_exercises', {
        'session_id': sessionId, 'exercise_id': exerciseId, 'order_index': orderIndex,
        'objective_link': objectiveLink, 'sets': sets, 'reps': reps,
        'work_seconds': workSeconds, 'rest_seconds': restSeconds,
        'intensity': intensity, 'coach_notes': coachNotes,
        'created_at': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await _invalidateSessionReview(txn, sessionId);
      return result;
    });
  }

  Future<List<Map<String, Object?>>> getSessionExercises(int sessionId) async =>
      (await database).rawQuery('''
        SELECT se.*, e.exercise_name, e.category, e.wrestling_style,
               e.wrestling_situation, e.technical_focus, e.execution_steps,
               e.dosage_notes, e.safety_notes, e.source_title, e.source_author,
               e.source_year, e.source_page,
               (SELECT GROUP_CONCAT(a.name, '، ')
                FROM session_exercise_athlete_assignments sea
                JOIN athletes a ON a.id = sea.athlete_id
                WHERE sea.session_exercise_id = se.id) AS individual_athlete_names
        FROM session_exercises se
        JOIN exercise_library e ON e.id = se.exercise_id
        WHERE se.session_id = ?
        ORDER BY se.order_index ASC, se.id ASC
      ''', [sessionId]);

  /// Assigns an already approved unit exercise to specific athletes using
  /// their coach-selected individual objectives in the same program.
  /// Passing an empty map clears all individual assignments and makes the
  /// exercise shared again.
  Future<void> setSessionExerciseAthleteAssignments(
    int sessionExerciseId,
    Map<int, String> objectivesByAthlete,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      final linked = await txn.rawQuery('''
        SELECT se.id, se.session_id, s.program_id, e.review_status
        FROM session_exercises se
        JOIN training_sessions s ON s.id = se.session_id
        JOIN exercise_library e ON e.id = se.exercise_id
        WHERE se.id = ? LIMIT 1
      ''', [sessionExerciseId]);
      if (linked.isEmpty) throw StateError('التدريب المرتبط بالوحدة غير موجود');
      final row = linked.first;
      if (row['review_status'] != 'coach_approved') {
        throw StateError('لا يمكن تخصيص تدريب غير معتمد من المدرب');
      }
      final sessionId = row['session_id'] as int;
      final programId = row['program_id'] as int;

      for (final entry in objectivesByAthlete.entries) {
        final objective = entry.value.trim();
        if (objective.isEmpty) throw ArgumentError('حدد هدفًا فرديًا لكل مصارع مختار');
        final valid = await txn.rawQuery('''
          SELECT 1
          FROM training_program_athletes pa
          JOIN program_athlete_objectives po
            ON po.program_id = pa.program_id AND po.athlete_id = pa.athlete_id
          WHERE pa.program_id = ? AND pa.athlete_id = ?
            AND po.capacity_name = ? LIMIT 1
        ''', [programId, entry.key, objective]);
        if (valid.isEmpty) {
          throw StateError('الهدف الفردي المحدد غير مسجل لهذا المصارع في البرنامج');
        }
      }

      await txn.delete('session_exercise_athlete_assignments',
        where: 'session_exercise_id = ?', whereArgs: [sessionExerciseId]);
      final now = DateTime.now().toIso8601String();
      for (final entry in objectivesByAthlete.entries) {
        await txn.insert('session_exercise_athlete_assignments', {
          'session_exercise_id': sessionExerciseId,
          'session_id': sessionId,
          'program_id': programId,
          'athlete_id': entry.key,
          'objective_name': entry.value.trim(),
          'assignment_source': 'coach',
          'created_at': now,
        });
      }
      await _invalidateSessionReview(txn, sessionId);
    });
  }

  Future<List<Map<String, Object?>>> getSessionExerciseAthleteAssignments(
    int sessionExerciseId,
  ) async => (await database).rawQuery('''
    SELECT sea.*, a.name AS athlete_name
    FROM session_exercise_athlete_assignments sea
    JOIN athletes a ON a.id = sea.athlete_id
    WHERE sea.session_exercise_id = ?
    ORDER BY a.name COLLATE NOCASE
  ''', [sessionExerciseId]);

  Future<int> updateSessionExercise(int id, {
    required String objectiveLink, int? sets, String? reps,
    int? workSeconds, int? restSeconds, String? intensity,
    String? coachNotes,
  }) async {
    if ((sets != null && sets < 1) ||
        (restSeconds != null && restSeconds < 0) ||
        (workSeconds != null && workSeconds < 1)) {
      throw ArgumentError('تحقق من المجموعات وأزمنة العمل والراحة');
    }
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query('session_exercises', columns: ['session_id'], where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) return 0;
      final result = await txn.update('session_exercises', {
        'objective_link': objectiveLink.trim(), 'sets': sets, 'reps': reps?.trim(),
        'work_seconds': workSeconds, 'rest_seconds': restSeconds,
        'intensity': intensity?.trim(), 'coach_notes': coachNotes?.trim(),
      }, where: 'id = ?', whereArgs: [id]);
      await _invalidateSessionReview(txn, rows.first['session_id'] as int);
      return result;
    });
  }

  Future<void> moveSessionExercise(int sessionId, int fromIndex, int toIndex) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('session_exercises',
        columns: ['id'], where: 'session_id = ?',
        whereArgs: [sessionId], orderBy: 'order_index ASC, id ASC');
      if (fromIndex < 0 || fromIndex >= rows.length || toIndex < 0 || toIndex >= rows.length) return;
      final ids = rows.map((r) => r['id'] as int).toList();
      final moved = ids.removeAt(fromIndex);
      ids.insert(toIndex, moved);
      for (var i = 0; i < ids.length; i++) {
        await txn.update('session_exercises', {'order_index': i},
          where: 'id = ?', whereArgs: [ids[i]]);
      }
      await _invalidateSessionReview(txn, sessionId);
    });
  }

  Future<int> removeExerciseFromSession(int id) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query('session_exercises', columns: ['session_id'], where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) return 0;
      final result = await txn.delete('session_exercises', where: 'id = ?', whereArgs: [id]);
      await _invalidateSessionReview(txn, rows.first['session_id'] as int);
      return result;
    });
  }

  Future<int> deleteExerciseLibraryEntry(int id) async {
    final db = await database;
    final linked = await db.query('session_exercises', columns: ['id'],
      where: 'exercise_id = ?', whereArgs: [id], limit: 1);
    if (linked.isNotEmpty) throw StateError('لا يمكن حذف تدريب مرتبط بوحدة تدريبية؛ أزله من الوحدات أولاً');
    return db.delete('exercise_library', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> addTrainingProgram({required String name, required String startDate, String? season, String? endDate, String? objective}) async {
    return (await database).insert('training_programs', {
      'name': name.trim(), 'season': season, 'start_date': startDate,
      'end_date': endDate, 'objective': objective, 'status': 'نشط',
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> getTrainingPrograms() async =>
      (await database).query('training_programs', orderBy: 'start_date DESC, id DESC');

  /// Replaces the athlete roster attached to a program in one transaction.
  Future<void> setTrainingProgramAthletes(int programId, List<int> athleteIds) async {
    final db = await database;
    await db.transaction((txn) async {
      final program = await txn.query('training_programs', columns: ['id'],
        where: 'id = ?', whereArgs: [programId], limit: 1);
      if (program.isEmpty) throw StateError('البرنامج غير موجود');

      final uniqueIds = athleteIds.toSet().toList()..sort();
      for (final athleteId in uniqueIds) {
        final athlete = await txn.query('athletes', columns: ['id'],
          where: 'id = ?', whereArgs: [athleteId], limit: 1);
        if (athlete.isEmpty) throw StateError('أحد المصارعين المحددين غير موجود');
      }
      final existingRows = await txn.query('training_program_athletes',
        columns: ['athlete_id'], where: 'program_id = ?', whereArgs: [programId]);
      final existingIds = existingRows.map((row) => row['athlete_id'] as int).toList()..sort();
      if (existingIds.length == uniqueIds.length &&
          existingIds.asMap().entries.every((entry) => entry.value == uniqueIds[entry.key])) {
        return;
      }

      await txn.delete('training_program_athletes',
        where: 'program_id = ?', whereArgs: [programId]);
      for (final athleteId in uniqueIds) {
        await txn.insert('training_program_athletes', {
          'program_id': programId,
          'athlete_id': athleteId,
          'created_at': DateTime.now().toIso8601String(),
        });
      }
      await _invalidateProgramReview(txn, programId,
        reason: 'تغيير قائمة المصارعين المرتبطين بالبرنامج التدريبي؛ يلزم إعادة مراجعة واعتماد البرنامج');
    });
  }


  /// Saves coach-selected individual development objectives for athletes
  /// already linked to this shared program. Empty selections remove prior
  /// individual objectives for the program.
  Future<void> setProgramAthleteObjectives(
    int programId,
    Map<int, List<String>> objectivesByAthlete,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      final program = await txn.query('training_programs',
        columns: ['id'], where: 'id = ?', whereArgs: [programId], limit: 1);
      if (program.isEmpty) throw StateError('البرنامج غير موجود');

      final linkedRows = await txn.query('training_program_athletes',
        columns: ['athlete_id'], where: 'program_id = ?', whereArgs: [programId]);
      final linkedIds = linkedRows.map((row) => row['athlete_id'] as int).toSet();
      for (final athleteId in objectivesByAthlete.keys) {
        if (!linkedIds.contains(athleteId)) {
          throw StateError('لا يمكن ربط هدف فردي بمصارع غير مرتبط بالبرنامج');
        }
      }

      await txn.delete('program_athlete_objectives',
        where: 'program_id = ?', whereArgs: [programId]);
      final now = DateTime.now().toIso8601String();
      for (final entry in objectivesByAthlete.entries) {
        final uniqueNames = entry.value.map((name) => name.trim())
          .where((name) => name.isNotEmpty).toSet();
        for (final name in uniqueNames) {
          await txn.insert('program_athlete_objectives', {
            'program_id': programId,
            'athlete_id': entry.key,
            'capacity_name': name,
            'selection_source': 'coach',
            'selection_reason': 'هدف فردي اختاره المدرب بعد مراجعة بيانات المصارع',
            'created_at': now,
          });
        }
      }
      await _invalidateProgramReview(txn, programId,
        reason: 'تحديث الأهداف الفردية للمصارعين؛ يلزم إعادة مراجعة واعتماد البرنامج');
    });
  }

  Future<List<Map<String, Object?>>> getProgramAthleteObjectives(int programId) async =>
      (await database).rawQuery('''
        SELECT pao.*, a.name AS athlete_name
        FROM program_athlete_objectives pao
        JOIN athletes a ON a.id = pao.athlete_id
        WHERE pao.program_id = ?
        ORDER BY a.name COLLATE NOCASE, pao.capacity_name COLLATE NOCASE
      ''', [programId]);

  Future<List<Map<String, Object?>>> getTrainingProgramsForAthlete(int athleteId) async =>
      (await database).rawQuery('''
        SELECT p.*
        FROM training_programs p
        INNER JOIN training_program_athletes pa ON pa.program_id = p.id
        WHERE pa.athlete_id = ?
        ORDER BY p.start_date DESC, p.id DESC
      ''', [athleteId]);

  Future<List<Map<String, Object?>>> getTrainingProgramAthletes(int programId) async =>
      (await database).rawQuery('''
        SELECT a.*, t.name AS team_name
        FROM training_program_athletes pa
        JOIN athletes a ON a.id = pa.athlete_id
        LEFT JOIN teams t ON t.id = a.team_id
        WHERE pa.program_id = ?
        ORDER BY a.name COLLATE NOCASE
      ''', [programId]);

  Future<int> updateTrainingProgram(
    int id, {required String name, String? season, required String startDate,
    String? endDate, required String objective}
  ) async {
    if (name.trim().isEmpty || objective.trim().isEmpty) {
      throw ArgumentError('اسم البرنامج والهدف العام مطلوبان');
    }
    if (endDate != null && DateTime.parse(endDate).isBefore(DateTime.parse(startDate))) {
      throw ArgumentError('تاريخ نهاية البرنامج لا يسبق تاريخ بدايته');
    }
    final db = await database;
    return db.transaction((txn) async {
      final result = await txn.update('training_programs', {
        'name': name.trim(), 'season': season?.trim().isEmpty == true ? null : season?.trim(),
        'start_date': startDate, 'end_date': endDate,
        'objective': objective.trim(),
      }, where: 'id = ?', whereArgs: [id]);
      if (result > 0) {
        await _invalidateProgramReview(txn, id, reason: 'تعديل اسم البرنامج أو موسمه أو مدته أو هدفه');
      }
      return result;
    });
  }



  Future<int> deleteTrainingProgram(int id) async =>
      (await database).delete('training_programs', where: 'id = ?', whereArgs: [id]);

  /// Stable snapshots bind approvals to the exact plan, unit and exercise content.
  Future<String> _sessionApprovalSnapshot(Transaction txn, int sessionId) async {
    final rows = await txn.query('training_sessions',
      where: 'id = ?', whereArgs: [sessionId], limit: 1);
    if (rows.isEmpty) throw StateError('الوحدة التدريبية غير موجودة');
    final unit = Map<String, Object?>.from(rows.first)
      ..remove('approved_content_snapshot')
      ..remove('approved_by')
      ..remove('approved_at')
      ..remove('review_status')
      ..remove('review_notes')
      ..remove('completed')
      ..remove('actual_rpe');
    final exercises = await txn.rawQuery('''
      SELECT se.id, se.exercise_id, se.order_index, se.objective_link,
             se.sets, se.reps, se.work_seconds, se.rest_seconds,
             se.intensity, se.coach_notes,
             e.exercise_name, e.category, e.description, e.execution_steps,
             e.target_capacities, e.age_group, e.wrestling_style, e.equipment,
             e.dosage_notes, e.safety_notes, e.source_title, e.source_author,
             e.source_year, e.source_page, e.source_url, e.review_status,
             e.wrestling_situation, e.technical_focus, e.common_errors,
             e.progression, e.regression, e.contraindications
      FROM session_exercises se
      JOIN exercise_library e ON e.id = se.exercise_id
      WHERE se.session_id = ?
      ORDER BY se.order_index ASC, se.id ASC
    ''', [sessionId]);
    final individualAssignments = await txn.rawQuery('''
      SELECT sea.id, sea.session_exercise_id, sea.session_id, sea.program_id,
             sea.athlete_id, sea.objective_name, sea.assignment_source,
             sea.coach_notes, sea.created_at, a.name AS athlete_name
      FROM session_exercise_athlete_assignments sea
      JOIN athletes a ON a.id = sea.athlete_id
      WHERE sea.session_id = ?
      ORDER BY sea.session_exercise_id ASC, a.name COLLATE NOCASE
    ''', [sessionId]);
    return jsonEncode({
      'unit': unit,
      'exercises': exercises,
      'individual_assignments': individualAssignments,
    });
  }

  Future<String> _programApprovalSnapshot(Transaction txn, int programId) async {
    final rows = await txn.query('training_programs',
      where: 'id = ?', whereArgs: [programId], limit: 1);
    if (rows.isEmpty) throw StateError('البرنامج التدريبي غير موجود');
    final program = Map<String, Object?>.from(rows.first)
      ..remove('approved_content_snapshot')
      ..remove('approved_by')
      ..remove('approved_at')
      ..remove('review_status')
      ..remove('review_notes');
    final rosterRows = await txn.query('training_program_athletes',
      columns: ['athlete_id'], where: 'program_id = ?', whereArgs: [programId],
      orderBy: 'athlete_id ASC');
    final rosterIds = rosterRows.map((row) => row['athlete_id'] as int).toList();
    final individualObjectives = await txn.query('program_athlete_objectives',
      where: 'program_id = ?', whereArgs: [programId],
      orderBy: 'athlete_id ASC, capacity_name COLLATE NOCASE ASC, id ASC');
    final sessions = await txn.query('training_sessions',
      where: 'program_id = ?', whereArgs: [programId],
      orderBy: 'session_date ASC, id ASC');
    final units = <Map<String, Object?>>[];
    for (final session in sessions) {
      final unitId = session['id'] as int;
      units.add({
        'session_id': unitId,
        'session_status': session['review_status'],
        'approved_snapshot': session['approved_content_snapshot'],
        'current_snapshot': await _sessionApprovalSnapshot(txn, unitId),
      });
    }
    return jsonEncode({
      'program': program,
      'athlete_ids': rosterIds,
      'individual_objectives': individualObjectives,
      'units': units,
    });
  }

  Future<bool> _approvalSnapshotsMatch(
    Transaction txn, int programId, int sessionId,
  ) async {
    final programs = await txn.query('training_programs',
      columns: ['approved_content_snapshot'],
      where: 'id = ?', whereArgs: [programId], limit: 1);
    final sessions = await txn.query('training_sessions',
      columns: ['approved_content_snapshot'],
      where: 'id = ?', whereArgs: [sessionId], limit: 1);
    if (programs.isEmpty || sessions.isEmpty) return false;
    final savedProgram = programs.first['approved_content_snapshot']?.toString();
    final savedSession = sessions.first['approved_content_snapshot']?.toString();
    if (savedProgram == null || savedProgram.isEmpty ||
        savedSession == null || savedSession.isEmpty) return false;
    return savedSession == await _sessionApprovalSnapshot(txn, sessionId) &&
        savedProgram == await _programApprovalSnapshot(txn, programId);
  }

  Future<void> _invalidateProgramReview(Transaction txn, int programId, {String reason = 'تعديل الوحدات التابعة للبرنامج'}) async {
    final rows = await txn.query('training_programs', columns: ['review_status'],
      where: 'id = ?', whereArgs: [programId], limit: 1);
    if (rows.isEmpty) return;
    final wasApproved = rows.first['review_status'] == 'approved';
    await txn.update('training_programs', {
      'review_status': 'draft', 'approved_by': null, 'approved_at': null,
      'review_notes': null, 'approved_content_snapshot': null,
    }, where: 'id = ?', whereArgs: [programId]);
    if (wasApproved) {
      await txn.insert('training_program_reviews', {
        'program_id': programId, 'action': 'approval_revoked', 'coach_name': 'النظام',
        'notes': reason, 'created_at': DateTime.now().toIso8601String(),
      });
    }
  }

  Future<List<String>> _getProgramReviewIssues(Transaction txn, int programId) async {
    final programs = await txn.query('training_programs',
      where: 'id = ?', whereArgs: [programId], limit: 1);
    if (programs.isEmpty) return ['البرنامج غير موجود'];
    final program = programs.first;
    final issues = <String>[];
    if (program['name']?.toString().trim().isNotEmpty != true) issues.add('اسم البرنامج غير محدد');
    if (program['objective']?.toString().trim().isNotEmpty != true) issues.add('الهدف العام للبرنامج غير محدد');
    final units = await txn.query('training_sessions',
      columns: ['id', 'session_date', 'review_status', 'approved_content_snapshot'],
      where: 'program_id = ?', whereArgs: [programId],
      orderBy: 'session_date ASC, id ASC');
    if (units.isEmpty) issues.add('يجب إضافة وحدة تدريبية واحدة على الأقل');
    for (final unit in units) {
      if (unit['review_status'] != 'approved') {
        issues.add('الوحدة بتاريخ ${unit['session_date']} لم تعتمد من المدرب');
        continue;
      }
      final saved = unit['approved_content_snapshot']?.toString();
      if (saved == null || saved.isEmpty ||
          saved != await _sessionApprovalSnapshot(txn, unit['id'] as int)) {
        issues.add('تغير محتوى الوحدة بتاريخ ${unit['session_date']} بعد اعتمادها؛ أعد مراجعتها أولاً');
      }
    }
    return issues;
  }

  Future<List<String>> getProgramReviewIssues(int programId) async {
    final db = await database;
    return db.transaction((txn) => _getProgramReviewIssues(txn, programId));
  }

  Future<void> submitTrainingProgramForReview(int programId, {required String coachName, String? notes}) async {
    if (coachName.trim().isEmpty) throw ArgumentError('اسم المدرب مطلوب');
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('training_programs',
        columns: ['review_status'], where: 'id = ?', whereArgs: [programId], limit: 1);
      if (rows.isEmpty) throw StateError('البرنامج غير موجود');
      if (rows.first['review_status'] == 'pending_review' || rows.first['review_status'] == 'approved') {
        throw StateError('البرنامج قيد المراجعة بالفعل أو معتمد؛ لا يمكن إعادة إرساله بهذه الحالة');
      }
      final issues = await _getProgramReviewIssues(txn, programId);
      if (issues.isNotEmpty) throw StateError(issues.join('؛ '));
      await txn.update('training_programs', {
        'review_status': 'pending_review', 'approved_by': null, 'approved_at': null,
        'review_notes': notes?.trim(), 'approved_content_snapshot': null,
      }, where: 'id = ?', whereArgs: [programId]);
      await txn.insert('training_program_reviews', {
        'program_id': programId, 'action': 'submitted', 'coach_name': coachName.trim(),
        'notes': notes?.trim(), 'created_at': DateTime.now().toIso8601String(),
      });
    });
  }

  Future<void> reviewTrainingProgram(int programId, {required bool approve, required String coachName, required bool acknowledgedRead, required bool acceptedResponsibility, String? notes}) async {
    if (coachName.trim().isEmpty) throw ArgumentError('اسم المدرب مطلوب');
    if (approve && (!acknowledgedRead || !acceptedResponsibility)) {
      throw StateError('يلزم إقرار المدرب بقراءة البرنامج وتحمل مسؤولية قرار اعتماده وتطبيقه');
    }
    if (!approve && (notes?.trim().isEmpty ?? true)) {
      throw ArgumentError('سبب رفض البرنامج مطلوب حتى يتمكن المدرب من تعديله وإعادة إرساله');
    }
    final recordedNotes = approve
        ? '${notes?.trim() ?? ''}\nإقرار المدرب: قرأت البرنامج وراجعته، وأتحمل مسؤولية قرار اعتماده وتطبيقه.'
        : notes!.trim();
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query('training_programs', columns: ['review_status'],
        where: 'id = ?', whereArgs: [programId], limit: 1);
      if (rows.isEmpty || rows.first['review_status'] != 'pending_review') {
        throw StateError('يجب إرسال البرنامج للمراجعة أولاً');
      }
      if (approve) {
        final issues = await _getProgramReviewIssues(txn, programId);
        if (issues.isNotEmpty) throw StateError(issues.join('؛ '));
      }
      final snapshot = approve ? await _programApprovalSnapshot(txn, programId) : null;
      await txn.update('training_programs', {
        'review_status': approve ? 'approved' : 'rejected',
        'approved_by': approve ? coachName.trim() : null,
        'approved_at': approve ? now : null,
        'review_notes': recordedNotes,
        'approved_content_snapshot': snapshot,
      }, where: 'id = ?', whereArgs: [programId]);
      await txn.insert('training_program_reviews', {
        'program_id': programId, 'action': approve ? 'approved' : 'rejected',
        'coach_name': coachName.trim(), 'notes': recordedNotes, 'created_at': now,
      });
      if (approve && snapshot != null) {
        await txn.insert('training_approval_history', {
          'entity_type': 'program', 'entity_id': programId,
          'parent_program_id': programId, 'coach_name': coachName.trim(),
          'approved_at': now,
          'declaration_text': 'أقر المدرب بأنه قرأ البرنامج وراجع أهدافه ومراحله وخطته ووحداته التابعة، ويتحمل مسؤولية قرار اعتماده وتطبيقه.',
          'acknowledged_read': 1, 'accepted_responsibility': 1,
          'content_snapshot': snapshot, 'review_notes': notes?.trim(),
        });
      }
    });
  }

  Future<List<Map<String, Object?>>> getTrainingProgramReviews(int programId) async =>
      (await database).query('training_program_reviews', where: 'program_id = ?',
        whereArgs: [programId], orderBy: 'created_at DESC, id DESC');

  Future<List<Map<String, Object?>>> getTrainingApprovalHistory({
    required String entityType, required int entityId,
  }) async {
    if (entityType != 'program' && entityType != 'session') {
      throw ArgumentError('نوع سجل الاعتماد غير مدعوم');
    }
    return (await database).query('training_approval_history',
      where: 'entity_type = ? AND entity_id = ?',
      whereArgs: [entityType, entityId], orderBy: 'approved_at DESC, id DESC');
  }

  Future<int> addTrainingSession({
    required int programId, required String sessionDate, required String phase,
    required String objective, required int durationMinutes, required String intensity,
    String? warmup, required String mainContent, String? cooldown, String? notes,
    int? warmupMinutes, int? mainMinutes, int? cooldownMinutes,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final id = await txn.insert('training_sessions', {
        'program_id': programId, 'session_date': sessionDate, 'phase': phase,
        'objective': objective.trim(), 'duration_minutes': durationMinutes,
        'intensity': intensity, 'warmup': warmup, 'main_content': mainContent.trim(),
        'cooldown': cooldown, 'warmup_minutes': warmupMinutes,
        'main_minutes': mainMinutes, 'cooldown_minutes': cooldownMinutes,
        'notes': notes, 'created_at': DateTime.now().toIso8601String(),
      });
      await _invalidateProgramReview(txn, programId, reason: 'إضافة وحدة تدريبية جديدة إلى البرنامج');
      return id;
    });
  }

  /// Updates the unit's planned content and invalidates prior coach approvals.
  Future<int> updateTrainingSession({
    required int id,
    required String sessionDate,
    required String phase,
    required String objective,
    required int durationMinutes,
    required String intensity,
    String? warmup,
    required String mainContent,
    String? cooldown,
    String? notes,
    int? warmupMinutes,
    int? mainMinutes,
    int? cooldownMinutes,
  }) async {
    if (objective.trim().isEmpty || mainContent.trim().isEmpty || durationMinutes <= 0) {
      throw ArgumentError('الهدف والمحتوى الرئيسي والزمن الصحيح للوحدة مطلوبون');
    }
    final db = await database;
    return db.transaction((txn) async {
      final result = await txn.update('training_sessions', {
        'session_date': sessionDate,
        'phase': phase,
        'objective': objective.trim(),
        'duration_minutes': durationMinutes,
        'intensity': intensity,
        'warmup': warmup?.trim(),
        'main_content': mainContent.trim(),
        'cooldown': cooldown?.trim(),
        'warmup_minutes': warmupMinutes,
        'main_minutes': mainMinutes,
        'cooldown_minutes': cooldownMinutes,
        'notes': notes?.trim(),
        'completed': 0,
      }, where: 'id = ?', whereArgs: [id]);
      if (result > 0) {
        await _invalidateSessionReview(txn, id);
      }
      return result;
    });
  }

  Future<List<Map<String, Object?>>> getTrainingSessions(int programId) async =>
      (await database).query('training_sessions', where: 'program_id = ?', whereArgs: [programId], orderBy: 'session_date ASC, id ASC');

  Future<void> _invalidateSessionReview(Transaction txn, int sessionId) async {
    final rows = await txn.query('training_sessions', columns: ['review_status','program_id'],
      where: 'id = ?', whereArgs: [sessionId], limit: 1);
    if (rows.isEmpty) return;
    final wasApproved = rows.first['review_status'] == 'approved';
    final programId = rows.first['program_id'] as int;
    await txn.update('training_sessions', {
      'review_status': 'draft', 'approved_by': null, 'approved_at': null,
      'review_notes': null, 'approved_content_snapshot': null,
      'completed': 0,
    }, where: 'id = ?', whereArgs: [sessionId]);
    if (wasApproved) {
      await txn.insert('training_session_reviews', {
        'session_id': sessionId, 'action': 'approval_revoked',
        'coach_name': 'النظام', 'notes': 'إلغاء الاعتماد بسبب تعديل محتوى الوحدة أو تدريباتها',
        'created_at': DateTime.now().toIso8601String(),
      });
    }
    await _invalidateProgramReview(txn, programId, reason: 'تعديل أو إعادة مراجعة وحدة تابعة للبرنامج');
  }

  Future<List<String>> _getSessionReviewIssues(Transaction txn, int sessionId) async {
    final units = await txn.query('training_sessions',
      where: 'id = ?', whereArgs: [sessionId], limit: 1);
    if (units.isEmpty) return ['الوحدة غير موجودة'];
    final unit = units.first;
    final issues = <String>[];
    if ((unit['objective']?.toString().trim().isEmpty ?? true)) issues.add('الهدف الرئيسي للوحدة غير محدد');
    if ((unit['main_content']?.toString().trim().isEmpty ?? true)) issues.add('محتوى الجزء الرئيسي غير محدد');
    final timingValues = <Object?>[unit['warmup_minutes'], unit['main_minutes'], unit['cooldown_minutes']];
    if (timingValues.any((v) => v != null)) {
      final minutes = timingValues.map((v) => v is num ? v.toInt() : null).toList();
      if (minutes.any((v) => v == null || v <= 0)) {
        issues.add('إذا حُدد زمن أجزاء الوحدة، يجب تحديد زمن الإحماء والجزء الرئيسي والتهدئة جميعًا بقيم موجبة');
      } else if (minutes.fold<int>(0, (sum, value) => sum + value!) != (unit['duration_minutes'] as num).toInt()) {
        issues.add('مجموع أزمنة أجزاء الوحدة يجب أن يساوي زمن الوحدة الكلي');
      }
    }
    final exercises = await txn.rawQuery('''
      SELECT se.*, e.exercise_name, e.wrestling_situation, e.technical_focus,
             e.review_status AS exercise_review_status
      FROM session_exercises se
      JOIN exercise_library e ON e.id = se.exercise_id
      WHERE se.session_id = ?
      ORDER BY se.order_index ASC, se.id ASC
    ''', [sessionId]);
    if (exercises.isEmpty) issues.add('يجب إضافة تدريب واحد معتمد على الأقل');
    for (final e in exercises) {
      final name = e['exercise_name']?.toString() ?? 'تدريب';
      if (e['exercise_review_status'] != 'coach_approved') {
        issues.add('التدريب «$name» لم يعد معتمدًا من المدرب');
      }
      if (e['objective_link']?.toString().trim().isNotEmpty != true) issues.add('حدد ارتباط تدريب «$name» بهدف الوحدة');
      if (e['wrestling_situation']?.toString().trim().isNotEmpty != true) issues.add('حدد الموقف المصارعي لتدريب «$name»');
      if (e['technical_focus']?.toString().trim().isNotEmpty != true) issues.add('حدد التركيز الفني لتدريب «$name»');
    }
    final assignments = await txn.rawQuery('''
      SELECT sea.athlete_id, sea.objective_name, a.name AS athlete_name
      FROM session_exercise_athlete_assignments sea
      JOIN athletes a ON a.id = sea.athlete_id
      WHERE sea.session_id = ?
      ORDER BY sea.session_exercise_id ASC, a.name COLLATE NOCASE
    ''', [sessionId]);
    final objectives = await txn.query('program_athlete_objectives',
      where: 'program_id = ?', whereArgs: [unit['program_id'] as int]);
    final assignmentIssues = TrainingCompatibilityEngine.validateIndividualAssignments(
      assignments: assignments,
      individualObjectives: objectives,
      context: 'الوحدة بتاريخ ${unit['session_date']}',
    );
    issues.addAll(assignmentIssues.where((issue) => issue.blocking).map((issue) => issue.detail));
    return issues;
  }

  Future<List<String>> getSessionReviewIssues(int sessionId) async {
    final db = await database;
    return db.transaction((txn) => _getSessionReviewIssues(txn, sessionId));
  }

  Future<void> submitTrainingSessionForReview(int sessionId, {required String coachName, String? notes}) async {
    if (coachName.trim().isEmpty) throw ArgumentError('اسم المدرب مطلوب');
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('training_sessions', columns: ['review_status'],
        where: 'id = ?', whereArgs: [sessionId], limit: 1);
      if (rows.isEmpty) throw StateError('الوحدة غير موجودة');
      if (rows.first['review_status'] == 'pending_review' || rows.first['review_status'] == 'approved') {
        throw StateError('الوحدة قيد المراجعة بالفعل أو معتمدة؛ لا يمكن إعادة إرسالها بهذه الحالة');
      }
      final issues = await _getSessionReviewIssues(txn, sessionId);
      if (issues.isNotEmpty) throw StateError(issues.join('؛ '));
      await txn.update('training_sessions', {
        'review_status':'pending_review','approved_by':null,'approved_at':null,
        'review_notes':notes?.trim(),'approved_content_snapshot':null,
      }, where:'id = ?', whereArgs:[sessionId]);
      await txn.insert('training_session_reviews', {
        'session_id':sessionId,'action':'submitted','coach_name':coachName.trim(),
        'notes':notes?.trim(),'created_at':DateTime.now().toIso8601String(),
      });
    });
  }

  Future<void> reviewTrainingSession(int sessionId, {required bool approve, required String coachName, required bool acknowledgedRead, required bool acceptedResponsibility, String? notes}) async {
    if (coachName.trim().isEmpty) throw ArgumentError('اسم المدرب مطلوب');
    if (approve && (!acknowledgedRead || !acceptedResponsibility)) {
      throw StateError('يلزم إقرار المدرب بقراءة الوحدة وتحمل مسؤولية قرار اعتمادها وتطبيقها');
    }
    if (!approve && (notes?.trim().isEmpty ?? true)) {
      throw ArgumentError('سبب رفض الوحدة مطلوب حتى يتمكن المدرب من تعديلها وإعادة إرسالها');
    }
    final recordedNotes = approve
        ? '${notes?.trim() ?? ''}\nإقرار المدرب: قرأت الوحدة وراجعت محتوياتها، وأتحمل مسؤولية قرار اعتمادها وتطبيقها.'
        : notes!.trim();
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query('training_sessions',
        columns:['review_status','program_id'], where:'id = ?', whereArgs:[sessionId], limit:1);
      if (rows.isEmpty || rows.first['review_status'] != 'pending_review') {
        throw StateError('يجب إرسال الوحدة للمراجعة أولاً');
      }
      if (approve) {
        final issues = await _getSessionReviewIssues(txn, sessionId);
        if (issues.isNotEmpty) throw StateError(issues.join('؛ '));
      }
      final snapshot = approve ? await _sessionApprovalSnapshot(txn, sessionId) : null;
      final parentProgramId = rows.first['program_id'] as int?;
      await txn.update('training_sessions', {
        'review_status': approve ? 'approved' : 'rejected',
        'approved_by': approve ? coachName.trim() : null,
        'approved_at': approve ? now : null,
        'review_notes': recordedNotes,
        'approved_content_snapshot': snapshot,
      }, where:'id = ?', whereArgs:[sessionId]);
      await txn.insert('training_session_reviews', {
        'session_id':sessionId,'action':approve ? 'approved' : 'rejected',
        'coach_name':coachName.trim(),'notes':recordedNotes,'created_at':now,
      });
      if (approve && snapshot != null) {
        await txn.insert('training_approval_history', {
          'entity_type': 'session', 'entity_id': sessionId,
          'parent_program_id': parentProgramId, 'coach_name': coachName.trim(),
          'approved_at': now,
          'declaration_text': 'أقر المدرب بأنه قرأ الوحدة وراجع أهدافها وتدريباتها وجرعاتها وتوزيعها الزمني وملاحظات السلامة، ويتحمل مسؤولية قرار اعتمادها وتطبيقها.',
          'acknowledged_read': 1, 'accepted_responsibility': 1,
          'content_snapshot': snapshot, 'review_notes': notes?.trim(),
        });
      }
      if (parentProgramId != null) {
        await _invalidateProgramReview(txn, parentProgramId,
          reason: 'تغيرت حالة اعتماد إحدى الوحدات التابعة للبرنامج');
      }
    });
  }

  Future<List<Map<String,Object?>>> getTrainingSessionReviews(int sessionId) async =>
      (await database).query('training_session_reviews', where:'session_id = ?', whereArgs:[sessionId], orderBy:'created_at DESC, id DESC');

  Future<int> updateTrainingSessionStatus(int id, {required bool completed}) async {
    final db = await database;
    if (!completed) {
      return db.update('training_sessions', {'completed': 0},
        where: 'id = ?', whereArgs: [id]);
    }
    final result = await db.transaction((txn) async {
      final rows = await txn.query('training_sessions',
        columns: ['program_id','review_status'],
        where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) throw StateError('الوحدة التدريبية غير موجودة');
      final programId = rows.first['program_id'] as int;
      final program = await txn.query('training_programs',
        columns: ['review_status'],
        where: 'id = ?', whereArgs: [programId], limit: 1);
      if (program.isEmpty || program.first['review_status'] != 'approved' ||
          rows.first['review_status'] != 'approved') {
        throw StateError('لا يمكن تسجيل تنفيذ الوحدة قبل اعتماد البرنامج والوحدة من المدرب');
      }
      if (!await _approvalSnapshotsMatch(txn, programId, id)) {
        await _invalidateSessionReview(txn, id);
        return -1;
      }
      return txn.update('training_sessions', {'completed': 1},
        where: 'id = ?', whereArgs: [id]);
    });
    if (result == -1) {
      throw StateError('تغير محتوى البرنامج أو الوحدة بعد المراجعة؛ أُلغي الاعتماد ويلزم إعادة مراجعة المدرب.');
    }
    return result;
  }

  Future<int> deleteTrainingSession(int id) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query('training_sessions', columns: ['program_id'],
        where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) return 0;
      final programId = rows.first['program_id'] as int;
      final result = await txn.delete('training_sessions', where: 'id = ?', whereArgs: [id]);
      await _invalidateProgramReview(txn, programId, reason: 'حذف وحدة تدريبية من البرنامج');
      return result;
    });
  }


  /// Saves the athlete's post-session rating of perceived exertion (0-10).
  /// Internal session load = session RPE × actual duration in minutes.
  Future<int> saveTrainingLoad({
    required int sessionId,
    required int athleteId,
    required double rpe,
    required int actualDurationMinutes,
    String? notes,
  }) async {
    if (rpe < 0 || rpe > 10) throw ArgumentError('يجب أن تكون قيمة RPE بين 0 و10');
    if (actualDurationMinutes <= 0) throw ArgumentError('مدة الوحدة الفعلية يجب أن تكون أكبر من صفر');
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final result = await db.transaction((txn) async {
      final sessions = await txn.rawQuery('''
        SELECT s.review_status AS session_status,
               s.completed AS completed,
               s.program_id AS program_id,
               p.review_status AS program_status,
               EXISTS(
                 SELECT 1 FROM training_program_athletes pa
                 WHERE pa.program_id = s.program_id AND pa.athlete_id = ?
               ) AS athlete_is_rostered
        FROM training_sessions s
        JOIN training_programs p ON p.id = s.program_id
        WHERE s.id = ? LIMIT 1
      ''', [athleteId, sessionId]);
      if (sessions.isEmpty) throw StateError('الوحدة التدريبية غير موجودة');
      final session = sessions.first;
      if ((session['athlete_is_rostered'] as int? ?? 0) != 1) {
        throw StateError('هذا المصارع غير مسجل ضمن قائمة مصارعي البرنامج المرتبط بهذه الوحدة');
      }
      if (session['program_status'] != 'approved' || session['session_status'] != 'approved') {
        throw StateError('لا يمكن تسجيل الحمل قبل اعتماد البرنامج والوحدة من المدرب');
      }
      if ((session['completed'] as int? ?? 0) != 1) {
        throw StateError('يجب تسجيل الوحدة كمكتملة بعد تنفيذها قبل إدخال الحمل التدريبي');
      }
      if (!await _approvalSnapshotsMatch(txn, session['program_id'] as int, sessionId)) {
        await _invalidateSessionReview(txn, sessionId);
        return -1;
      }
      return txn.insert('training_load_records', {
        'session_id': sessionId,
        'athlete_id': athleteId,
        'rpe': rpe,
        'actual_duration_minutes': actualDurationMinutes,
        'session_load': rpe * actualDurationMinutes,
        'notes': notes,
        'recorded_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    if (result == -1) {
      throw StateError('محتوى البرنامج أو الوحدة تغير بعد الاعتماد؛ أُلغي الاعتماد ويلزم إعادة المراجعة قبل تسجيل الحمل.');
    }
    return result;
  }

  Future<List<Map<String, Object?>>> getAthleteTrainingLoads(int athleteId, {int limit = 30}) async {
    return (await database).rawQuery('''
      SELECT l.*, s.session_date, s.phase, s.objective, s.program_id, p.name AS program_name
      FROM training_load_records l
      JOIN training_sessions s ON s.id = l.session_id
      JOIN training_programs p ON p.id = s.program_id
      WHERE l.athlete_id = ?
      ORDER BY s.session_date DESC, l.id DESC
      LIMIT ?
    ''', [athleteId, limit]);
  }

  Future<double> getAthleteTrainingLoadBetween(int athleteId, String startIso, String endIso) async {
    final rows = await (await database).rawQuery('''
      SELECT COALESCE(SUM(l.session_load), 0) AS total
      FROM training_load_records l
      JOIN training_sessions s ON s.id = l.session_id
      WHERE l.athlete_id = ? AND s.session_date >= ? AND s.session_date < ?
    ''', [athleteId, startIso, endIso]);
    return (rows.first['total'] as num).toDouble();
  }

  Future<int> saveAthleteResponse({
    required int athleteId, required int sessionId, required String responseStage,
    required int fatigueLevel, int? readinessLevel, int? sleepQuality, int? moodLevel,
    required int sorenessLevel, required int painScore,
    String? painLocation, String? symptoms, String? notes,
  }) async {
    if (!{'pre','post'}.contains(responseStage)) throw ArgumentError('مرحلة تسجيل الاستجابة غير صحيحة');
    if (fatigueLevel < 1 || fatigueLevel > 5 || sorenessLevel < 1 || sorenessLevel > 5 || painScore < 0 || painScore > 10) {
      throw ArgumentError('راجع درجات التعب والألم');
    }
    if (responseStage == 'pre' && (readinessLevel == null || sleepQuality == null || moodLevel == null)) {
      throw ArgumentError('استكمل الاستعداد والنوم والحالة المزاجية قبل الوحدة');
    }
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT s.program_id, s.completed,
             EXISTS(
               SELECT 1 FROM training_program_athletes pa
               WHERE pa.program_id = s.program_id AND pa.athlete_id = ?
             ) AS athlete_is_rostered
      FROM training_sessions s
      WHERE s.id = ? LIMIT 1
    ''', [athleteId, sessionId]);
    if (rows.isEmpty) throw StateError('الوحدة التدريبية غير موجودة');
    if ((rows.first['athlete_is_rostered'] as int? ?? 0) != 1) {
      throw StateError('هذا المصارع غير مسجل ضمن قائمة مصارعي البرنامج المرتبط بهذه الوحدة');
    }
    final athlete = await db.query('athletes', columns:['id'], where:'id = ?', whereArgs:[athleteId], limit:1);
    if (athlete.isEmpty) throw StateError('المصارع غير موجود');
    if (responseStage == 'post' && (rows.first['completed'] as int? ?? 0) != 1) {
      throw StateError('لا يمكن تسجيل استجابة ما بعد الوحدة قبل تسجيل الوحدة كمكتملة');
    }
    return db.insert('athlete_response_records', {
      'athlete_id':athleteId, 'session_id':sessionId, 'response_stage':responseStage,
      'fatigue_level':fatigueLevel,
      'readiness_level':responseStage == 'pre' ? readinessLevel : null,
      'sleep_quality':responseStage == 'pre' ? sleepQuality : null,
      'mood_level':responseStage == 'pre' ? moodLevel : null,
      'soreness_level':sorenessLevel, 'pain_score':painScore,
      'pain_location':painLocation?.trim(), 'symptoms':symptoms?.trim(),
      'notes':notes?.trim(), 'recorded_at':DateTime.now().toIso8601String(),
    }, conflictAlgorithm:ConflictAlgorithm.replace);
  }

  Future<List<Map<String,Object?>>> getAthleteResponses(int athleteId, {int limit = 30}) async {
    return (await database).rawQuery('''
      SELECT r.*, s.session_date, s.objective, s.phase
      FROM athlete_response_records r
      JOIN training_sessions s ON s.id = r.session_id
      WHERE r.athlete_id = ?
      ORDER BY r.recorded_at DESC, r.id DESC LIMIT ?
    ''', [athleteId, limit]);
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
, caseSensitive: false), '');
        await txn.insert('scientific_references', {
          'title': title,
          'authors': 'بيانات المؤلف غير متحققة بعد',
          'reference_type': source['type'],
          'topic': source['topic'],
          'file_name': fileName,
          'processing_status': 'metadata_only',
          'extracted_character_count': 0,
          'review_status': 'pending_review',
          'quality_notes': 'سجل فهرسة أولي لملف موجود في مكتبة المستخدم. لم يتم إرفاق محتوى الملف أو استخراج صفحاته أو التحقق من بيانات النشر. لا يستخدم كدليل معتمد.',
          'created_at': now,
          'updated_at': now,
        });
      }
    });
  }

  /// Scientific sources are stored separately from exercise entries.
  /// A source is never treated as approved evidence until its metadata is checked.
  Future<int> addScientificReference({
    required String title,
    required String authors,
    int? publicationYear,
    String? publisher,
    required String referenceType,
    required String topic,
    String? ageScope,
    String? wrestlingRelevance,
    String? pageRange,
    String? doi,
    String? sourceUrl,
    String? qualityNotes,
  }) async {
    if (title.trim().isEmpty || authors.trim().isEmpty || topic.trim().isEmpty) {
      throw ArgumentError('العنوان والمؤلفون والموضوع حقول مطلوبة');
    }
    const types = {'كتاب','بحث محكم','رسالة علمية','دليل/معيار رسمي','تقرير علمي','مصدر إلكتروني'};
    if (!types.contains(referenceType)) throw ArgumentError('نوع المرجع غير صحيح');
    if (publicationYear != null && (publicationYear < 1900 || publicationYear > DateTime.now().year + 1)) {
      throw ArgumentError('سنة النشر غير منطقية');
    }
    final now = DateTime.now().toIso8601String();
    return (await database).insert('scientific_references', {
      'title': title.trim(), 'authors': authors.trim(),
      'publication_year': publicationYear, 'publisher': publisher,
      'reference_type': referenceType, 'topic': topic.trim(),
      'age_scope': ageScope, 'wrestling_relevance': wrestlingRelevance,
      'page_range': pageRange, 'doi': doi, 'source_url': sourceUrl,
      'quality_notes': qualityNotes, 'review_status': 'pending_review',
      'created_at': now, 'updated_at': now,
    });
  }

  Future<void> attachScientificReferencePdf({
    required int referenceId,
    required String filePath,
    required String fileName,
    required int fileSize,
    required List<String> pageTexts,
  }) async {
    final db = await database;
    final usablePages = pageTexts.asMap().entries
        .where((entry) => entry.value.trim().isNotEmpty).toList();
    final totalChars = usablePages.fold<int>(0, (sum, entry) => sum + entry.value.length);
    await db.transaction((txn) async {
      await txn.delete('scientific_reference_pages', where: 'reference_id = ?', whereArgs: [referenceId]);
      for (final entry in usablePages) {
        await txn.insert('scientific_reference_pages', {
          'reference_id': referenceId, 'page_number': entry.key + 1, 'page_text': entry.value,
        });
      }
      await txn.update('scientific_references', {
        'file_path': filePath, 'file_name': fileName, 'file_size': fileSize,
        'processing_status': totalChars > 0 ? 'indexed' : 'needs_ocr',
        'extracted_character_count': totalChars,
        'updated_at': DateTime.now().toIso8601String(),
      }, where: 'id = ?', whereArgs: [referenceId]);
    });
  }

  Future<List<Map<String, Object?>>> getScientificReferencePages(int referenceId) async {
    return (await database).query(
      'scientific_reference_pages',
      columns: ['page_number', 'page_text'],
      where: 'reference_id = ?',
      whereArgs: [referenceId],
      orderBy: 'page_number ASC',
    );
  }

  Future<List<Map<String, Object?>>> getReferencePageMatches(int referenceId, String query) async {
    final term = query.trim();
    if (term.isEmpty) return [];
    return (await database).query('scientific_reference_pages',
      columns: ['page_number', 'page_text'],
      where: 'reference_id = ? AND page_text LIKE ?',
      whereArgs: [referenceId, '%$term%'], orderBy: 'page_number');
  }

  Future<List<Map<String, Object?>>> getScientificReferences({
    String? search,
    String? reviewStatus,
    String? topic,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (search != null && search.trim().isNotEmpty) {
      final q = '%${search.trim()}%';
      where.add('(title LIKE ? OR authors LIKE ? OR topic LIKE ? OR publisher LIKE ? OR id IN (SELECT reference_id FROM scientific_reference_pages WHERE page_text LIKE ?))');
      args.addAll([q,q,q,q,q]);
    }
    if (reviewStatus != null && reviewStatus != 'الكل') {
      where.add('review_status = ?');
      args.add(reviewStatus);
    }
    if (topic != null && topic != 'كل الموضوعات') {
      where.add('topic = ?');
      args.add(topic);
    }
    return (await database).query('scientific_references',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'publication_year DESC, title COLLATE NOCASE ASC');
  }

  Future<int> updateScientificReferenceStatus(
    int id, {required String reviewStatus, String? qualityNotes}
  ) async {
    const allowed = {'pending_review','source_verified','approved','rejected'};
    if (!allowed.contains(reviewStatus)) throw ArgumentError('حالة المرجع غير صحيحة');
    final db = await database;
    final rows = await db.query('scientific_references',
      where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) throw StateError('المرجع غير موجود');
    final item = rows.first;
    if (reviewStatus == 'approved') {
      if (item['review_status'] != 'source_verified') {
        throw StateError('يجب التحقق من المصدر أولاً قبل اعتماده');
      }
      if ((item['authors'] as String).trim().isEmpty ||
          (item['title'] as String).trim().isEmpty ||
          (item['publication_year'] == null && (item['source_url'] == null || (item['source_url'] as String).trim().isEmpty))) {
        throw StateError('بيانات المرجع غير مكتملة');
      }
    }
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final changed = await txn.update('scientific_references', {
        'review_status': reviewStatus,
        'quality_notes': qualityNotes ?? item['quality_notes'],
        'updated_at': now,
      }, where: 'id = ?', whereArgs: [id]);
      // A knowledge rule cannot remain approved when one of its cited
      // references is downgraded or rejected.
      if (item['review_status'] == 'approved' && reviewStatus != 'approved') {
        final linkedRules = await txn.rawQuery(
          "SELECT DISTINCT k.id FROM knowledge_rules k " +
          "JOIN knowledge_rule_sources s ON s.rule_id = k.id " +
          "WHERE s.reference_id = ? AND k.review_status = 'approved'",
          [id],
        );
        for (final linked in linkedRules) {
          final ruleId = linked['id'] as int;
          await txn.update('knowledge_rules', {
            'review_status': 'draft',
            'approved_by': null,
            'approved_at': null,
            'review_notes': 'أُلغي اعتماد القاعدة لأن المرجع الداعم أصبح: $reviewStatus',
            'updated_at': now,
          }, where: 'id = ?', whereArgs: [ruleId]);
          await txn.insert('knowledge_rule_change_log', {
            'rule_id': ruleId,
            'action': 'source_status_changed_approval_revoked',
            'changed_by': 'النظام',
            'change_reason': 'تغيير حالة المرجع رقم $id من معتمد إلى $reviewStatus',
            'created_at': now,
          });
          await txn.insert('knowledge_rule_reviews', {
            'rule_id': ruleId,
            'action': 'draft',
            'reviewer': 'النظام',
            'notes': 'أُلغي اعتماد القاعدة تلقائيًا بعد تغيير حالة المرجع الداعم.',
            'created_at': now,
          });
        }
      }
      return changed;
    });
  }


  /// Knowledge rules are stored separately from references and exercises.
  /// Approval requires at least one approved reference with an exact page/section.
  Future<int> linkApprovedKnowledgeRuleToExercise({
    required int exerciseId,
    required int ruleId,
    String? coachNote,
  }) async {
    final db = await database;
    final exercises = await db.query('exercise_library',
      columns: ['id'], where: "id = ? AND review_status = 'coach_approved'",
      whereArgs: [exerciseId], limit: 1);
    if (exercises.isEmpty) throw StateError('يجب اعتماد التدريب من المدرب أولاً');
    final rules = await db.query('knowledge_rules',
      columns: ['id'], where: "id = ? AND review_status = 'approved'",
      whereArgs: [ruleId], limit: 1);
    if (rules.isEmpty) throw StateError('لا يمكن ربط التدريب إلا بقاعدة علمية معتمدة');
    final now = DateTime.now().toIso8601String();
    return db.insert('exercise_knowledge_links', {
      'exercise_id': exerciseId, 'rule_id': ruleId,
      'coach_note': coachNote?.trim(), 'created_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<List<Map<String, Object?>>> getExerciseKnowledgeLinks(int exerciseId) async =>
      (await database).rawQuery('''
        SELECT l.id AS link_id, l.coach_note, l.created_at,
               k.id AS rule_id, k.title, k.rule_text, k.domain,
               k.application_conditions, k.cautions, k.age_group,
               k.wrestling_style, k.evidence_level,
               ks.source_page, r.title AS reference_title,
               r.authors AS reference_authors,
               r.publication_year AS reference_year,
               r.publisher AS reference_publisher,
               r.doi AS reference_doi, r.source_url AS reference_url
        FROM exercise_knowledge_links l
        JOIN knowledge_rules k ON k.id = l.rule_id
        LEFT JOIN knowledge_rule_sources ks ON ks.rule_id = k.id
        LEFT JOIN scientific_references r ON r.id = ks.reference_id
        WHERE l.exercise_id = ? AND k.review_status = 'approved'
        ORDER BY k.domain, k.title
      ''', [exerciseId]);

  Future<int> unlinkKnowledgeRuleFromExercise(int linkId) async =>
      (await database).delete('exercise_knowledge_links',
        where: 'id = ?', whereArgs: [linkId]);

  Future<int> addKnowledgeRule({
    required String title,
    required String ruleText,
    required String domain,
    required int referenceId,
    required String sourcePage,
    String? targetCapacity,
    String ageGroup = 'براعم وناشئون',
    String wrestlingStyle = 'كلاهما',
    String? applicationConditions,
    String? cautions,
    String evidenceLevel = 'غير محدد',
    String? evidenceNote,
  }) async {
    if (title.trim().isEmpty || ruleText.trim().isEmpty || domain.trim().isEmpty) {
      throw ArgumentError('عنوان القاعدة ونصها ومجالها مطلوبة');
    }
    if (sourcePage.trim().isEmpty) throw ArgumentError('رقم الصفحة أو القسم مطلوب');
    if (!{'حرة','رومانية','كلاهما'}.contains(wrestlingStyle)) {
      throw ArgumentError('أسلوب المصارعة غير صحيح');
    }
    final db = await database;
    final refs = await db.query('scientific_references',
      where: "id = ? AND review_status = 'approved'",
      whereArgs: [referenceId], limit: 1);
    if (refs.isEmpty) throw StateError('لا يمكن ربط القاعدة إلا بمرجع علمي معتمد');
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final id = await txn.insert('knowledge_rules', {
        'title': title.trim(), 'rule_text': ruleText.trim(), 'domain': domain.trim(),
        'target_capacity': targetCapacity?.trim(), 'age_group': ageGroup,
        'wrestling_style': wrestlingStyle,
        'application_conditions': applicationConditions?.trim(),
        'cautions': cautions?.trim(), 'evidence_level': evidenceLevel,
        'review_status': 'draft', 'created_at': now, 'updated_at': now,
      });
      await txn.insert('knowledge_rule_sources', {
        'rule_id': id, 'reference_id': referenceId,
        'source_page': sourcePage.trim(), 'evidence_note': evidenceNote?.trim(),
      });
      return id;
    });
  }

  Future<List<Map<String, Object?>>> getKnowledgeRules({
    String? search, String? reviewStatus, String? domain,
    String? ageGroup, String? wrestlingStyle,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (search != null && search.trim().isNotEmpty) {
      final q = '%${search.trim()}%';
      where.add('(k.title LIKE ? OR k.rule_text LIKE ? OR k.domain LIKE ? OR k.target_capacity LIKE ?)');
      args.addAll([q,q,q,q]);
    }
    if (reviewStatus != null && reviewStatus != 'الكل') {
      where.add('k.review_status = ?'); args.add(reviewStatus);
    }
    // An approved rule is visible to coaches only while at least one linked
    // source remains approved and cites a specific page or section.
    if (reviewStatus == 'approved') {
      where.add('''EXISTS (
        SELECT 1
        FROM knowledge_rule_sources valid_source
        JOIN scientific_references valid_reference
          ON valid_reference.id = valid_source.reference_id
        WHERE valid_source.rule_id = k.id
          AND valid_reference.review_status = 'approved'
          AND TRIM(valid_source.source_page) <> ''
      )''');
    }
    if (domain != null && domain != 'الكل') {
      where.add('k.domain = ?'); args.add(domain);
    }
    if (ageGroup != null && ageGroup != 'كل الفئات') {
      if (ageGroup == 'براعم وناشئون') {
        where.add("k.age_group IN ('براعم','ناشئون','براعم وناشئون')");
      } else {
        where.add("(k.age_group = ? OR k.age_group = 'براعم وناشئون')");
        args.add(ageGroup);
      }
    }
    if (wrestlingStyle != null && wrestlingStyle != 'كلاهما') {
      where.add("(k.wrestling_style = ? OR k.wrestling_style = 'كلاهما')");
      args.add(wrestlingStyle);
    }
    return (await database).rawQuery('''
      SELECT k.*, COUNT(ks.id) AS source_count
      FROM knowledge_rules k
      LEFT JOIN knowledge_rule_sources ks ON ks.rule_id = k.id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      GROUP BY k.id
      ORDER BY k.updated_at DESC, k.id DESC
    ''', args);
  }

  Future<List<Map<String, Object?>>> getKnowledgeRuleSources(int ruleId) async =>
      (await database).rawQuery('''
        SELECT ks.*, r.title AS reference_title, r.authors, r.publication_year,
               r.review_status AS reference_status
        FROM knowledge_rule_sources ks
        JOIN scientific_references r ON r.id = ks.reference_id
        WHERE ks.rule_id = ? ORDER BY ks.id
      ''', [ruleId]);

  /// Saves the previous approved content, then invalidates approval on any substantive edit.
  Future<int> reviseKnowledgeRule({
    required int id,
    required String title,
    required String ruleText,
    required String domain,
    required String applicationConditions,
    required String changedBy,
    required String changeReason,
    String? targetCapacity,
    String? ageGroup,
    String? wrestlingStyle,
    String? cautions,
    String? evidenceLevel,
  }) async {
    if (changedBy.trim().isEmpty) throw ArgumentError('اسم من أجرى التعديل مطلوب');
    if (changeReason.trim().isEmpty) throw ArgumentError('سبب التعديل مطلوب');
    if (title.trim().isEmpty || ruleText.trim().isEmpty || domain.trim().isEmpty ||
        applicationConditions.trim().isEmpty) {
      throw ArgumentError('العنوان ونص القاعدة والمجال وشروط التطبيق مطلوبة');
    }
    if (!{'حرة','رومانية','كلاهما'}.contains(wrestlingStyle ?? 'كلاهما')) {
      throw ArgumentError('أسلوب المصارعة غير صحيح');
    }
    final db = await database;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final rows = await txn.query('knowledge_rules',
        where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) throw StateError('القاعدة غير موجودة');
      final old = rows.first;
      final changed = title.trim() != old['title'] ||
          ruleText.trim() != old['rule_text'] ||
          domain.trim() != old['domain'] ||
          (targetCapacity?.trim() ?? '') != (old['target_capacity']?.toString() ?? '') ||
          (ageGroup ?? old['age_group']) != old['age_group'] ||
          (wrestlingStyle ?? old['wrestling_style']) != old['wrestling_style'] ||
          applicationConditions.trim() != (old['application_conditions']?.toString() ?? '') ||
          (cautions?.trim() ?? '') != (old['cautions']?.toString() ?? '') ||
          (evidenceLevel ?? old['evidence_level']) != old['evidence_level'];
      if (!changed) return 0;

      await txn.insert('knowledge_rule_versions', {
        'rule_id': id,
        'title': old['title'], 'rule_text': old['rule_text'],
        'domain': old['domain'], 'target_capacity': old['target_capacity'],
        'age_group': old['age_group'], 'wrestling_style': old['wrestling_style'],
        'application_conditions': old['application_conditions'],
        'cautions': old['cautions'], 'evidence_level': old['evidence_level'],
        'previous_review_status': old['review_status'],
        'previous_approved_by': old['approved_by'],
        'previous_approved_at': old['approved_at'],
        'changed_by': changedBy.trim(), 'change_reason': changeReason.trim(),
        'created_at': now,
      });
      await txn.update('knowledge_rules', {
        'title': title.trim(), 'rule_text': ruleText.trim(),
        'domain': domain.trim(), 'target_capacity': targetCapacity?.trim(),
        'age_group': ageGroup ?? old['age_group'],
        'wrestling_style': wrestlingStyle ?? old['wrestling_style'],
        'application_conditions': applicationConditions.trim(),
        'cautions': cautions?.trim(),
        'evidence_level': evidenceLevel ?? old['evidence_level'],
        'review_status': 'draft', 'approved_by': null, 'approved_at': null,
        'review_notes': 'أُلغي الاعتماد السابق بسبب تعديل المحتوى: ${changeReason.trim()}',
        'updated_at': now,
      }, where: 'id = ?', whereArgs: [id]);
      await txn.insert('knowledge_rule_change_log', {
        'rule_id': id, 'action': 'content_edited_approval_revoked',
        'changed_by': changedBy.trim(), 'change_reason': changeReason.trim(),
        'created_at': now,
      });
      await txn.insert('knowledge_rule_reviews', {
        'rule_id': id, 'action': 'draft', 'reviewer': changedBy.trim(),
        'notes': 'إلغاء الاعتماد السابق وإعادة القاعدة إلى المسودة بعد تعديل المحتوى: ${changeReason.trim()}',
        'created_at': now,
      });
      return 1;
    });
  }

  Future<List<Map<String, Object?>>> getKnowledgeRuleVersions(int ruleId) async =>
      (await database).query('knowledge_rule_versions',
        where: 'rule_id = ?', whereArgs: [ruleId],
        orderBy: 'created_at DESC, id DESC');

  Future<List<Map<String, Object?>>> getKnowledgeRuleChangeLog(int ruleId) async =>
      (await database).query('knowledge_rule_change_log',
        where: 'rule_id = ?', whereArgs: [ruleId],
        orderBy: 'created_at DESC, id DESC');

  Future<int> updateKnowledgeRuleStatus(
    int id, {required String reviewStatus, required String reviewer, String? notes}
  ) async {
    const allowed = {'draft','pending_review','approved','rejected'};
    if (!allowed.contains(reviewStatus)) throw ArgumentError('حالة القاعدة غير صحيحة');
    if (reviewer.trim().isEmpty) throw ArgumentError('اسم المراجع مطلوب');
    final db = await database;
    final rules = await db.query('knowledge_rules',
      where: 'id = ?', whereArgs: [id], limit: 1);
    if (rules.isEmpty) throw StateError('القاعدة غير موجودة');
    if (reviewStatus == 'approved') {
      final sources = await getKnowledgeRuleSources(id);
      if (sources.isEmpty || sources.any((s) =>
          s['reference_status'] != 'approved' ||
          (s['source_page']?.toString().trim().isEmpty ?? true))) {
        throw StateError('اعتماد القاعدة يتطلب مرجعًا معتمدًا ورقم صفحة/قسم محددًا');
      }
      if ((rules.first['rule_text']?.toString().trim().isEmpty ?? true) ||
          (rules.first['application_conditions']?.toString().trim().isEmpty ?? true)) {
        throw StateError('يجب توضيح نص القاعدة وشروط تطبيقها قبل الاعتماد');
      }
    }
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final changed = await txn.update('knowledge_rules', {
        'review_status': reviewStatus,
        'review_notes': notes?.trim(),
        'approved_by': reviewStatus == 'approved' ? reviewer.trim() : null,
        'approved_at': reviewStatus == 'approved' ? now : null,
        'updated_at': now,
      }, where: 'id = ?', whereArgs: [id]);
      if (changed > 0) {
        await txn.insert('knowledge_rule_reviews', {
          'rule_id': id,
          'action': reviewStatus,
          'reviewer': reviewer.trim(),
          'notes': notes?.trim(),
          'created_at': now,
        });
      }
      return changed;
    });
  }

  Future<List<Map<String, Object?>>> getKnowledgeRuleReviews(int ruleId) async =>
      (await database).query('knowledge_rule_reviews',
        where: 'rule_id = ?', whereArgs: [ruleId],
        orderBy: 'created_at DESC, id DESC');

  /// New entries remain unreviewed until a coach verifies the source and content.
  Future<int> addExerciseLibraryEntry({
    required String exerciseName, required String category,
    String? description, String? executionSteps, String? targetCapacities,
    String ageGroup = 'براعم وناشئون', String wrestlingStyle = 'كلاهما',
    String? equipment, String? dosageNotes, String? safetyNotes,
    String? sourceTitle, String? sourceAuthor, int? sourceYear,
    String? sourcePage, String? sourceUrl, String? coachNotes,
    String? wrestlingSituation, String? technicalFocus, String? commonErrors,
    String? progression, String? regression, String? contraindications,
  }) async {
    const categories = {'قدرات بدنية عامة','قدرات بدنية خاصة','تدريبات وظيفية','مهارات فنية','تدريبات تكتيكية','استشفاء ووقاية'};
    if (!categories.contains(category)) throw ArgumentError('تصنيف التدريب غير صحيح');
    if (exerciseName.trim().isEmpty) throw ArgumentError('اسم التدريب مطلوب');
    final now = DateTime.now().toIso8601String();
    return (await database).insert('exercise_library', {
      'exercise_name': exerciseName.trim(), 'category': category,
      'description': description, 'execution_steps': executionSteps,
      'target_capacities': targetCapacities, 'age_group': ageGroup,
      'wrestling_style': wrestlingStyle, 'equipment': equipment,
      'dosage_notes': dosageNotes, 'safety_notes': safetyNotes,
      'source_title': sourceTitle, 'source_author': sourceAuthor,
      'source_year': sourceYear, 'source_page': sourcePage,
      'source_url': sourceUrl, 'review_status': 'needs_review',
      'coach_notes': coachNotes,
      'wrestling_situation': wrestlingSituation,
      'technical_focus': technicalFocus,
      'common_errors': commonErrors,
      'progression': progression,
      'regression': regression,
      'contraindications': contraindications,
      'created_at': now, 'updated_at': now,
    });
  }

  Future<List<Map<String, Object?>>> getExerciseLibrary({
    String? category, String? wrestlingStyle, String? ageGroup,
    String? reviewStatus, String? search,
    bool approvedOnly = false,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (category != null) { where.add('category = ?'); args.add(category); }
    if (ageGroup != null && ageGroup != 'كل الفئات') {
      if (ageGroup == 'براعم وناشئون') {
        where.add('age_group IN (?, ?, ?)');
        args.addAll(['براعم', 'ناشئون', 'براعم وناشئون']);
      } else {
        where.add("(age_group = ? OR age_group = 'براعم وناشئون')");
        args.add(ageGroup);
      }
    }
    const reviewStatuses = {
      'يحتاج إلى مراجعة': 'needs_review',
      'تم التحقق من المصدر': 'source_verified',
      'اعتماد المدرب': 'coach_approved',
    };
    if (reviewStatus != null && reviewStatus != 'الكل') {
      final value = reviewStatuses[reviewStatus];
      if (value == null) throw ArgumentError('حالة المراجعة غير صحيحة');
      where.add('review_status = ?');
      args.add(value);
    }
    if (approvedOnly) { where.add("review_status = 'coach_approved'"); }
    if (wrestlingStyle != null && wrestlingStyle != 'كلاهما') {
      where.add("(wrestling_style = ? OR wrestling_style = 'كلاهما')");
      args.add(wrestlingStyle);
    }
    if (search != null && search.trim().isNotEmpty) {
      where.add('(exercise_name LIKE ? OR description LIKE ? OR target_capacities LIKE ?)');
      final q = '%' + search.trim() + '%'; args.addAll([q,q,q]);
    }
    return (await database).query('exercise_library',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'category ASC, exercise_name COLLATE NOCASE ASC');
  }

  Future<int> updateExerciseReviewStatus(int id, {
    required String reviewStatus, required String reviewerName,
    String? coachNotes,
  }) async {
    const allowed = {'needs_review','source_verified','coach_approved'};
    if (!allowed.contains(reviewStatus)) throw ArgumentError('حالة المراجعة غير صحيحة');
    if (reviewerName.trim().isEmpty) throw ArgumentError('اسم المراجع / المدرب مطلوب');
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query('exercise_library',
        columns: [
          'source_title','source_author','source_year','source_page',
          'execution_steps','target_capacities','wrestling_situation',
          'technical_focus','safety_notes','review_status',
        ],
        where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) throw StateError('التدريب غير موجود');
      final source = rows.first;
      if (reviewStatus == 'source_verified' || reviewStatus == 'coach_approved') {
        const requiredSource = <String>['source_title','source_author','source_page'];
        final missingSource = requiredSource.where((key) =>
          source[key]?.toString().trim().isNotEmpty != true).toList();
        if (source['source_year'] == null) missingSource.add('source_year');
        if (missingSource.isNotEmpty) {
          throw StateError('لا يمكن التحقق من مصدر التدريب قبل استكمال العنوان والمؤلف وسنة النشر ورقم الصفحة أو القسم بدقة');
        }
      }
      if (reviewStatus == 'coach_approved') {
        if (source['review_status'] != 'source_verified') {
          throw StateError('يجب التحقق من المصدر أولاً ثم اعتماد التدريب من المدرب');
        }
        const requiredContent = <String>[
          'execution_steps','target_capacities','wrestling_situation',
          'technical_focus','safety_notes',
        ];
        final missingContent = requiredContent.where((key) =>
          source[key]?.toString().trim().isNotEmpty != true).toList();
        if (missingContent.isNotEmpty) {
          throw StateError('لا يمكن اعتماد التدريب قبل استكمال خطوات الأداء، والقدرات المستهدفة، والموقف المصارعي، والتركيز الفني، وملاحظات السلامة');
        }
      }
      final now = DateTime.now().toIso8601String();
      final previousStatus = source['review_status']?.toString() ?? 'needs_review';
      final changed = await txn.update('exercise_library', {
        'review_status': reviewStatus, 'coach_notes': coachNotes,
        'updated_at': now,
      }, where: 'id = ?', whereArgs: [id]);
      if (changed > 0) {
        await txn.insert('exercise_review_history', {
          'exercise_id': id,
          'reviewer_name': reviewerName.trim(),
          'previous_status': previousStatus,
          'new_status': reviewStatus,
          'reviewed_at': now,
          'source_title': source['source_title'],
          'source_author': source['source_author'],
          'source_year': source['source_year'],
          'source_page': source['source_page'],
          'coach_notes': coachNotes,
        });
      }
      return changed;
    });
  }

  Future<List<Map<String, Object?>>> getExerciseReviewHistory(int exerciseId) async {
    return (await database).query(
      'exercise_review_history',
      where: 'exercise_id = ?',
      whereArgs: [exerciseId],
      orderBy: 'reviewed_at DESC, id DESC',
    );
  }

  Future<int> updateExerciseLibraryEntry(int id, {
    required String exerciseName, required String category,
    String? description, String? executionSteps, String? targetCapacities,
    String? wrestlingSituation, String? technicalFocus, String? commonErrors,
    String? progression, String? regression, String? contraindications,
    String ageGroup = 'براعم وناشئون', String wrestlingStyle = 'كلاهما',
    String? equipment, String? dosageNotes, String? safetyNotes,
    String? sourceTitle, String? sourceAuthor, int? sourceYear,
    String? sourcePage, String? sourceUrl,
  }) async {
    if (exerciseName.trim().isEmpty) throw ArgumentError('اسم التدريب مطلوب');
    final allowed = {'قدرات بدنية عامة','قدرات بدنية خاصة','تدريبات وظيفية','مهارات فنية','تدريبات تكتيكية','استشفاء ووقاية'};
    if (!allowed.contains(category)) throw ArgumentError('تصنيف التدريب غير صحيح');
    final db = await database;
    return db.transaction((txn) async {
      final changed = await txn.update('exercise_library', {
        'exercise_name': exerciseName.trim(), 'category': category,
        'description': description, 'execution_steps': executionSteps,
        'target_capacities': targetCapacities,
        'age_group': ageGroup, 'wrestling_style': wrestlingStyle,
        'wrestling_situation': wrestlingSituation, 'technical_focus': technicalFocus,
        'common_errors': commonErrors, 'progression': progression,
        'regression': regression, 'contraindications': contraindications,
        'equipment': equipment, 'dosage_notes': dosageNotes, 'safety_notes': safetyNotes,
        'source_title': sourceTitle, 'source_author': sourceAuthor,
        'source_year': sourceYear, 'source_page': sourcePage, 'source_url': sourceUrl,
        'review_status': 'needs_review',
        'updated_at': DateTime.now().toIso8601String(),
      }, where: 'id = ?', whereArgs: [id]);

      if (changed > 0) {
        final linkedRows = await txn.query('session_exercises',
          columns: ['session_id'], where: 'exercise_id = ?', whereArgs: [id],
          orderBy: 'session_id ASC');
        final affectedSessionIds = linkedRows
          .map((row) => row['session_id'] as int).toSet();
        for (final sessionId in affectedSessionIds) {
          await _invalidateSessionReview(txn, sessionId);
        }
      }
      return changed;
    });
  }

  Future<int> addExerciseToSession({
    required int sessionId, required int exerciseId, required int orderIndex,
    String? objectiveLink, int? sets, String? reps, int? workSeconds,
    int? restSeconds, String? intensity, String? coachNotes,
  }) async {
    final db = await database;
    final exercise = await db.query('exercise_library',
      columns: ['id','review_status'], where: 'id = ?', whereArgs: [exerciseId], limit: 1);
    if (exercise.isEmpty || exercise.first['review_status'] != 'coach_approved') {
      throw StateError('لا يمكن ربط تدريب بالوحدة قبل اعتماد المدرب له');
    }
    return db.transaction((txn) async {
      final result = await txn.insert('session_exercises', {
        'session_id': sessionId, 'exercise_id': exerciseId, 'order_index': orderIndex,
        'objective_link': objectiveLink, 'sets': sets, 'reps': reps,
        'work_seconds': workSeconds, 'rest_seconds': restSeconds,
        'intensity': intensity, 'coach_notes': coachNotes,
        'created_at': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await _invalidateSessionReview(txn, sessionId);
      return result;
    });
  }

  Future<List<Map<String, Object?>>> getSessionExercises(int sessionId) async =>
      (await database).rawQuery('''
        SELECT se.*, e.exercise_name, e.category, e.wrestling_style,
               e.wrestling_situation, e.technical_focus, e.execution_steps,
               e.dosage_notes, e.safety_notes, e.source_title, e.source_author,
               e.source_year, e.source_page,
               (SELECT GROUP_CONCAT(a.name, '، ')
                FROM session_exercise_athlete_assignments sea
                JOIN athletes a ON a.id = sea.athlete_id
                WHERE sea.session_exercise_id = se.id) AS individual_athlete_names
        FROM session_exercises se
        JOIN exercise_library e ON e.id = se.exercise_id
        WHERE se.session_id = ?
        ORDER BY se.order_index ASC, se.id ASC
      ''', [sessionId]);

  /// Assigns an already approved unit exercise to specific athletes using
  /// their coach-selected individual objectives in the same program.
  /// Passing an empty map clears all individual assignments and makes the
  /// exercise shared again.
  Future<void> setSessionExerciseAthleteAssignments(
    int sessionExerciseId,
    Map<int, String> objectivesByAthlete,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      final linked = await txn.rawQuery('''
        SELECT se.id, se.session_id, s.program_id, e.review_status
        FROM session_exercises se
        JOIN training_sessions s ON s.id = se.session_id
        JOIN exercise_library e ON e.id = se.exercise_id
        WHERE se.id = ? LIMIT 1
      ''', [sessionExerciseId]);
      if (linked.isEmpty) throw StateError('التدريب المرتبط بالوحدة غير موجود');
      final row = linked.first;
      if (row['review_status'] != 'coach_approved') {
        throw StateError('لا يمكن تخصيص تدريب غير معتمد من المدرب');
      }
      final sessionId = row['session_id'] as int;
      final programId = row['program_id'] as int;

      for (final entry in objectivesByAthlete.entries) {
        final objective = entry.value.trim();
        if (objective.isEmpty) throw ArgumentError('حدد هدفًا فرديًا لكل مصارع مختار');
        final valid = await txn.rawQuery('''
          SELECT 1
          FROM training_program_athletes pa
          JOIN program_athlete_objectives po
            ON po.program_id = pa.program_id AND po.athlete_id = pa.athlete_id
          WHERE pa.program_id = ? AND pa.athlete_id = ?
            AND po.capacity_name = ? LIMIT 1
        ''', [programId, entry.key, objective]);
        if (valid.isEmpty) {
          throw StateError('الهدف الفردي المحدد غير مسجل لهذا المصارع في البرنامج');
        }
      }

      await txn.delete('session_exercise_athlete_assignments',
        where: 'session_exercise_id = ?', whereArgs: [sessionExerciseId]);
      final now = DateTime.now().toIso8601String();
      for (final entry in objectivesByAthlete.entries) {
        await txn.insert('session_exercise_athlete_assignments', {
          'session_exercise_id': sessionExerciseId,
          'session_id': sessionId,
          'program_id': programId,
          'athlete_id': entry.key,
          'objective_name': entry.value.trim(),
          'assignment_source': 'coach',
          'created_at': now,
        });
      }
      await _invalidateSessionReview(txn, sessionId);
    });
  }

  Future<List<Map<String, Object?>>> getSessionExerciseAthleteAssignments(
    int sessionExerciseId,
  ) async => (await database).rawQuery('''
    SELECT sea.*, a.name AS athlete_name
    FROM session_exercise_athlete_assignments sea
    JOIN athletes a ON a.id = sea.athlete_id
    WHERE sea.session_exercise_id = ?
    ORDER BY a.name COLLATE NOCASE
  ''', [sessionExerciseId]);

  Future<int> updateSessionExercise(int id, {
    required String objectiveLink, int? sets, String? reps,
    int? workSeconds, int? restSeconds, String? intensity,
    String? coachNotes,
  }) async {
    if ((sets != null && sets < 1) ||
        (restSeconds != null && restSeconds < 0) ||
        (workSeconds != null && workSeconds < 1)) {
      throw ArgumentError('تحقق من المجموعات وأزمنة العمل والراحة');
    }
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query('session_exercises', columns: ['session_id'], where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) return 0;
      final result = await txn.update('session_exercises', {
        'objective_link': objectiveLink.trim(), 'sets': sets, 'reps': reps?.trim(),
        'work_seconds': workSeconds, 'rest_seconds': restSeconds,
        'intensity': intensity?.trim(), 'coach_notes': coachNotes?.trim(),
      }, where: 'id = ?', whereArgs: [id]);
      await _invalidateSessionReview(txn, rows.first['session_id'] as int);
      return result;
    });
  }

  Future<void> moveSessionExercise(int sessionId, int fromIndex, int toIndex) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('session_exercises',
        columns: ['id'], where: 'session_id = ?',
        whereArgs: [sessionId], orderBy: 'order_index ASC, id ASC');
      if (fromIndex < 0 || fromIndex >= rows.length || toIndex < 0 || toIndex >= rows.length) return;
      final ids = rows.map((r) => r['id'] as int).toList();
      final moved = ids.removeAt(fromIndex);
      ids.insert(toIndex, moved);
      for (var i = 0; i < ids.length; i++) {
        await txn.update('session_exercises', {'order_index': i},
          where: 'id = ?', whereArgs: [ids[i]]);
      }
      await _invalidateSessionReview(txn, sessionId);
    });
  }

  Future<int> removeExerciseFromSession(int id) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query('session_exercises', columns: ['session_id'], where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) return 0;
      final result = await txn.delete('session_exercises', where: 'id = ?', whereArgs: [id]);
      await _invalidateSessionReview(txn, rows.first['session_id'] as int);
      return result;
    });
  }

  Future<int> deleteExerciseLibraryEntry(int id) async {
    final db = await database;
    final linked = await db.query('session_exercises', columns: ['id'],
      where: 'exercise_id = ?', whereArgs: [id], limit: 1);
    if (linked.isNotEmpty) throw StateError('لا يمكن حذف تدريب مرتبط بوحدة تدريبية؛ أزله من الوحدات أولاً');
    return db.delete('exercise_library', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> addTrainingProgram({required String name, required String startDate, String? season, String? endDate, String? objective}) async {
    return (await database).insert('training_programs', {
      'name': name.trim(), 'season': season, 'start_date': startDate,
      'end_date': endDate, 'objective': objective, 'status': 'نشط',
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> getTrainingPrograms() async =>
      (await database).query('training_programs', orderBy: 'start_date DESC, id DESC');

  /// Replaces the athlete roster attached to a program in one transaction.
  Future<void> setTrainingProgramAthletes(int programId, List<int> athleteIds) async {
    final db = await database;
    await db.transaction((txn) async {
      final program = await txn.query('training_programs', columns: ['id'],
        where: 'id = ?', whereArgs: [programId], limit: 1);
      if (program.isEmpty) throw StateError('البرنامج غير موجود');

      final uniqueIds = athleteIds.toSet().toList()..sort();
      for (final athleteId in uniqueIds) {
        final athlete = await txn.query('athletes', columns: ['id'],
          where: 'id = ?', whereArgs: [athleteId], limit: 1);
        if (athlete.isEmpty) throw StateError('أحد المصارعين المحددين غير موجود');
      }
      final existingRows = await txn.query('training_program_athletes',
        columns: ['athlete_id'], where: 'program_id = ?', whereArgs: [programId]);
      final existingIds = existingRows.map((row) => row['athlete_id'] as int).toList()..sort();
      if (existingIds.length == uniqueIds.length &&
          existingIds.asMap().entries.every((entry) => entry.value == uniqueIds[entry.key])) {
        return;
      }

      await txn.delete('training_program_athletes',
        where: 'program_id = ?', whereArgs: [programId]);
      for (final athleteId in uniqueIds) {
        await txn.insert('training_program_athletes', {
          'program_id': programId,
          'athlete_id': athleteId,
          'created_at': DateTime.now().toIso8601String(),
        });
      }
      await _invalidateProgramReview(txn, programId,
        reason: 'تغيير قائمة المصارعين المرتبطين بالبرنامج التدريبي؛ يلزم إعادة مراجعة واعتماد البرنامج');
    });
  }


  /// Saves coach-selected individual development objectives for athletes
  /// already linked to this shared program. Empty selections remove prior
  /// individual objectives for the program.
  Future<void> setProgramAthleteObjectives(
    int programId,
    Map<int, List<String>> objectivesByAthlete,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      final program = await txn.query('training_programs',
        columns: ['id'], where: 'id = ?', whereArgs: [programId], limit: 1);
      if (program.isEmpty) throw StateError('البرنامج غير موجود');

      final linkedRows = await txn.query('training_program_athletes',
        columns: ['athlete_id'], where: 'program_id = ?', whereArgs: [programId]);
      final linkedIds = linkedRows.map((row) => row['athlete_id'] as int).toSet();
      for (final athleteId in objectivesByAthlete.keys) {
        if (!linkedIds.contains(athleteId)) {
          throw StateError('لا يمكن ربط هدف فردي بمصارع غير مرتبط بالبرنامج');
        }
      }

      await txn.delete('program_athlete_objectives',
        where: 'program_id = ?', whereArgs: [programId]);
      final now = DateTime.now().toIso8601String();
      for (final entry in objectivesByAthlete.entries) {
        final uniqueNames = entry.value.map((name) => name.trim())
          .where((name) => name.isNotEmpty).toSet();
        for (final name in uniqueNames) {
          await txn.insert('program_athlete_objectives', {
            'program_id': programId,
            'athlete_id': entry.key,
            'capacity_name': name,
            'selection_source': 'coach',
            'selection_reason': 'هدف فردي اختاره المدرب بعد مراجعة بيانات المصارع',
            'created_at': now,
          });
        }
      }
      await _invalidateProgramReview(txn, programId,
        reason: 'تحديث الأهداف الفردية للمصارعين؛ يلزم إعادة مراجعة واعتماد البرنامج');
    });
  }

  Future<List<Map<String, Object?>>> getProgramAthleteObjectives(int programId) async =>
      (await database).rawQuery('''
        SELECT pao.*, a.name AS athlete_name
        FROM program_athlete_objectives pao
        JOIN athletes a ON a.id = pao.athlete_id
        WHERE pao.program_id = ?
        ORDER BY a.name COLLATE NOCASE, pao.capacity_name COLLATE NOCASE
      ''', [programId]);

  Future<List<Map<String, Object?>>> getTrainingProgramsForAthlete(int athleteId) async =>
      (await database).rawQuery('''
        SELECT p.*
        FROM training_programs p
        INNER JOIN training_program_athletes pa ON pa.program_id = p.id
        WHERE pa.athlete_id = ?
        ORDER BY p.start_date DESC, p.id DESC
      ''', [athleteId]);

  Future<List<Map<String, Object?>>> getTrainingProgramAthletes(int programId) async =>
      (await database).rawQuery('''
        SELECT a.*, t.name AS team_name
        FROM training_program_athletes pa
        JOIN athletes a ON a.id = pa.athlete_id
        LEFT JOIN teams t ON t.id = a.team_id
        WHERE pa.program_id = ?
        ORDER BY a.name COLLATE NOCASE
      ''', [programId]);

  Future<int> updateTrainingProgram(
    int id, {required String name, String? season, required String startDate,
    String? endDate, required String objective}
  ) async {
    if (name.trim().isEmpty || objective.trim().isEmpty) {
      throw ArgumentError('اسم البرنامج والهدف العام مطلوبان');
    }
    if (endDate != null && DateTime.parse(endDate).isBefore(DateTime.parse(startDate))) {
      throw ArgumentError('تاريخ نهاية البرنامج لا يسبق تاريخ بدايته');
    }
    final db = await database;
    return db.transaction((txn) async {
      final result = await txn.update('training_programs', {
        'name': name.trim(), 'season': season?.trim().isEmpty == true ? null : season?.trim(),
        'start_date': startDate, 'end_date': endDate,
        'objective': objective.trim(),
      }, where: 'id = ?', whereArgs: [id]);
      if (result > 0) {
        await _invalidateProgramReview(txn, id, reason: 'تعديل اسم البرنامج أو موسمه أو مدته أو هدفه');
      }
      return result;
    });
  }



  Future<int> deleteTrainingProgram(int id) async =>
      (await database).delete('training_programs', where: 'id = ?', whereArgs: [id]);

  /// Stable snapshots bind approvals to the exact plan, unit and exercise content.
  Future<String> _sessionApprovalSnapshot(Transaction txn, int sessionId) async {
    final rows = await txn.query('training_sessions',
      where: 'id = ?', whereArgs: [sessionId], limit: 1);
    if (rows.isEmpty) throw StateError('الوحدة التدريبية غير موجودة');
    final unit = Map<String, Object?>.from(rows.first)
      ..remove('approved_content_snapshot')
      ..remove('approved_by')
      ..remove('approved_at')
      ..remove('review_status')
      ..remove('review_notes')
      ..remove('completed')
      ..remove('actual_rpe');
    final exercises = await txn.rawQuery('''
      SELECT se.id, se.exercise_id, se.order_index, se.objective_link,
             se.sets, se.reps, se.work_seconds, se.rest_seconds,
             se.intensity, se.coach_notes,
             e.exercise_name, e.category, e.description, e.execution_steps,
             e.target_capacities, e.age_group, e.wrestling_style, e.equipment,
             e.dosage_notes, e.safety_notes, e.source_title, e.source_author,
             e.source_year, e.source_page, e.source_url, e.review_status,
             e.wrestling_situation, e.technical_focus, e.common_errors,
             e.progression, e.regression, e.contraindications
      FROM session_exercises se
      JOIN exercise_library e ON e.id = se.exercise_id
      WHERE se.session_id = ?
      ORDER BY se.order_index ASC, se.id ASC
    ''', [sessionId]);
    final individualAssignments = await txn.rawQuery('''
      SELECT sea.id, sea.session_exercise_id, sea.session_id, sea.program_id,
             sea.athlete_id, sea.objective_name, sea.assignment_source,
             sea.coach_notes, sea.created_at, a.name AS athlete_name
      FROM session_exercise_athlete_assignments sea
      JOIN athletes a ON a.id = sea.athlete_id
      WHERE sea.session_id = ?
      ORDER BY sea.session_exercise_id ASC, a.name COLLATE NOCASE
    ''', [sessionId]);
    return jsonEncode({
      'unit': unit,
      'exercises': exercises,
      'individual_assignments': individualAssignments,
    });
  }

  Future<String> _programApprovalSnapshot(Transaction txn, int programId) async {
    final rows = await txn.query('training_programs',
      where: 'id = ?', whereArgs: [programId], limit: 1);
    if (rows.isEmpty) throw StateError('البرنامج التدريبي غير موجود');
    final program = Map<String, Object?>.from(rows.first)
      ..remove('approved_content_snapshot')
      ..remove('approved_by')
      ..remove('approved_at')
      ..remove('review_status')
      ..remove('review_notes');
    final rosterRows = await txn.query('training_program_athletes',
      columns: ['athlete_id'], where: 'program_id = ?', whereArgs: [programId],
      orderBy: 'athlete_id ASC');
    final rosterIds = rosterRows.map((row) => row['athlete_id'] as int).toList();
    final individualObjectives = await txn.query('program_athlete_objectives',
      where: 'program_id = ?', whereArgs: [programId],
      orderBy: 'athlete_id ASC, capacity_name COLLATE NOCASE ASC, id ASC');
    final sessions = await txn.query('training_sessions',
      where: 'program_id = ?', whereArgs: [programId],
      orderBy: 'session_date ASC, id ASC');
    final units = <Map<String, Object?>>[];
    for (final session in sessions) {
      final unitId = session['id'] as int;
      units.add({
        'session_id': unitId,
        'session_status': session['review_status'],
        'approved_snapshot': session['approved_content_snapshot'],
        'current_snapshot': await _sessionApprovalSnapshot(txn, unitId),
      });
    }
    return jsonEncode({
      'program': program,
      'athlete_ids': rosterIds,
      'individual_objectives': individualObjectives,
      'units': units,
    });
  }

  Future<bool> _approvalSnapshotsMatch(
    Transaction txn, int programId, int sessionId,
  ) async {
    final programs = await txn.query('training_programs',
      columns: ['approved_content_snapshot'],
      where: 'id = ?', whereArgs: [programId], limit: 1);
    final sessions = await txn.query('training_sessions',
      columns: ['approved_content_snapshot'],
      where: 'id = ?', whereArgs: [sessionId], limit: 1);
    if (programs.isEmpty || sessions.isEmpty) return false;
    final savedProgram = programs.first['approved_content_snapshot']?.toString();
    final savedSession = sessions.first['approved_content_snapshot']?.toString();
    if (savedProgram == null || savedProgram.isEmpty ||
        savedSession == null || savedSession.isEmpty) return false;
    return savedSession == await _sessionApprovalSnapshot(txn, sessionId) &&
        savedProgram == await _programApprovalSnapshot(txn, programId);
  }

  Future<void> _invalidateProgramReview(Transaction txn, int programId, {String reason = 'تعديل الوحدات التابعة للبرنامج'}) async {
    final rows = await txn.query('training_programs', columns: ['review_status'],
      where: 'id = ?', whereArgs: [programId], limit: 1);
    if (rows.isEmpty) return;
    final wasApproved = rows.first['review_status'] == 'approved';
    await txn.update('training_programs', {
      'review_status': 'draft', 'approved_by': null, 'approved_at': null,
      'review_notes': null, 'approved_content_snapshot': null,
    }, where: 'id = ?', whereArgs: [programId]);
    if (wasApproved) {
      await txn.insert('training_program_reviews', {
        'program_id': programId, 'action': 'approval_revoked', 'coach_name': 'النظام',
        'notes': reason, 'created_at': DateTime.now().toIso8601String(),
      });
    }
  }

  Future<List<String>> _getProgramReviewIssues(Transaction txn, int programId) async {
    final programs = await txn.query('training_programs',
      where: 'id = ?', whereArgs: [programId], limit: 1);
    if (programs.isEmpty) return ['البرنامج غير موجود'];
    final program = programs.first;
    final issues = <String>[];
    if (program['name']?.toString().trim().isNotEmpty != true) issues.add('اسم البرنامج غير محدد');
    if (program['objective']?.toString().trim().isNotEmpty != true) issues.add('الهدف العام للبرنامج غير محدد');
    final units = await txn.query('training_sessions',
      columns: ['id', 'session_date', 'review_status', 'approved_content_snapshot'],
      where: 'program_id = ?', whereArgs: [programId],
      orderBy: 'session_date ASC, id ASC');
    if (units.isEmpty) issues.add('يجب إضافة وحدة تدريبية واحدة على الأقل');
    for (final unit in units) {
      if (unit['review_status'] != 'approved') {
        issues.add('الوحدة بتاريخ ${unit['session_date']} لم تعتمد من المدرب');
        continue;
      }
      final saved = unit['approved_content_snapshot']?.toString();
      if (saved == null || saved.isEmpty ||
          saved != await _sessionApprovalSnapshot(txn, unit['id'] as int)) {
        issues.add('تغير محتوى الوحدة بتاريخ ${unit['session_date']} بعد اعتمادها؛ أعد مراجعتها أولاً');
      }
    }
    return issues;
  }

  Future<List<String>> getProgramReviewIssues(int programId) async {
    final db = await database;
    return db.transaction((txn) => _getProgramReviewIssues(txn, programId));
  }

  Future<void> submitTrainingProgramForReview(int programId, {required String coachName, String? notes}) async {
    if (coachName.trim().isEmpty) throw ArgumentError('اسم المدرب مطلوب');
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('training_programs',
        columns: ['review_status'], where: 'id = ?', whereArgs: [programId], limit: 1);
      if (rows.isEmpty) throw StateError('البرنامج غير موجود');
      if (rows.first['review_status'] == 'pending_review' || rows.first['review_status'] == 'approved') {
        throw StateError('البرنامج قيد المراجعة بالفعل أو معتمد؛ لا يمكن إعادة إرساله بهذه الحالة');
      }
      final issues = await _getProgramReviewIssues(txn, programId);
      if (issues.isNotEmpty) throw StateError(issues.join('؛ '));
      await txn.update('training_programs', {
        'review_status': 'pending_review', 'approved_by': null, 'approved_at': null,
        'review_notes': notes?.trim(), 'approved_content_snapshot': null,
      }, where: 'id = ?', whereArgs: [programId]);
      await txn.insert('training_program_reviews', {
        'program_id': programId, 'action': 'submitted', 'coach_name': coachName.trim(),
        'notes': notes?.trim(), 'created_at': DateTime.now().toIso8601String(),
      });
    });
  }

  Future<void> reviewTrainingProgram(int programId, {required bool approve, required String coachName, required bool acknowledgedRead, required bool acceptedResponsibility, String? notes}) async {
    if (coachName.trim().isEmpty) throw ArgumentError('اسم المدرب مطلوب');
    if (approve && (!acknowledgedRead || !acceptedResponsibility)) {
      throw StateError('يلزم إقرار المدرب بقراءة البرنامج وتحمل مسؤولية قرار اعتماده وتطبيقه');
    }
    if (!approve && (notes?.trim().isEmpty ?? true)) {
      throw ArgumentError('سبب رفض البرنامج مطلوب حتى يتمكن المدرب من تعديله وإعادة إرساله');
    }
    final recordedNotes = approve
        ? '${notes?.trim() ?? ''}\nإقرار المدرب: قرأت البرنامج وراجعته، وأتحمل مسؤولية قرار اعتماده وتطبيقه.'
        : notes!.trim();
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query('training_programs', columns: ['review_status'],
        where: 'id = ?', whereArgs: [programId], limit: 1);
      if (rows.isEmpty || rows.first['review_status'] != 'pending_review') {
        throw StateError('يجب إرسال البرنامج للمراجعة أولاً');
      }
      if (approve) {
        final issues = await _getProgramReviewIssues(txn, programId);
        if (issues.isNotEmpty) throw StateError(issues.join('؛ '));
      }
      final snapshot = approve ? await _programApprovalSnapshot(txn, programId) : null;
      await txn.update('training_programs', {
        'review_status': approve ? 'approved' : 'rejected',
        'approved_by': approve ? coachName.trim() : null,
        'approved_at': approve ? now : null,
        'review_notes': recordedNotes,
        'approved_content_snapshot': snapshot,
      }, where: 'id = ?', whereArgs: [programId]);
      await txn.insert('training_program_reviews', {
        'program_id': programId, 'action': approve ? 'approved' : 'rejected',
        'coach_name': coachName.trim(), 'notes': recordedNotes, 'created_at': now,
      });
      if (approve && snapshot != null) {
        await txn.insert('training_approval_history', {
          'entity_type': 'program', 'entity_id': programId,
          'parent_program_id': programId, 'coach_name': coachName.trim(),
          'approved_at': now,
          'declaration_text': 'أقر المدرب بأنه قرأ البرنامج وراجع أهدافه ومراحله وخطته ووحداته التابعة، ويتحمل مسؤولية قرار اعتماده وتطبيقه.',
          'acknowledged_read': 1, 'accepted_responsibility': 1,
          'content_snapshot': snapshot, 'review_notes': notes?.trim(),
        });
      }
    });
  }

  Future<List<Map<String, Object?>>> getTrainingProgramReviews(int programId) async =>
      (await database).query('training_program_reviews', where: 'program_id = ?',
        whereArgs: [programId], orderBy: 'created_at DESC, id DESC');

  Future<List<Map<String, Object?>>> getTrainingApprovalHistory({
    required String entityType, required int entityId,
  }) async {
    if (entityType != 'program' && entityType != 'session') {
      throw ArgumentError('نوع سجل الاعتماد غير مدعوم');
    }
    return (await database).query('training_approval_history',
      where: 'entity_type = ? AND entity_id = ?',
      whereArgs: [entityType, entityId], orderBy: 'approved_at DESC, id DESC');
  }

  Future<int> addTrainingSession({
    required int programId, required String sessionDate, required String phase,
    required String objective, required int durationMinutes, required String intensity,
    String? warmup, required String mainContent, String? cooldown, String? notes,
    int? warmupMinutes, int? mainMinutes, int? cooldownMinutes,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final id = await txn.insert('training_sessions', {
        'program_id': programId, 'session_date': sessionDate, 'phase': phase,
        'objective': objective.trim(), 'duration_minutes': durationMinutes,
        'intensity': intensity, 'warmup': warmup, 'main_content': mainContent.trim(),
        'cooldown': cooldown, 'warmup_minutes': warmupMinutes,
        'main_minutes': mainMinutes, 'cooldown_minutes': cooldownMinutes,
        'notes': notes, 'created_at': DateTime.now().toIso8601String(),
      });
      await _invalidateProgramReview(txn, programId, reason: 'إضافة وحدة تدريبية جديدة إلى البرنامج');
      return id;
    });
  }

  /// Updates the unit's planned content and invalidates prior coach approvals.
  Future<int> updateTrainingSession({
    required int id,
    required String sessionDate,
    required String phase,
    required String objective,
    required int durationMinutes,
    required String intensity,
    String? warmup,
    required String mainContent,
    String? cooldown,
    String? notes,
    int? warmupMinutes,
    int? mainMinutes,
    int? cooldownMinutes,
  }) async {
    if (objective.trim().isEmpty || mainContent.trim().isEmpty || durationMinutes <= 0) {
      throw ArgumentError('الهدف والمحتوى الرئيسي والزمن الصحيح للوحدة مطلوبون');
    }
    final db = await database;
    return db.transaction((txn) async {
      final result = await txn.update('training_sessions', {
        'session_date': sessionDate,
        'phase': phase,
        'objective': objective.trim(),
        'duration_minutes': durationMinutes,
        'intensity': intensity,
        'warmup': warmup?.trim(),
        'main_content': mainContent.trim(),
        'cooldown': cooldown?.trim(),
        'warmup_minutes': warmupMinutes,
        'main_minutes': mainMinutes,
        'cooldown_minutes': cooldownMinutes,
        'notes': notes?.trim(),
        'completed': 0,
      }, where: 'id = ?', whereArgs: [id]);
      if (result > 0) {
        await _invalidateSessionReview(txn, id);
      }
      return result;
    });
  }

  Future<List<Map<String, Object?>>> getTrainingSessions(int programId) async =>
      (await database).query('training_sessions', where: 'program_id = ?', whereArgs: [programId], orderBy: 'session_date ASC, id ASC');

  Future<void> _invalidateSessionReview(Transaction txn, int sessionId) async {
    final rows = await txn.query('training_sessions', columns: ['review_status','program_id'],
      where: 'id = ?', whereArgs: [sessionId], limit: 1);
    if (rows.isEmpty) return;
    final wasApproved = rows.first['review_status'] == 'approved';
    final programId = rows.first['program_id'] as int;
    await txn.update('training_sessions', {
      'review_status': 'draft', 'approved_by': null, 'approved_at': null,
      'review_notes': null, 'approved_content_snapshot': null,
      'completed': 0,
    }, where: 'id = ?', whereArgs: [sessionId]);
    if (wasApproved) {
      await txn.insert('training_session_reviews', {
        'session_id': sessionId, 'action': 'approval_revoked',
        'coach_name': 'النظام', 'notes': 'إلغاء الاعتماد بسبب تعديل محتوى الوحدة أو تدريباتها',
        'created_at': DateTime.now().toIso8601String(),
      });
    }
    await _invalidateProgramReview(txn, programId, reason: 'تعديل أو إعادة مراجعة وحدة تابعة للبرنامج');
  }

  Future<List<String>> _getSessionReviewIssues(Transaction txn, int sessionId) async {
    final units = await txn.query('training_sessions',
      where: 'id = ?', whereArgs: [sessionId], limit: 1);
    if (units.isEmpty) return ['الوحدة غير موجودة'];
    final unit = units.first;
    final issues = <String>[];
    if ((unit['objective']?.toString().trim().isEmpty ?? true)) issues.add('الهدف الرئيسي للوحدة غير محدد');
    if ((unit['main_content']?.toString().trim().isEmpty ?? true)) issues.add('محتوى الجزء الرئيسي غير محدد');
    final timingValues = <Object?>[unit['warmup_minutes'], unit['main_minutes'], unit['cooldown_minutes']];
    if (timingValues.any((v) => v != null)) {
      final minutes = timingValues.map((v) => v is num ? v.toInt() : null).toList();
      if (minutes.any((v) => v == null || v <= 0)) {
        issues.add('إذا حُدد زمن أجزاء الوحدة، يجب تحديد زمن الإحماء والجزء الرئيسي والتهدئة جميعًا بقيم موجبة');
      } else if (minutes.fold<int>(0, (sum, value) => sum + value!) != (unit['duration_minutes'] as num).toInt()) {
        issues.add('مجموع أزمنة أجزاء الوحدة يجب أن يساوي زمن الوحدة الكلي');
      }
    }
    final exercises = await txn.rawQuery('''
      SELECT se.*, e.exercise_name, e.wrestling_situation, e.technical_focus,
             e.review_status AS exercise_review_status
      FROM session_exercises se
      JOIN exercise_library e ON e.id = se.exercise_id
      WHERE se.session_id = ?
      ORDER BY se.order_index ASC, se.id ASC
    ''', [sessionId]);
    if (exercises.isEmpty) issues.add('يجب إضافة تدريب واحد معتمد على الأقل');
    for (final e in exercises) {
      final name = e['exercise_name']?.toString() ?? 'تدريب';
      if (e['exercise_review_status'] != 'coach_approved') {
        issues.add('التدريب «$name» لم يعد معتمدًا من المدرب');
      }
      if (e['objective_link']?.toString().trim().isNotEmpty != true) issues.add('حدد ارتباط تدريب «$name» بهدف الوحدة');
      if (e['wrestling_situation']?.toString().trim().isNotEmpty != true) issues.add('حدد الموقف المصارعي لتدريب «$name»');
      if (e['technical_focus']?.toString().trim().isNotEmpty != true) issues.add('حدد التركيز الفني لتدريب «$name»');
    }
    final assignments = await txn.rawQuery('''
      SELECT sea.athlete_id, sea.objective_name, a.name AS athlete_name
      FROM session_exercise_athlete_assignments sea
      JOIN athletes a ON a.id = sea.athlete_id
      WHERE sea.session_id = ?
      ORDER BY sea.session_exercise_id ASC, a.name COLLATE NOCASE
    ''', [sessionId]);
    final objectives = await txn.query('program_athlete_objectives',
      where: 'program_id = ?', whereArgs: [unit['program_id'] as int]);
    final assignmentIssues = TrainingCompatibilityEngine.validateIndividualAssignments(
      assignments: assignments,
      individualObjectives: objectives,
      context: 'الوحدة بتاريخ ${unit['session_date']}',
    );
    issues.addAll(assignmentIssues.where((issue) => issue.blocking).map((issue) => issue.detail));
    return issues;
  }

  Future<List<String>> getSessionReviewIssues(int sessionId) async {
    final db = await database;
    return db.transaction((txn) => _getSessionReviewIssues(txn, sessionId));
  }

  Future<void> submitTrainingSessionForReview(int sessionId, {required String coachName, String? notes}) async {
    if (coachName.trim().isEmpty) throw ArgumentError('اسم المدرب مطلوب');
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('training_sessions', columns: ['review_status'],
        where: 'id = ?', whereArgs: [sessionId], limit: 1);
      if (rows.isEmpty) throw StateError('الوحدة غير موجودة');
      if (rows.first['review_status'] == 'pending_review' || rows.first['review_status'] == 'approved') {
        throw StateError('الوحدة قيد المراجعة بالفعل أو معتمدة؛ لا يمكن إعادة إرسالها بهذه الحالة');
      }
      final issues = await _getSessionReviewIssues(txn, sessionId);
      if (issues.isNotEmpty) throw StateError(issues.join('؛ '));
      await txn.update('training_sessions', {
        'review_status':'pending_review','approved_by':null,'approved_at':null,
        'review_notes':notes?.trim(),'approved_content_snapshot':null,
      }, where:'id = ?', whereArgs:[sessionId]);
      await txn.insert('training_session_reviews', {
        'session_id':sessionId,'action':'submitted','coach_name':coachName.trim(),
        'notes':notes?.trim(),'created_at':DateTime.now().toIso8601String(),
      });
    });
  }

  Future<void> reviewTrainingSession(int sessionId, {required bool approve, required String coachName, required bool acknowledgedRead, required bool acceptedResponsibility, String? notes}) async {
    if (coachName.trim().isEmpty) throw ArgumentError('اسم المدرب مطلوب');
    if (approve && (!acknowledgedRead || !acceptedResponsibility)) {
      throw StateError('يلزم إقرار المدرب بقراءة الوحدة وتحمل مسؤولية قرار اعتمادها وتطبيقها');
    }
    if (!approve && (notes?.trim().isEmpty ?? true)) {
      throw ArgumentError('سبب رفض الوحدة مطلوب حتى يتمكن المدرب من تعديلها وإعادة إرسالها');
    }
    final recordedNotes = approve
        ? '${notes?.trim() ?? ''}\nإقرار المدرب: قرأت الوحدة وراجعت محتوياتها، وأتحمل مسؤولية قرار اعتمادها وتطبيقها.'
        : notes!.trim();
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query('training_sessions',
        columns:['review_status','program_id'], where:'id = ?', whereArgs:[sessionId], limit:1);
      if (rows.isEmpty || rows.first['review_status'] != 'pending_review') {
        throw StateError('يجب إرسال الوحدة للمراجعة أولاً');
      }
      if (approve) {
        final issues = await _getSessionReviewIssues(txn, sessionId);
        if (issues.isNotEmpty) throw StateError(issues.join('؛ '));
      }
      final snapshot = approve ? await _sessionApprovalSnapshot(txn, sessionId) : null;
      final parentProgramId = rows.first['program_id'] as int?;
      await txn.update('training_sessions', {
        'review_status': approve ? 'approved' : 'rejected',
        'approved_by': approve ? coachName.trim() : null,
        'approved_at': approve ? now : null,
        'review_notes': recordedNotes,
        'approved_content_snapshot': snapshot,
      }, where:'id = ?', whereArgs:[sessionId]);
      await txn.insert('training_session_reviews', {
        'session_id':sessionId,'action':approve ? 'approved' : 'rejected',
        'coach_name':coachName.trim(),'notes':recordedNotes,'created_at':now,
      });
      if (approve && snapshot != null) {
        await txn.insert('training_approval_history', {
          'entity_type': 'session', 'entity_id': sessionId,
          'parent_program_id': parentProgramId, 'coach_name': coachName.trim(),
          'approved_at': now,
          'declaration_text': 'أقر المدرب بأنه قرأ الوحدة وراجع أهدافها وتدريباتها وجرعاتها وتوزيعها الزمني وملاحظات السلامة، ويتحمل مسؤولية قرار اعتمادها وتطبيقها.',
          'acknowledged_read': 1, 'accepted_responsibility': 1,
          'content_snapshot': snapshot, 'review_notes': notes?.trim(),
        });
      }
      if (parentProgramId != null) {
        await _invalidateProgramReview(txn, parentProgramId,
          reason: 'تغيرت حالة اعتماد إحدى الوحدات التابعة للبرنامج');
      }
    });
  }

  Future<List<Map<String,Object?>>> getTrainingSessionReviews(int sessionId) async =>
      (await database).query('training_session_reviews', where:'session_id = ?', whereArgs:[sessionId], orderBy:'created_at DESC, id DESC');

  Future<int> updateTrainingSessionStatus(int id, {required bool completed}) async {
    final db = await database;
    if (!completed) {
      return db.update('training_sessions', {'completed': 0},
        where: 'id = ?', whereArgs: [id]);
    }
    final result = await db.transaction((txn) async {
      final rows = await txn.query('training_sessions',
        columns: ['program_id','review_status'],
        where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) throw StateError('الوحدة التدريبية غير موجودة');
      final programId = rows.first['program_id'] as int;
      final program = await txn.query('training_programs',
        columns: ['review_status'],
        where: 'id = ?', whereArgs: [programId], limit: 1);
      if (program.isEmpty || program.first['review_status'] != 'approved' ||
          rows.first['review_status'] != 'approved') {
        throw StateError('لا يمكن تسجيل تنفيذ الوحدة قبل اعتماد البرنامج والوحدة من المدرب');
      }
      if (!await _approvalSnapshotsMatch(txn, programId, id)) {
        await _invalidateSessionReview(txn, id);
        return -1;
      }
      return txn.update('training_sessions', {'completed': 1},
        where: 'id = ?', whereArgs: [id]);
    });
    if (result == -1) {
      throw StateError('تغير محتوى البرنامج أو الوحدة بعد المراجعة؛ أُلغي الاعتماد ويلزم إعادة مراجعة المدرب.');
    }
    return result;
  }

  Future<int> deleteTrainingSession(int id) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query('training_sessions', columns: ['program_id'],
        where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) return 0;
      final programId = rows.first['program_id'] as int;
      final result = await txn.delete('training_sessions', where: 'id = ?', whereArgs: [id]);
      await _invalidateProgramReview(txn, programId, reason: 'حذف وحدة تدريبية من البرنامج');
      return result;
    });
  }


  /// Saves the athlete's post-session rating of perceived exertion (0-10).
  /// Internal session load = session RPE × actual duration in minutes.
  Future<int> saveTrainingLoad({
    required int sessionId,
    required int athleteId,
    required double rpe,
    required int actualDurationMinutes,
    String? notes,
  }) async {
    if (rpe < 0 || rpe > 10) throw ArgumentError('يجب أن تكون قيمة RPE بين 0 و10');
    if (actualDurationMinutes <= 0) throw ArgumentError('مدة الوحدة الفعلية يجب أن تكون أكبر من صفر');
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final result = await db.transaction((txn) async {
      final sessions = await txn.rawQuery('''
        SELECT s.review_status AS session_status,
               s.completed AS completed,
               s.program_id AS program_id,
               p.review_status AS program_status,
               EXISTS(
                 SELECT 1 FROM training_program_athletes pa
                 WHERE pa.program_id = s.program_id AND pa.athlete_id = ?
               ) AS athlete_is_rostered
        FROM training_sessions s
        JOIN training_programs p ON p.id = s.program_id
        WHERE s.id = ? LIMIT 1
      ''', [athleteId, sessionId]);
      if (sessions.isEmpty) throw StateError('الوحدة التدريبية غير موجودة');
      final session = sessions.first;
      if ((session['athlete_is_rostered'] as int? ?? 0) != 1) {
        throw StateError('هذا المصارع غير مسجل ضمن قائمة مصارعي البرنامج المرتبط بهذه الوحدة');
      }
      if (session['program_status'] != 'approved' || session['session_status'] != 'approved') {
        throw StateError('لا يمكن تسجيل الحمل قبل اعتماد البرنامج والوحدة من المدرب');
      }
      if ((session['completed'] as int? ?? 0) != 1) {
        throw StateError('يجب تسجيل الوحدة كمكتملة بعد تنفيذها قبل إدخال الحمل التدريبي');
      }
      if (!await _approvalSnapshotsMatch(txn, session['program_id'] as int, sessionId)) {
        await _invalidateSessionReview(txn, sessionId);
        return -1;
      }
      return txn.insert('training_load_records', {
        'session_id': sessionId,
        'athlete_id': athleteId,
        'rpe': rpe,
        'actual_duration_minutes': actualDurationMinutes,
        'session_load': rpe * actualDurationMinutes,
        'notes': notes,
        'recorded_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    if (result == -1) {
      throw StateError('محتوى البرنامج أو الوحدة تغير بعد الاعتماد؛ أُلغي الاعتماد ويلزم إعادة المراجعة قبل تسجيل الحمل.');
    }
    return result;
  }

  Future<List<Map<String, Object?>>> getAthleteTrainingLoads(int athleteId, {int limit = 30}) async {
    return (await database).rawQuery('''
      SELECT l.*, s.session_date, s.phase, s.objective, s.program_id, p.name AS program_name
      FROM training_load_records l
      JOIN training_sessions s ON s.id = l.session_id
      JOIN training_programs p ON p.id = s.program_id
      WHERE l.athlete_id = ?
      ORDER BY s.session_date DESC, l.id DESC
      LIMIT ?
    ''', [athleteId, limit]);
  }

  Future<double> getAthleteTrainingLoadBetween(int athleteId, String startIso, String endIso) async {
    final rows = await (await database).rawQuery('''
      SELECT COALESCE(SUM(l.session_load), 0) AS total
      FROM training_load_records l
      JOIN training_sessions s ON s.id = l.session_id
      WHERE l.athlete_id = ? AND s.session_date >= ? AND s.session_date < ?
    ''', [athleteId, startIso, endIso]);
    return (rows.first['total'] as num).toDouble();
  }

  Future<int> saveAthleteResponse({
    required int athleteId, required int sessionId, required String responseStage,
    required int fatigueLevel, int? readinessLevel, int? sleepQuality, int? moodLevel,
    required int sorenessLevel, required int painScore,
    String? painLocation, String? symptoms, String? notes,
  }) async {
    if (!{'pre','post'}.contains(responseStage)) throw ArgumentError('مرحلة تسجيل الاستجابة غير صحيحة');
    if (fatigueLevel < 1 || fatigueLevel > 5 || sorenessLevel < 1 || sorenessLevel > 5 || painScore < 0 || painScore > 10) {
      throw ArgumentError('راجع درجات التعب والألم');
    }
    if (responseStage == 'pre' && (readinessLevel == null || sleepQuality == null || moodLevel == null)) {
      throw ArgumentError('استكمل الاستعداد والنوم والحالة المزاجية قبل الوحدة');
    }
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT s.program_id, s.completed,
             EXISTS(
               SELECT 1 FROM training_program_athletes pa
               WHERE pa.program_id = s.program_id AND pa.athlete_id = ?
             ) AS athlete_is_rostered
      FROM training_sessions s
      WHERE s.id = ? LIMIT 1
    ''', [athleteId, sessionId]);
    if (rows.isEmpty) throw StateError('الوحدة التدريبية غير موجودة');
    if ((rows.first['athlete_is_rostered'] as int? ?? 0) != 1) {
      throw StateError('هذا المصارع غير مسجل ضمن قائمة مصارعي البرنامج المرتبط بهذه الوحدة');
    }
    final athlete = await db.query('athletes', columns:['id'], where:'id = ?', whereArgs:[athleteId], limit:1);
    if (athlete.isEmpty) throw StateError('المصارع غير موجود');
    if (responseStage == 'post' && (rows.first['completed'] as int? ?? 0) != 1) {
      throw StateError('لا يمكن تسجيل استجابة ما بعد الوحدة قبل تسجيل الوحدة كمكتملة');
    }
    return db.insert('athlete_response_records', {
      'athlete_id':athleteId, 'session_id':sessionId, 'response_stage':responseStage,
      'fatigue_level':fatigueLevel,
      'readiness_level':responseStage == 'pre' ? readinessLevel : null,
      'sleep_quality':responseStage == 'pre' ? sleepQuality : null,
      'mood_level':responseStage == 'pre' ? moodLevel : null,
      'soreness_level':sorenessLevel, 'pain_score':painScore,
      'pain_location':painLocation?.trim(), 'symptoms':symptoms?.trim(),
      'notes':notes?.trim(), 'recorded_at':DateTime.now().toIso8601String(),
    }, conflictAlgorithm:ConflictAlgorithm.replace);
  }

  Future<List<Map<String,Object?>>> getAthleteResponses(int athleteId, {int limit = 30}) async {
    return (await database).rawQuery('''
      SELECT r.*, s.session_date, s.objective, s.phase
      FROM athlete_response_records r
      JOIN training_sessions s ON s.id = r.session_id
      WHERE r.athlete_id = ?
      ORDER BY r.recorded_at DESC, r.id DESC LIMIT ?
    ''', [athleteId, limit]);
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
