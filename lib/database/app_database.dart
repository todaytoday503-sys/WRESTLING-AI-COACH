import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/athlete.dart';
import '../data/wrestling_exercise_seed.dart';
import '../data/wrestling_warmup_cooldown_seed.dart';
import '../services/training_compatibility_engine.dart';
import '../services/backup_import_preflight.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    final dbPath = join(await getDatabasesPath(), 'wrestling_ai_coach_hybrid.db');
    _database = await openDatabase(
      dbPath,
      version: 49,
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
        await _ensureSessionExerciseSectionColumns(db);
        await _ensureSessionExerciseAllocationColumns(db);
        await _ensureReferenceFileColumns(db);
        await _ensureApprovalSnapshotColumns(db);
        await _ensureApprovalHistoryTable(db);
        await _ensurePopulationSuitabilityReviewColumns(db);
        await _ensureSessionTaskExecutionColumns(db);
        await _ensureCustomAgeSuitabilityTable(db);
      },
    );

    // Seed the isolated sample roster once; the registry prevents duplicates.
    await ensureTrainingCapacityDefaults();
    await ensureDemoDataset();
    await ensureReferenceCatalogEntries();
    await ensureLoadRegulationReferenceEntries();
    await ensureWrestlingExerciseSeed();
    await ensureWrestlingWarmupCooldownSeedV1();
    await ensureGrecoCurriculumExerciseSuitabilityV1();
    await ensureYouthResistanceInferenceBatchV1();
    await ensureYouthTrunkAndCarryInferenceBatchV1();
    await ensureYouthPowerSpeedMobilitySuitabilityV1();
    await ensureYouthWrestlingSpecificSuitabilityV1();
    await ensureYouthFunctionalWrestlingSuitabilityV1();
    await ensureYouthRemainingLibrarySuitabilityV1();
    await ensureWrestlingPlusDoseEvidenceEnrichment();
    await ensureWrestlingPlusDoseEvidenceRecords();
    await ensureAdditionalYouthDoseEvidenceRecords();
    await ensureAdultFemaleDropJumpEvidenceRecord();
    await ensureAdditionalPopulationResearchSources();
    await ensureTestExerciseSuggestionSeeds();
    await ensureAydinGripTrainingEvidenceRecords();
    await ensureAdditionalFullTextWrestlingEvidence();
    await ensureFullTextStrengthAndSkillSources();
    await ensureRecentProgramLevelEvidenceSources();
    return _database!;
  }

  Future<void> _ensureCustomAgeSuitabilityTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exercise_population_custom_age_suitability(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        suitability_key TEXT NOT NULL UNIQUE,
        exercise_id INTEGER NOT NULL,
        age_group TEXT NOT NULL,
        age_min REAL NOT NULL,
        age_max REAL NOT NULL,
        suitability_status TEXT NOT NULL CHECK(suitability_status IN ('مناسب','مناسب بشروط','غير موصى به حاليًا')),
        training_level_guidance TEXT NOT NULL,
        prerequisites TEXT NOT NULL,
        regression_guidance TEXT NOT NULL,
        progression_guidance TEXT NOT NULL,
        rationale TEXT NOT NULL,
        evidence_basis TEXT NOT NULL DEFAULT 'scientific_principles_inference',
        source_id TEXT,
        source_page TEXT,
        source_section TEXT,
        review_status TEXT NOT NULL DEFAULT 'pending_scientific_review',
        coach_approval_status TEXT NOT NULL DEFAULT 'pending_coach_review',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY(exercise_id) REFERENCES exercise_library(id) ON DELETE CASCADE,
        FOREIGN KEY(source_id) REFERENCES exercise_evidence_sources(source_id) ON DELETE RESTRICT,
        CHECK(age_min >= 0 AND age_max >= age_min)
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_custom_age_suitability_match
      ON exercise_population_custom_age_suitability(exercise_id, age_group, age_min, age_max)
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exercise_population_custom_age_review_history(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        custom_suitability_id INTEGER NOT NULL,
        exercise_id INTEGER NOT NULL,
        age_group TEXT NOT NULL,
        review_stage TEXT NOT NULL CHECK(review_stage IN ('scientific','coach')),
        reviewer_name TEXT NOT NULL,
        previous_status TEXT NOT NULL,
        new_status TEXT NOT NULL,
        source_id TEXT,
        source_page TEXT,
        source_section TEXT,
        notes TEXT,
        reviewed_at TEXT NOT NULL,
        FOREIGN KEY(custom_suitability_id)
          REFERENCES exercise_population_custom_age_suitability(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_custom_age_review_history
      ON exercise_population_custom_age_review_history(custom_suitability_id, reviewed_at DESC, id DESC)
    ''');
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
        wrestling_style TEXT NOT NULL DEFAULT 'حرة',
        training_level TEXT NOT NULL DEFAULT 'متوسط',
        sex TEXT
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
      CREATE TABLE IF NOT EXISTS athlete_development_target_reviews(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        athlete_id INTEGER NOT NULL,
        target_name TEXT NOT NULL,
        source TEXT NOT NULL DEFAULT 'coach',
        rationale TEXT,
        status TEXT NOT NULL DEFAULT 'pending'
          CHECK(status IN ('pending','approved','rejected')),
        coach_note TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        UNIQUE(athlete_id, target_name),
        FOREIGN KEY(athlete_id) REFERENCES athletes(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_athlete_development_target_reviews
      ON athlete_development_target_reviews(athlete_id, status)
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
        target_rpe REAL CHECK(target_rpe IS NULL OR (target_rpe >= 0 AND target_rpe <= 10)),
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
      CREATE TABLE IF NOT EXISTS fuzzy_recommendation_decisions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        athlete_id INTEGER NOT NULL,
        session_id INTEGER NOT NULL,
        recommendation TEXT NOT NULL,
        output_score REAL NOT NULL,
        decision TEXT NOT NULL CHECK(decision IN ('accepted','rejected','modified')),
        coach_note TEXT,
        rule_trace_json TEXT NOT NULL,
        recorded_at TEXT NOT NULL,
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
        recommended_sets INTEGER,
        recommended_reps TEXT,
        recommended_work_seconds INTEGER,
        recommended_rest_seconds INTEGER,
        recommended_intensity TEXT,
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
        catalog_key TEXT,
        evidence_class TEXT NOT NULL DEFAULT 'coach_adaptation',
        evidence_note TEXT,
        dose_basis TEXT NOT NULL DEFAULT 'not_reported',
        dose_evidence_class TEXT NOT NULL DEFAULT 'not_established',
        dose_evidence_note TEXT,
        dose_source_title TEXT,
        dose_source_author TEXT,
        dose_source_year INTEGER,
        dose_source_page TEXT,
        dose_source_url TEXT,
        dose_protocol_population TEXT,
        dose_protocol_context TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS exercise_evidence_sources(
        source_id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        authors TEXT,
        year INTEGER,
        journal TEXT,
        volume_issue_pages TEXT,
        doi TEXT,
        url TEXT,
        source_type TEXT NOT NULL DEFAULT 'peer_reviewed_study',
        peer_reviewed INTEGER,
        quality_assessment TEXT,
        metadata_json TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_exercise_evidence_source_doi
      ON exercise_evidence_sources(doi) WHERE doi IS NOT NULL AND doi != ''
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exercise_dose_evidence(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        evidence_key TEXT NOT NULL UNIQUE,
        exercise_id INTEGER,
        candidate_exercise_name TEXT,
        source_id TEXT NOT NULL,
        dose_class TEXT NOT NULL CHECK(dose_class IN
          ('direct_protocol','scientifically_inferred','experimental_proposed','not_established')),
        age_group TEXT NOT NULL DEFAULT 'غير محدد',
        age_min REAL,
        age_max REAL,
        sex TEXT NOT NULL DEFAULT 'غير محدد',
        wrestling_style TEXT NOT NULL DEFAULT 'غير محدد',
        training_level TEXT NOT NULL DEFAULT 'غير محدد',
        training_age_years_min REAL,
        training_age_years_max REAL,
        maturation_status TEXT,
        sample_size INTEGER,
        sample_description TEXT,
        goal TEXT,
        season_phase TEXT,
        sets INTEGER,
        reps TEXT,
        work_seconds INTEGER,
        rest_between_reps_seconds INTEGER,
        rest_between_sets_seconds INTEGER,
        rest_protocol_text TEXT,
        sets_protocol_text TEXT,
        intensity_value REAL,
        intensity_unit TEXT,
        intensity_method TEXT,
        frequency_per_week REAL,
        intervention_weeks REAL,
        session_duration_seconds INTEGER,
        progression_description TEXT,
        execution_protocol TEXT,
        source_page TEXT,
        source_section TEXT,
        table_figure TEXT,
        reported_fields_json TEXT NOT NULL DEFAULT '[]',
        unreported_fields_json TEXT NOT NULL DEFAULT '[]',
        derived_fields_json TEXT NOT NULL DEFAULT '[]',
        applicability_json TEXT,
        limitations TEXT,
        safety_constraints TEXT,
        inference_rationale TEXT,
        review_status TEXT NOT NULL DEFAULT 'pending_scientific_review',
        coach_approval_status TEXT NOT NULL DEFAULT 'pending_coach_review',
        reviewer TEXT,
        reviewed_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY(exercise_id) REFERENCES exercise_library(id) ON DELETE SET NULL,
        FOREIGN KEY(source_id) REFERENCES exercise_evidence_sources(source_id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_exercise_dose_evidence_match
      ON exercise_dose_evidence(age_group, sex, wrestling_style, training_level, dose_class)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_exercise_dose_evidence_exercise
      ON exercise_dose_evidence(exercise_id, review_status)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS exercise_population_suitability(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        suitability_key TEXT NOT NULL UNIQUE,
        exercise_id INTEGER NOT NULL,
        age_group TEXT NOT NULL CHECK(age_group IN ('براعم','ناشئين')),
        suitability_status TEXT NOT NULL CHECK(suitability_status IN ('مناسب','مناسب بشروط','غير موصى به حاليًا')),
        training_level_guidance TEXT NOT NULL,
        prerequisites TEXT NOT NULL,
        regression_guidance TEXT NOT NULL,
        progression_guidance TEXT NOT NULL,
        rationale TEXT NOT NULL,
        evidence_basis TEXT NOT NULL DEFAULT 'scientific_principles_inference',
        source_id TEXT,
        source_page TEXT,
        source_section TEXT,
        review_status TEXT NOT NULL DEFAULT 'pending_scientific_review',
        coach_approval_status TEXT NOT NULL DEFAULT 'pending_coach_review',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY(exercise_id) REFERENCES exercise_library(id) ON DELETE CASCADE,
        FOREIGN KEY(source_id) REFERENCES exercise_evidence_sources(source_id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_exercise_population_suitability
      ON exercise_population_suitability(exercise_id, age_group, review_status)
    ''');
    await _ensureCustomAgeSuitabilityTable(db);
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exercise_population_review_history(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        suitability_id INTEGER NOT NULL,
        exercise_id INTEGER NOT NULL,
        age_group TEXT NOT NULL,
        review_stage TEXT NOT NULL CHECK(review_stage IN ('scientific','coach')),
        reviewer_name TEXT NOT NULL,
        previous_status TEXT NOT NULL,
        new_status TEXT NOT NULL,
        source_id TEXT,
        source_page TEXT,
        source_section TEXT,
        notes TEXT,
        reviewed_at TEXT NOT NULL,
        FOREIGN KEY(suitability_id) REFERENCES exercise_population_suitability(id) ON DELETE CASCADE,
        FOREIGN KEY(exercise_id) REFERENCES exercise_library(id) ON DELETE CASCADE,
        FOREIGN KEY(source_id) REFERENCES exercise_evidence_sources(source_id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_population_review_history
      ON exercise_population_review_history(suitability_id, reviewed_at DESC, id DESC)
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
        section TEXT NOT NULL DEFAULT 'الجزء الرئيسي',
        objective_link TEXT,
        sets INTEGER,
        reps TEXT,
        work_seconds INTEGER,
        rest_seconds INTEGER,
        allocated_seconds INTEGER,
        intensity TEXT,
        coach_notes TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY(session_id) REFERENCES training_sessions(id) ON DELETE CASCADE,
        FOREIGN KEY(exercise_id) REFERENCES exercise_library(id) ON DELETE RESTRICT,
        UNIQUE(session_id, exercise_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS session_task_execution_records(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER NOT NULL,
        session_exercise_id INTEGER NOT NULL,
        athlete_id INTEGER NOT NULL,
        task_type TEXT NOT NULL CHECK(task_type IN ('technical_skill','tactical_scenario','live_wrestling')),
        attempts_planned INTEGER CHECK(attempts_planned IS NULL OR attempts_planned >= 0),
        attempts_completed INTEGER CHECK(attempts_completed IS NULL OR attempts_completed >= 0),
        successful_attempts INTEGER CHECK(successful_attempts IS NULL OR successful_attempts >= 0),
        quality_score REAL CHECK(quality_score IS NULL OR quality_score BETWEEN 0 AND 10),
        decision_opportunities INTEGER CHECK(decision_opportunities IS NULL OR decision_opportunities >= 0),
        appropriate_decisions INTEGER CHECK(appropriate_decisions IS NULL OR appropriate_decisions >= 0),
        successful_actions INTEGER CHECK(successful_actions IS NULL OR successful_actions >= 0),
        partner_resistance TEXT,
        task_variability TEXT,
        constraints_json TEXT,
        feedback_frequency TEXT,
        live_bout_duration_seconds INTEGER CHECK(live_bout_duration_seconds IS NULL OR live_bout_duration_seconds >= 0),
        live_bout_count INTEGER CHECK(live_bout_count IS NULL OR live_bout_count >= 0),
        live_bout_recovery_seconds INTEGER CHECK(live_bout_recovery_seconds IS NULL OR live_bout_recovery_seconds >= 0),
        task_openness TEXT,
        cue_source TEXT,
        response_latency_ms INTEGER CHECK(response_latency_ms IS NULL OR response_latency_ms >= 0),
        bout_type TEXT,
        partner_compatibility TEXT,
        competitive_pressure_rating INTEGER CHECK(competitive_pressure_rating IS NULL OR competitive_pressure_rating BETWEEN 1 AND 5),
        tactical_objective TEXT,
        quality_criteria_json TEXT,
        progression_criteria TEXT,
        regression_criteria TEXT,
        coach_notes TEXT,
        recorded_at TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY(session_id) REFERENCES training_sessions(id) ON DELETE CASCADE,
        FOREIGN KEY(session_exercise_id) REFERENCES session_exercises(id) ON DELETE CASCADE,
        FOREIGN KEY(athlete_id) REFERENCES athletes(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_session_task_execution_lookup
      ON session_task_execution_records(session_id, athlete_id, recorded_at DESC)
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
      CREATE TABLE IF NOT EXISTS session_exercise_athlete_doses(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_exercise_id INTEGER NOT NULL,
        athlete_id INTEGER NOT NULL,
        objective_name TEXT NOT NULL,
        dose_json TEXT NOT NULL,
        comparison_to_shared TEXT NOT NULL DEFAULT 'not_compared',
        context_note TEXT,
        created_at TEXT NOT NULL,
        UNIQUE(session_exercise_id, athlete_id),
        FOREIGN KEY(session_exercise_id) REFERENCES session_exercises(id) ON DELETE CASCADE,
        FOREIGN KEY(athlete_id) REFERENCES athletes(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_session_exercise_athlete_doses
      ON session_exercise_athlete_doses(session_exercise_id, athlete_id)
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

    // Program-scoped assessments are deliberately separate from the athlete's
    // general test history. Existing test_records are never copied here.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS program_test_records(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        program_id INTEGER NOT NULL,
        athlete_id INTEGER NOT NULL,
        test_key TEXT NOT NULL,
        test_name TEXT NOT NULL,
        measurement_stage TEXT NOT NULL CHECK(measurement_stage IN ('pre','post')),
        result_value REAL NOT NULL CHECK(result_value >= 0),
        unit TEXT NOT NULL,
        direction TEXT NOT NULL CHECK(direction IN ('higher','lower','neutral')),
        measured_at TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        UNIQUE(program_id, athlete_id, test_key, measurement_stage),
        FOREIGN KEY(program_id, athlete_id)
          REFERENCES training_program_athletes(program_id, athlete_id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_program_test_records_lookup
      ON program_test_records(program_id, athlete_id, test_key, measurement_stage)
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
    await db.execute('''
      CREATE TABLE IF NOT EXISTS test_exercise_suggestions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        source_test_name TEXT NOT NULL,
        exercise_id INTEGER,
        candidate_exercise_name TEXT NOT NULL,
        exercise_category TEXT NOT NULL,
        conversion_class TEXT NOT NULL
          CHECK(conversion_class IN ('movement_pattern','capacity_target','specialized_wrestling','measurement_only')),
        conversion_rationale TEXT NOT NULL,
        target_capacity TEXT,
        age_group TEXT NOT NULL DEFAULT 'براعم وناشئون'
          CHECK(age_group IN ('براعم','ناشئون','براعم وناشئون')),
        wrestling_style TEXT NOT NULL DEFAULT 'كلاهما',
        safety_controls TEXT,
        dose_evidence_class TEXT NOT NULL DEFAULT 'not_established'
          CHECK(dose_evidence_class IN ('direct_protocol','scientifically_inferred','experimental_proposed','not_established')),
        review_status TEXT NOT NULL DEFAULT 'draft'
          CHECK(review_status IN ('draft','pending_review','approved','rejected')),
        reviewer_name TEXT,
        reviewed_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY(exercise_id) REFERENCES exercise_library(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_test_exercise_suggestions_test ON test_exercise_suggestions(source_test_name, age_group, review_status)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_test_exercise_suggestions_exercise ON test_exercise_suggestions(exercise_id)');

  }

  /// Seeds conservative draft candidates from the built-in youth test battery.
  /// These are links/suggestions only: no exercise dose is inferred and no
  /// candidate is made eligible for automatic program generation.
  Future<int> ensureTestExerciseSuggestionSeeds() async {
    final candidates = <Map<String, String>>[
      {'test':'الوثب العريض من الثبات','name':'وثبات أفقية تعليمية مع تثبيت الهبوط','category':'قدرات بدنية عامة','class':'movement_pattern','capacity':'القدرة العضلية / القدرة الانفجارية','why':'يستخدم نمط الوثب الأفقي لتعليم إنتاج القوة الأفقية والتحكم في الهبوط، وليس لتكرار اختبار أقصى مسافة.','safety':'حجم منخفض في البداية؛ أرضية ثابتة؛ إيقاف المجموعة عند فقد التحكم في الهبوط.'},
      {'test':'الوثب العمودي','name':'وثبات عمودية فنية منخفضة الحجم','category':'قدرات بدنية عامة','class':'movement_pattern','capacity':'القدرة الانفجارية للرجلين','why':'تدريب نمط الدفع الرأسي مع التركيز على جودة الهبوط؛ لا تُنقل محاولات الاختبار إلى جرعة التدريب.','safety':'تعليم الهبوط أولًا؛ لا قفزات قصوى متكررة تلقائيًا.'},
      {'test':'رمي الكرة الطبية من الجلوس','name':'رميات كرة طبية أمامية من الجلوس','category':'قدرات بدنية عامة','class':'movement_pattern','capacity':'القدرة الانفجارية للجزء العلوي','why':'يستثمر نمط الدفع الانفجاري للذراعين والجذع مع تقليل مساهمة الرجلين.','safety':'اختيار كتلة كرة مناسبة؛ لا تفترض أن كتلة الاختبار هي حمل التدريب.'},
      {'test':'قوة القبضة - اليد اليمنى','name':'منازعة قبضة مضبوطة باستخدام منشفة','category':'قدرات بدنية خاصة','class':'capacity_target','capacity':'قوة القبضة والتحكم','why':'يستهدف التحكم بالقبضة في سياق قريب من المصارعة بدل تكرار عصر جهاز القياس.','safety':'توازن الجانبين؛ تجنب لي الأصابع أو الألم؛ مقاومة متدرجة.'},
      {'test':'قوة القبضة - اليد اليسرى','name':'منازعة قبضة مضبوطة باستخدام منشفة','category':'قدرات بدنية خاصة','class':'capacity_target','capacity':'قوة القبضة والتحكم','why':'يستهدف التحكم بالقبضة في سياق قريب من المصارعة بدل تكرار عصر جهاز القياس.','safety':'توازن الجانبين؛ تجنب لي الأصابع أو الألم؛ مقاومة متدرجة.'},
      {'test':'اختبار الضغط','name':'ضغط فني مضبوط','category':'قدرات بدنية عامة','class':'movement_pattern','capacity':'تحمل قوة عضلات الدفع','why':'تدريب نمط الدفع مع التوقف قبل انهيار الأداء الفني، وليس منافسة على أقصى عدد.','safety':'تدرج في الميل أو الارتكاز؛ إيقاف المجموعة عند فقد استقامة الجذع.'},
      {'test':'الثبات الأمامي Plank','name':'ثبات جذع أمامي بجودة وضعية','category':'تدريبات وظيفية','class':'movement_pattern','capacity':'تحمل ثبات الجذع','why':'تدريب التحكم في وضع الجذع تحت حمل ثابت؛ لا يستخدم زمن الاختبار كهدف جرعة.','safety':'محاذاة محايدة؛ التوقف عند الألم أو فقد الوضع.'},
      {'test':'الثبات الجانبي - يمين','name':'ثبات جانبي للجذع','category':'تدريبات وظيفية','class':'movement_pattern','capacity':'تحمل ثبات الجذع الجانبي','why':'تدريب مقاومة الميل الجانبي مع مراعاة العمل المتوازن للجانبين.','safety':'تدرج الرافعة؛ لا تطل الثبات بعد فقد المحاذاة.'},
      {'test':'الثبات الجانبي - يسار','name':'ثبات جانبي للجذع','category':'تدريبات وظيفية','class':'movement_pattern','capacity':'تحمل ثبات الجذع الجانبي','why':'تدريب مقاومة الميل الجانبي مع مراعاة العمل المتوازن للجانبين.','safety':'تدرج الرافعة؛ لا تطل الثبات بعد فقد المحاذاة.'},
      {'test':'عدو 10 أمتار','name':'انطلاقات تسارع قصيرة','category':'قدرات بدنية عامة','class':'movement_pattern','capacity':'التسارع','why':'يستخدم نمط الانطلاق والتسارع مع راحة تحافظ على جودة السرعة؛ زمن الاختبار ليس جرعة.','safety':'مسار خالٍ؛ توقف كامل بين المحاولات حسب الاستجابة وجودة الأداء.'},
      {'test':'عدو 20 مترًا','name':'تسارع تدريجي لمسافة قصيرة','category':'قدرات بدنية عامة','class':'movement_pattern','capacity':'التسارع','why':'تدريب التسارع التدريجي مع عدم افتراض أن مسافة الاختبار هي المسافة التدريبية المناسبة دائمًا.','safety':'تدرج المسافة والسرعة؛ تجنب التكرارات المرهقة.'},
      {'test':'عدو 30 مترًا','name':'عدو سريع لمسافة محددة','category':'قدرات بدنية عامة','class':'movement_pattern','capacity':'السرعة الانتقالية','why':'تطوير السرعة الانتقالية مع فصل التدريب عن بروتوكول قياس الزمن.','safety':'استشفاء كافٍ بين المحاولات؛ جودة السرعة قبل الحجم.'},
      {'test':'الجري الترددي 4 × 10 أمتار','name':'تغيير اتجاه مخطط مع توقف واتزان','category':'قدرات بدنية عامة','class':'movement_pattern','capacity':'الرشاقة وتغيير الاتجاه','why':'يستهدف الكبح وتغيير الاتجاه بأداء تدريبي مستقل عن توقيت الاختبار.','safety':'تعليم التباطؤ؛ أرضية غير زلقة؛ زيادة السرعة تدريجيًا.'},
      {'test':'الوقوف على قدم واحدة','name':'اتزان أحادي الطرف مع تحكم وضعي','category':'تدريبات وظيفية','class':'movement_pattern','capacity':'التوازن والتحكم الحركي','why':'تطوير التحكم في الاتزان مع الحفاظ على شروط تدريبية بسيطة قابلة للتدرج.','safety':'سطح ثابت أولًا؛ إشراف وتأمين؛ لا اضطرابات خارجية في البداية.'},
      {'test':'سرعة الاختراق','name':'خطوات اختراق فنية إلى هدف ثابت','category':'مهارات فنية','class':'specialized_wrestling','capacity':'سرعة الدخول الهجومي وجودته','why':'تحويل نمط الاختراق إلى ممارسة فنية مع تسجيل صحة الأداء منفصلة عن السرعة.','safety':'بدون مقاومة أولًا؛ هدف آمن؛ إيقاف التكرار عند تدهور المسار الفني.'},
      {'test':'تكرار الاختراق الصحيح','name':'مجموعات اختراق فني قصيرة','category':'مهارات فنية','class':'specialized_wrestling','capacity':'تحمل الأداء الفني الهجومي','why':'تدريب تكرار الأداء الصحيح في مجموعات منفصلة؛ لا ينسخ زمن الاختبار أو عدد تكراراته.','safety':'إنهاء المجموعة عند تراجع الدقة أو فقد الوضع.'},
      {'test':'التحرك في وضع المصارعة - مسار محدد','name':'تحرك أمامي وخلفي وجانبي في وضع المصارعة','category':'مهارات فنية','class':'specialized_wrestling','capacity':'سرعة ورشاقة التحرك في الوقفة','why':'ممارسة التحرك النوعي مع الحفاظ على الوقفة، ويمكن لاحقًا إضافة استجابة لإشارة.','safety':'مساحة آمنة؛ جودة الوقفة قبل زيادة السرعة أو التعقيد.'},
      {'test':'رمي الدمية خلال 30 ثانية','name':'تدريبات رمي دمية فنية منفصلة','category':'قدرات بدنية خاصة','class':'specialized_wrestling','capacity':'تحمل الأداء المهاري الخاص','why':'اشتقاق ممارسة رمي فنية مستقلة؛ مدة الاختبار 30 ثانية ليست وصفة لفترة العمل التدريبية.','safety':'للناشئين فقط بعد التحقق من ملاءمة وزن الدمية والإشراف الفني.'},
    ];
    final db = await database;
    final now = DateTime.now().toIso8601String();
    var inserted = 0;
    await db.transaction((txn) async {
      for (final item in candidates) {
        final exists = await txn.query('test_exercise_suggestions',
          columns: ['id'],
          where: 'source_test_name = ? AND candidate_exercise_name = ?',
          whereArgs: [item['test'], item['name']], limit: 1);
        if (exists.isNotEmpty) continue;
        await txn.insert('test_exercise_suggestions', {
          'source_test_name': item['test'],
          'candidate_exercise_name': item['name'],
          'exercise_category': item['category'],
          'conversion_class': item['class'],
          'conversion_rationale': item['why'],
          'target_capacity': item['capacity'],
          'age_group': item['test'] == 'رمي الدمية خلال 30 ثانية' ? 'ناشئون' : 'براعم وناشئون',
          'wrestling_style': 'كلاهما',
          'safety_controls': item['safety'],
          'dose_evidence_class': 'not_established',
          'review_status': 'draft',
          'created_at': now,
          'updated_at': now,
        });
        inserted++;
      }
    });
    return inserted;
  }

  /// Stores an additive link between an existing test and a candidate drill.
  /// This does not create/replace an exercise-library record or prescribe a dose.
  Future<int> addTestExerciseSuggestion({
    required String sourceTestName,
    int? exerciseId,
    required String candidateExerciseName,
    required String exerciseCategory,
    required String conversionClass,
    required String conversionRationale,
    String? targetCapacity,
    String ageGroup = 'براعم وناشئون',
    String wrestlingStyle = 'كلاهما',
    String? safetyControls,
    String doseEvidenceClass = 'not_established',
  }) async {
    const classes = {'movement_pattern','capacity_target','specialized_wrestling','measurement_only'};
    const doseClasses = {'direct_protocol','scientifically_inferred','experimental_proposed','not_established'};
    const ages = {'براعم','ناشئون','براعم وناشئون'};
    if (sourceTestName.trim().isEmpty || candidateExerciseName.trim().isEmpty ||
        conversionRationale.trim().isEmpty) {
      throw ArgumentError('اسم الاختبار والتدريب ومبرر الاشتقاق مطلوبة');
    }
    if (!classes.contains(conversionClass)) throw ArgumentError('فئة التحويل غير صحيحة');
    if (!doseClasses.contains(doseEvidenceClass)) throw ArgumentError('تصنيف دليل الجرعة غير صحيح');
    if (!ages.contains(ageGroup)) throw ArgumentError('الفئة العمرية غير صحيحة');
    final db = await database;
    if (exerciseId != null) {
      final matches = await db.query('exercise_library', columns: ['id'],
        where: 'id = ?', whereArgs: [exerciseId], limit: 1);
      if (matches.isEmpty) throw ArgumentError('التدريب المرتبط غير موجود في المكتبة');
    }
    final now = DateTime.now().toIso8601String();
    return db.insert('test_exercise_suggestions', {
      'source_test_name': sourceTestName.trim(),
      'exercise_id': exerciseId,
      'candidate_exercise_name': candidateExerciseName.trim(),
      'exercise_category': exerciseCategory.trim(),
      'conversion_class': conversionClass,
      'conversion_rationale': conversionRationale.trim(),
      'target_capacity': targetCapacity,
      'age_group': ageGroup,
      'wrestling_style': wrestlingStyle,
      'safety_controls': safetyControls,
      'dose_evidence_class': doseEvidenceClass,
      'review_status': 'draft',
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<List<Map<String, Object?>>> getTestExerciseSuggestions({
    String? sourceTestName,
    String? ageGroup,
    String? reviewStatus,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (sourceTestName != null && sourceTestName.trim().isNotEmpty) {
      where.add('source_test_name = ?');
      args.add(sourceTestName.trim());
    }
    if (ageGroup != null) { where.add('age_group = ?'); args.add(ageGroup); }
    if (reviewStatus != null) { where.add('review_status = ?'); args.add(reviewStatus); }
    return (await database).query('test_exercise_suggestions',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'source_test_name COLLATE NOCASE, candidate_exercise_name COLLATE NOCASE');
  }

  /// Reviews only the test-to-drill relationship; it never approves the
  /// exercise itself for program generation.
  Future<void> reviewTestExerciseSuggestion({
    required int id,
    required String reviewStatus,
    required String reviewerName,
  }) async {
    const statuses = {'draft','pending_review','approved','rejected'};
    if (!statuses.contains(reviewStatus)) throw ArgumentError('حالة المراجعة غير صحيحة');
    if (reviewerName.trim().isEmpty) throw ArgumentError('اسم المراجع مطلوب');
    final count = await (await database).update('test_exercise_suggestions', {
      'review_status': reviewStatus,
      'reviewer_name': reviewerName.trim(),
      'reviewed_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    }, where: 'id = ?', whereArgs: [id]);
    if (count == 0) throw ArgumentError('اقتراح الربط غير موجود');
  }

  Future<void> _ensureSessionTaskExecutionColumns(DatabaseExecutor db) async {
    final rows = await db.rawQuery('PRAGMA table_info(session_task_execution_records)');
    if (rows.isEmpty) return;
    final columns = rows.map((row) => row['name'] as String).toSet();
    const additions = <String, String>{
      'task_openness': 'TEXT',
      'cue_source': 'TEXT',
      'response_latency_ms': 'INTEGER',
      'bout_type': 'TEXT',
      'partner_compatibility': 'TEXT',
      'competitive_pressure_rating': 'INTEGER',
      'tactical_objective': 'TEXT',
    };
    for (final entry in additions.entries) {
      if (!columns.contains(entry.key)) {
        await db.execute('ALTER TABLE session_task_execution_records ADD COLUMN ${entry.key} ${entry.value}');
      }
    }
  }

  Future<void> _ensurePopulationSuitabilityReviewColumns(DatabaseExecutor db) async {
    final rows = await db.rawQuery('PRAGMA table_info(exercise_population_suitability)');
    if (rows.isEmpty) return;
    final columns = rows.map((row) => row['name'] as String).toSet();
    const additions = <String, String>{
      'source_id': 'TEXT',
      'source_page': 'TEXT',
      'source_section': 'TEXT',
    };
    for (final entry in additions.entries) {
      if (!columns.contains(entry.key)) {
        await db.execute('ALTER TABLE exercise_population_suitability ADD COLUMN ${entry.key} ${entry.value}');
      }
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exercise_population_review_history(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        suitability_id INTEGER NOT NULL,
        exercise_id INTEGER NOT NULL,
        age_group TEXT NOT NULL,
        review_stage TEXT NOT NULL CHECK(review_stage IN ('scientific','coach')),
        reviewer_name TEXT NOT NULL,
        previous_status TEXT NOT NULL,
        new_status TEXT NOT NULL,
        source_id TEXT,
        source_page TEXT,
        source_section TEXT,
        notes TEXT,
        reviewed_at TEXT NOT NULL,
        FOREIGN KEY(suitability_id) REFERENCES exercise_population_suitability(id) ON DELETE CASCADE,
        FOREIGN KEY(exercise_id) REFERENCES exercise_library(id) ON DELETE CASCADE,
        FOREIGN KEY(source_id) REFERENCES exercise_evidence_sources(source_id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_population_review_history
      ON exercise_population_review_history(suitability_id, reviewed_at DESC, id DESC)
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
    if (!columns.contains('training_experience_years')) {
      await db.execute(
        'ALTER TABLE athletes ADD COLUMN training_experience_years REAL',
      );
    }
    if (!columns.contains('training_level')) {
      await db.execute(
        "ALTER TABLE athletes ADD COLUMN training_level TEXT NOT NULL DEFAULT 'متوسط'",
      );
    }
    if (!columns.contains('sex')) {
      await db.execute('ALTER TABLE athletes ADD COLUMN sex TEXT');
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
      'recommended_sets': 'INTEGER',
      'recommended_reps': 'TEXT',
      'recommended_work_seconds': 'INTEGER',
      'recommended_rest_seconds': 'INTEGER',
      'recommended_intensity': 'TEXT',
      'catalog_key': 'TEXT',
      'evidence_class': "TEXT NOT NULL DEFAULT 'coach_adaptation'",
      'evidence_note': 'TEXT',
      'dose_basis': "TEXT NOT NULL DEFAULT 'not_reported'",
      'dose_evidence_class': "TEXT NOT NULL DEFAULT 'not_established'",
      'dose_evidence_note': 'TEXT',
      'dose_source_title': 'TEXT',
      'dose_source_author': 'TEXT',
      'dose_source_year': 'INTEGER',
      'dose_source_page': 'TEXT',
      'dose_source_url': 'TEXT',
      'dose_protocol_population': 'TEXT',
      'dose_protocol_context': 'TEXT',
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
      'target_rpe': 'REAL',
    };
    for (final entry in additions.entries) {
      if (!columns.contains(entry.key)) {
        await db.execute('ALTER TABLE training_sessions ADD COLUMN ${entry.key} ${entry.value}');
      }
    }
  }

  Future<void> _ensureSessionExerciseAllocationColumns(DatabaseExecutor db) async {
    final columns = await db.rawQuery('PRAGMA table_info(session_exercises)');
    if (!columns.any((column) => column['name'] == 'allocated_seconds')) {
      await db.execute('ALTER TABLE session_exercises ADD COLUMN allocated_seconds INTEGER');
    }
  }

  Future<void> _ensureSessionExerciseSectionColumns(DatabaseExecutor db) async {
    final rows = await db.rawQuery('PRAGMA table_info(session_exercises)');
    final columns = rows.map((row) => row['name'] as String).toSet();
    if (!columns.contains('section')) {
      await db.execute("ALTER TABLE session_exercises ADD COLUMN section TEXT NOT NULL DEFAULT 'الجزء الرئيسي'");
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
    final programAthletes = await db.query('training_program_athletes', orderBy: 'program_id, athlete_id');
    final programAthleteObjectives = await db.query('program_athlete_objectives', orderBy: 'id');
    final developmentTargetReviews = await db.query('athlete_development_target_reviews', orderBy: 'id');
    final programTestRecords = await db.query('program_test_records', orderBy: 'id');
    final programReviews = await db.query('training_program_reviews', orderBy: 'id');
    final sessions = await db.query('training_sessions', orderBy: 'id');
    final sessionReviews = await db.query('training_session_reviews', orderBy: 'id');
    final approvalHistory = await db.query('training_approval_history', orderBy: 'id');
    final trainingLoads = await db.query('training_load_records', orderBy: 'id');
    final athleteResponses = await db.query('athlete_response_records', orderBy: 'id');
    final fuzzyRecommendationDecisions = await db.query('fuzzy_recommendation_decisions', orderBy: 'id');
    final methodologyTemplates = await db.query('training_methodology_templates', orderBy: 'id');
    final exerciseLibrary = await db.query('exercise_library', orderBy: 'id');
    final exerciseReviewHistory = await db.query('exercise_review_history', orderBy: 'id');
    final sessionExercises = await db.query('session_exercises', orderBy: 'id');
    final sessionExerciseAthleteAssignments = await db.query('session_exercise_athlete_assignments', orderBy: 'id');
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
      'training_program_athletes': programAthletes,
      'program_athlete_objectives': programAthleteObjectives,
      'athlete_development_target_reviews': developmentTargetReviews,
      'program_test_records': programTestRecords,
      'training_program_reviews': programReviews,
      'training_sessions': sessions,
      'training_session_reviews': sessionReviews,
      'training_approval_history': approvalHistory,
      'training_load_records': trainingLoads,
      'athlete_response_records': athleteResponses,
      'fuzzy_recommendation_decisions': fuzzyRecommendationDecisions,
      'training_methodology_templates': methodologyTemplates,
      'exercise_library': exerciseLibrary,
      'exercise_review_history': exerciseReviewHistory,
      'session_exercises': sessionExercises,
      'session_exercise_athlete_assignments': sessionExerciseAthleteAssignments,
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
    // Reject malformed or relationally inconsistent backups before touching
    // reference files or starting the replacement transaction.
    BackupImportPreflight.validate(source);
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
    final programAthletes = decoded['training_program_athletes'] == null ? <Map<String, Object?>>[] : rows('training_program_athletes');
    final programAthleteObjectives = decoded['program_athlete_objectives'] == null ? <Map<String, Object?>>[] : rows('program_athlete_objectives');
    final developmentTargetReviews = decoded['athlete_development_target_reviews'] == null ? <Map<String, Object?>>[] : rows('athlete_development_target_reviews');
    final programTestRecords = decoded['program_test_records'] == null ? <Map<String, Object?>>[] : rows('program_test_records');
    final programReviews = decoded['training_program_reviews'] == null ? <Map<String, Object?>>[] : rows('training_program_reviews');
    final sessionReviews = decoded['training_session_reviews'] == null ? <Map<String, Object?>>[] : rows('training_session_reviews');
    final approvalHistory = decoded['training_approval_history'] == null ? <Map<String, Object?>>[] : rows('training_approval_history');
    final trainingLoads = decoded['training_load_records'] == null ? <Map<String, Object?>>[] : rows('training_load_records');
    final athleteResponses = decoded['athlete_response_records'] == null ? <Map<String, Object?>>[] : rows('athlete_response_records');
    final fuzzyRecommendationDecisions = decoded['fuzzy_recommendation_decisions'] == null ? <Map<String, Object?>>[] : rows('fuzzy_recommendation_decisions');
    final methodologyTemplates = decoded['training_methodology_templates'] == null ? <Map<String, Object?>>[] : rows('training_methodology_templates');
    final exerciseLibrary = decoded['exercise_library'] == null ? <Map<String, Object?>>[] : rows('exercise_library');
    final exerciseReviewHistory = decoded['exercise_review_history'] == null ? <Map<String, Object?>>[] : rows('exercise_review_history');
    final sessionExercises = decoded['session_exercises'] == null ? <Map<String, Object?>>[] : rows('session_exercises');
    final sessionExerciseAthleteAssignments = decoded['session_exercise_athlete_assignments'] == null ? <Map<String, Object?>>[] : rows('session_exercise_athlete_assignments');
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
      await txn.delete('session_exercise_athlete_assignments');
      await txn.delete('program_test_records');
      await txn.delete('athlete_development_target_reviews');
      await txn.delete('program_athlete_objectives');
      await txn.delete('training_program_athletes');
      await txn.delete('fuzzy_recommendation_decisions');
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
      for (final row in programAthletes) {
        await txn.insert('training_program_athletes', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in programAthleteObjectives) {
        await txn.insert('program_athlete_objectives', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in developmentTargetReviews) {
        await txn.insert('athlete_development_target_reviews', row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in programTestRecords) {
        await txn.insert('program_test_records', row, conflictAlgorithm: ConflictAlgorithm.replace);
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
      for (final row in fuzzyRecommendationDecisions) {
        await txn.insert('fuzzy_recommendation_decisions', row, conflictAlgorithm: ConflictAlgorithm.replace);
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
      for (final row in sessionExerciseAthleteAssignments) {
        await txn.insert('session_exercise_athlete_assignments', row, conflictAlgorithm: ConflictAlgorithm.replace);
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



  /// Seeds metadata-only entries for the user's uploaded source files.
  /// File bytes and extracted page text are deliberately not fabricated or assumed.
  static const List<Map<String, String?>> _userReferenceCatalog = [
    {
      'title': 'USA Wrestling Core Curriculum: Level 2 Greco-Roman — Practice Plans',
      'authors': 'USA Wrestling',
      'topic': 'منهج تدريبي فني للمصارعة الرومانية',
      'type': 'دليل/معيار رسمي',
      'qualityNotes': 'دليل خطط وحدات من ستة أسابيع (ثلاث وحدات أسبوعياً). تمت مراجعة ملف PDF المقدم في المحادثة. سنة النشر والفئة العمرية المحلية غير محددتين في النسخة المتاحة. هذا دليل منهج تدريبي وليس دراسة محكمة أو مصدراً لجرعات فسيولوجية مفردة. سجل المرجع في التطبيق وصفي فقط؛ ملف PDF الكامل غير مضمن داخل APK ويجب استيراده من الجهاز لعرضه داخل المكتبة.',
    },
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
    {'fileName':'كتاب علم التدريب الرياضي الحديث.pdf','topic':'علم التدريب الرياضي الحديث','type':'كتاب'},
    {'fileName':'أساسيات رياضة المصارعة.pdf','topic':'أساسيات المصارعة','type':'كتاب'},
    {'fileName':'حمل التدريب .pdf','topic':'حمل التدريب وتقنينه','type':'مصدر إلكتروني'},
    {'fileName':'طرق_التدريب_الحديثة_في_المجال_الرياضي.pdf','topic':'طرق التدريب الحديثة','type':'كتاب'},
    {'fileName':'التخطيط في التدريب الرياضي.pdf','topic':'التخطيط في التدريب الرياضي','type':'كتاب'},
    {'fileName':'اختبارات اللياقة البدنية 1.pdf','topic':'اختبارات اللياقة البدنية','type':'مصدر إلكتروني'},
    {'fileName':'اختبارات اللياقة البدنية.pdf','topic':'اختبارات اللياقة البدنية','type':'مصدر إلكتروني'},
    {'title':'القياس والتقويم في التربية البدنية والرياضة — الجزء الثاني','topic':'القياس والتقويم الرياضي','type':'كتاب','qualityNotes':'مصدر سبق توثيقه في محادثات المشروع؛ ذُكرت الطبعة الرابعة وسنة 2000 واسم د. محمد صبحي حسانين، لكن يجب مطابقة الملف وصفحة العنوان قبل اعتماد البيانات.'},
    {'title':'التخطيط في التدريب الرياضي','topic':'التخطيط في التدريب الرياضي','type':'كتاب','qualityNotes':'مصدر سبق توثيقه في محادثات المشروع؛ وُصف بأنه ملف مصور من 118 صفحة. اسم الملف الأصلي غير محسوم، ويحتاج مطابقة قبل ربطه بملف.'},
    {'title':'اختبارات اللياقة البدنية','topic':'اختبارات اللياقة البدنية','type':'مصدر إلكتروني','qualityNotes':'مصدر سبق توثيقه باسم أ.د. ماهر أحمد عاصي العيساوي؛ توجد إشارة إلى ملف قصير، ويجب مطابقة النسخة والصفحات قبل الاعتماد.'},
  ];

  Future<void> ensureReferenceCatalogEntries() async {
    final db = _database!;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final source in _userReferenceCatalog) {
        final fileName = source['fileName'];
        final title = source['title'] ?? (fileName != null && fileName.toLowerCase().endsWith('.pdf')
            ? fileName.substring(0, fileName.length - 4)
            : fileName ?? 'مرجع يحتاج مطابقة الملف');
        final hasFileName = fileName != null && fileName.isNotEmpty;
        final existing = await txn.query(
          'scientific_references',
          columns: ['id'],
          where: hasFileName
              ? 'file_name = ?'
              : 'file_name IS NULL AND title = ? AND topic = ?',
          whereArgs: hasFileName ? [fileName] : [title, source['topic']],
          limit: 1,
        );
        if (existing.isNotEmpty) continue;
        await txn.insert('scientific_references', {
          'title': title,
          'authors': source['authors'] ?? 'بيانات المؤلف تحتاج تحققًا من المصدر',
          'reference_type': source['type'],
          'topic': source['topic'],
          'file_name': fileName,
          'processing_status': 'metadata_only',
          'extracted_character_count': 0,
          'review_status': 'pending_review',
          'quality_notes': source['qualityNotes'] ?? 'سجل فهرسة أولي. لم يتم إرفاق محتوى الملف أو استخراج صفحاته أو التحقق من بيانات النشر. لا يستخدم كدليل معتمد.',
          'created_at': now,
          'updated_at': now,
        });
      }
    });
  }

  /// Scientific sources are stored separately from exercise entries.
  /// A source is never treated as approved evidence until its metadata is checked.

  /// Adds the curated load-regulation bibliography once.
  /// Entries remain pending review; they are not automatically approved evidence.
  Future<void> ensureLoadRegulationReferenceEntries() async {
    final db = _database!;
    final now = DateTime.now().toIso8601String();
    const sources = <Map<String, Object?>>[
      {
        'title': 'Youth resistance training: Updated position statement paper from the National Strength and Conditioning Association',
        'authors': 'Faigenbaum, A. D., Kraemer, W. J., Blimkie, C. J. R., Jeffreys, I., Micheli, L. J., Nitka, M., & Rowland, T. W.',
        'year': 2009,
        'publisher': 'Journal of Strength and Conditioning Research, 23(5 Suppl), S60–S79',
        'doi': '10.1519/JSC.0b013e31819df407',
        'url': 'https://doi.org/10.1519/JSC.0b013e31819df407',
        'age': 'الأطفال والناشئون',
        'relevance': 'مرجع أساسي لتكييف تدريب المقاومة للناشئين، والتدرج، والكفاءة الفنية، والإشراف والسلامة. لا تُنقل جرعاته آليًا دون فحص السياق.',
        'notes': 'مرجع موقف علمي صادر عن NSCA. بياناته الببليوجرافية متحققة. يُسجل قيد المراجعة حتى فحص النص الكامل والصفحات ذات الصلة قبل استخراج قواعد تقنين محددة.',
      },
      {
        'title': 'American College of Sports Medicine position stand. Progression models in resistance training for healthy adults',
        'authors': 'Kraemer, W. J., Adams, K., Cafarelli, E., Dudley, G. A., Dooly, C., Feigenbaum, M. S., Fleck, S. J., Franklin, B., Fry, A. C., Hoffman, J. R., Newton, R. U., Potteiger, J., Stone, M. H., Ratamess, N. A., & Triplett-McBride, T.',
        'year': 2002,
        'publisher': 'Medicine & Science in Sports & Exercise, 34(2), 364–380',
        'doi': '10.1097/00005768-200202000-00027',
        'url': 'https://doi.org/10.1097/00005768-200202000-00027',
        'age': 'البالغون الأصحاء',
        'relevance': 'مرجع عام لمبادئ التدرج وتقنين المقاومة؛ يستخدم للمبادئ العامة فقط، ولا تُنقل توصيات جرعات البالغين إلى الناشئين.',
        'notes': 'مرجع ACSM للفئات البالغة. لا يستخدم بوصفه مصدر جرعات مباشرة لمصارعي الناشئين. يلزم مراجعة النص الكامل وتحديد القواعد القابلة للتعميم بحذر.',
      },
      {
        'title': 'Methods of monitoring internal and external loads and their relationships with physical qualities, injury, or illness in adolescent athletes: A systematic review and best-evidence synthesis',
        'authors': 'Dudley, C., Johnston, R., Jones, B., Till, K., Westbrook, H., & Weakley, J.',
        'year': 2023,
        'publisher': 'Sports Medicine, 53(8), 1559–1593',
        'doi': '10.1007/s40279-023-01844-x',
        'url': 'https://doi.org/10.1007/s40279-023-01844-x',
        'age': 'الرياضيون المراهقون',
        'relevance': 'مراجعة منهجية لوسائل متابعة الحمل الداخلي والخارجي وعلاقتها بالصفات البدنية والإصابة والمرض لدى الرياضيين المراهقين.',
        'notes': 'مراجعة منهجية منشورة ومتاحة بنظام الوصول المفتوح. تصلح لتأسيس طبقة متابعة الحمل والاستجابة، ولا تقدم وصفة موحدة لكل تمرين.',
      },
      {
        'title': 'Relationship Between Training Load, Neuromuscular Fatigue, and Daily Well-Being in Elite Young Wrestlers',
        'authors': 'Yildiz, M., Akyildiz, Z., Gunay, M., & Clemente, F. M.',
        'year': 2024,
        'publisher': 'Research Quarterly for Exercise and Sport, 95(2), 303–312',
        'doi': '10.1080/02701367.2023.2198575',
        'url': 'https://doi.org/10.1080/02701367.2023.2198575',
        'age': 'المصارعون الناشئون/الشباب النخبة',
        'relevance': 'دراسة مباشرة في المصارعة تربط مؤشرات حمل التدريب بالتعب العصبي العضلي والرفاه اليومي.',
        'notes': 'نُشر إلكترونيًا في 27 يونيو 2023 وصدر ضمن مجلد 2024. بيانات المؤلفين والمجلد والصفحات متحققة. يجب مراجعة المنهج والعينة قبل تحويل النتائج إلى قواعد.',
      },
      {
        'title': 'Weekly Variations in the Workload of Turkish National Youth Wrestlers: A Season of Complete Preparation',
        'authors': 'Nobari, H., Silva, R., Clemente, F. M., Akyildiz, Z., Ardigò, L. P., & Pérez-Gómez, J.',
        'year': 2021,
        'publisher': 'International Journal of Environmental Research and Public Health, 18(7), 3832',
        'doi': '10.3390/ijerph18073832',
        'url': 'https://doi.org/10.3390/ijerph18073832',
        'age': 'مصارعو المنتخب التركي للناشئين تحت 17 سنة',
        'relevance': 'دراسة طولية مباشرة في المصارعة لمتابعة الحمل الأسبوعي باستخدام الجهد المدرك ومؤشرات الحمل عبر موسم الإعداد.',
        'notes': 'دراسة مفتوحة النص، تابعت عشرة مصارعين ناشئين على مدى 32 أسبوعًا. بياناتها الببليوجرافية متحققة. يجب عدم تعميم الجرعات أو مؤشرات الحمل خارج سياق العينة دون مراجعة.',
      },
    ];

    await db.transaction((txn) async {
      for (final source in sources) {
        final doi = source['doi']! as String;
        final existing = await txn.query(
          'scientific_references',
          columns: ['id'],
          where: 'doi = ?',
          whereArgs: [doi],
          limit: 1,
        );
        if (existing.isNotEmpty) continue;
        await txn.insert('scientific_references', {
          'title': source['title'],
          'authors': source['authors'],
          'publication_year': source['year'],
          'publisher': source['publisher'],
          'reference_type': 'بحث محكم',
          'topic': 'تقنين الأحمال',
          'age_scope': source['age'],
          'wrestling_relevance': source['relevance'],
          'doi': doi,
          'source_url': source['url'],
          'quality_notes': source['notes'],
          'processing_status': 'metadata_only',
          'extracted_character_count': 0,
          'review_status': 'pending_review',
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

  /// Returns page-level candidates with complete citation metadata.
  /// This is a bounded lexical candidate query; relevance ranking is handled
  /// by ScientificReferenceRetrieval and approval remains a separate check.
  Future<List<Map<String, Object?>>> getScientificReferenceEvidenceCandidates(
    String query, {int limit = 500}
  ) async {
    final tokens = RegExp(r'[\u0600-\u06FFa-zA-Z0-9]{2,}')
        .allMatches(query.trim())
        .map((match) => match.group(0)!)
        .toSet()
        .take(8)
        .toList();
    if (tokens.isEmpty) return [];
    final clauses = List.filled(tokens.length, 'p.page_text LIKE ?').join(' OR ');
    final args = <Object?>[
      ...tokens.map((token) => '%$token%'),
      limit.clamp(1, 1000),
    ];
    return (await database).rawQuery('''
      SELECT p.reference_id, p.page_number, p.page_text,
             r.title, r.authors, r.publication_year, r.review_status,
             r.topic, r.reference_type
      FROM scientific_reference_pages p
      JOIN scientific_references r ON r.id = p.reference_id
      WHERE ($clauses)
      ORDER BY r.updated_at DESC, r.title COLLATE NOCASE ASC,
               p.page_number ASC
      LIMIT ?
    ''', args);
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

  /// Imports each built-in catalog version once. Existing edits/deletions are preserved.
  /// A later catalog version adds only new catalog keys without duplicating user records.
  Future<int> ensureWrestlingExerciseSeed() async {
    final db = await database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exercise_seed_registry(
        seed_version INTEGER PRIMARY KEY,
        imported_at TEXT NOT NULL,
        item_count INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_exercise_library_catalog_key '
      'ON exercise_library(catalog_key) WHERE catalog_key IS NOT NULL',
    );
    final version = WrestlingExerciseSeed.catalogVersion;
    final imported = await db.query(
      'exercise_seed_registry',
      where: 'seed_version = ?',
      whereArgs: [version],
      limit: 1,
    );
    if (imported.isNotEmpty) return 0;

    var inserted = 0;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final marker = await txn.query(
        'exercise_seed_registry',
        where: 'seed_version = ?',
        whereArgs: [version],
        limit: 1,
      );
      if (marker.isNotEmpty) return;
      for (final entry in WrestlingExerciseSeed.entries) {
        final key = entry['catalog_key']?.toString();
        if (key == null || key.isEmpty) continue;
        final existing = await txn.query(
          'exercise_library',
          columns: ['id'],
          where: 'catalog_key = ?',
          whereArgs: [key],
          limit: 1,
        );
        if (existing.isNotEmpty) continue;
        await txn.insert('exercise_library', {
          ...entry,
          'created_at': now,
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        inserted++;
      }
      await txn.insert('exercise_seed_registry', {
        'seed_version': version,
        'imported_at': now,
        'item_count': inserted,
      });
    });
    return inserted;
  }


  /// Additively imports the 50 warm-up/cool-down entries and creates
  /// separate age-suitability records. Existing exercise rows are never updated.
  Future<int> ensureWrestlingWarmupCooldownSeedV1() async {
    final db = await database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS warmup_cooldown_seed_registry(
        seed_version INTEGER PRIMARY KEY,
        imported_at TEXT NOT NULL,
        item_count INTEGER NOT NULL
      )
    ''');
    const version = WrestlingWarmupCooldownSeed.catalogVersion;
    final marker = await db.query(
      'warmup_cooldown_seed_registry',
      where: 'seed_version = ?',
      whereArgs: [version],
      limit: 1,
    );
    if (marker.isNotEmpty) return 0;
    final now = DateTime.now().toIso8601String();
    var inserted = 0;
    await db.transaction((txn) async {
      final current = await txn.query(
        'warmup_cooldown_seed_registry',
        where: 'seed_version = ?',
        whereArgs: [version],
        limit: 1,
      );
      if (current.isNotEmpty) return;
      for (final entry in WrestlingWarmupCooldownSeed.entries) {
        final key = entry['catalog_key']?.toString() ?? '';
        if (key.isEmpty) continue;
        var rows = await txn.query(
          'exercise_library',
          columns: ['id'],
          where: 'catalog_key = ?',
          whereArgs: [key],
          limit: 1,
        );
        int exerciseId;
        if (rows.isNotEmpty) {
          exerciseId = rows.first['id'] as int;
        } else {
          exerciseId = await txn.insert('exercise_library', {
            ...entry,
            'created_at': now,
            'updated_at': now,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
          if (exerciseId <= 0) {
            rows = await txn.query('exercise_library', columns: ['id'],
              where: 'catalog_key = ?', whereArgs: [key], limit: 1);
            if (rows.isEmpty) continue;
            exerciseId = rows.first['id'] as int;
          } else {
            inserted++;
          }
        }
        for (final age in const ['براعم', 'ناشئين']) {
          final suitabilityKey = 'warmup_cooldown_v1:$key:$age';
          final suitabilityRows = await txn.query(
            'exercise_population_suitability',
            columns: ['id'],
            where: 'suitability_key = ?',
            whereArgs: [suitabilityKey],
            limit: 1,
          );
          if (suitabilityRows.isNotEmpty) continue;
          final conditional = key == 'WAC-WC-026' ||
              key == 'WAC-WC-035' || key == 'WAC-WC-048';
          await txn.insert('exercise_population_suitability', {
            'suitability_key': suitabilityKey,
            'exercise_id': exerciseId,
            'age_group': age,
            'suitability_status': conditional ? 'مناسب بشروط' : 'مناسب',
            'training_level_guidance': conditional
                ? 'يتطلب خبرة مناسبة وتقييمًا فرديًا وإشرافًا مباشرًا.'
                : 'يُختار وفق القدرة الحركية والعمر التدريبي واستجابة اللاعب.',
            'prerequisites': conditional
                ? (key == 'WAC-WC-026'
                    ? 'للاعب المعتاد على جسر المصارعة فقط وتحت إشراف مباشر؛ يمنع عند ألم الرقبة أو الظهر، ولا يُستخدم بديلًا للإحماء العام.'
                    : key == 'WAC-WC-035'
                        ? 'إطالة لطيفة دون سحب الرأس باليد؛ توقف عند الألم أو التنميل أو الدوار.'
                        : 'ضغط خفيف على الأنسجة العضلية فقط؛ تجنب العمود الفقري والمفاصل ومناطق الإصابة.')
                : 'تنفيذ متدرج دون ألم؛ إيقاف الأداء عند الدوار أو الألم أو فقد السيطرة.',
            'regression_guidance': 'تقليل المدى أو الزمن أو اختيار بديل منخفض الشدة مثل المشي والتحريك النشط.',
            'progression_guidance': 'زيادة المدى أو الإيقاع تدريجيًا مع ثبات جودة الحركة ودون ألم.',
            'rationale': 'إحماء/تهدئة مقترحة للمصارعة؛ المرجع يدعم المبادئ العامة ولا يثبت هذا التدريب أو جرعته منفردًا.',
            'evidence_basis': 'scientific_principles_inference',
            'source_id': null,
            'source_page': null,
            'source_section': entry['technical_focus'],
            'review_status': 'pending_scientific_review',
            'coach_approval_status': 'pending_coach_review',
            'created_at': now,
            'updated_at': now,
          });
        }
      }
      await txn.insert('warmup_cooldown_seed_registry', {
        'seed_version': version,
        'imported_at': now,
        'item_count': inserted,
      });
    });
    return inserted;
  }

  /// Registers the USA Wrestling Level 2 Greco-Roman curriculum source and
  /// creates pending age-suitability review records for the ten additive drills.
  /// These records cannot enter automatic generation until BOTH reviews approve.
  Future<int> ensureGrecoCurriculumExerciseSuitabilityV1() async {
    final db = await database;
    const sourceId = 'usawrestling:greco-level2-practice-plans';
    final now = DateTime.now().toIso8601String();
    await db.insert('exercise_evidence_sources', {
      'source_id': sourceId,
      'title': 'USA Wrestling Core Curriculum: Level 2 Greco-Roman — Practice Plans',
      'authors': 'USA Wrestling',
      'year': null,
      'journal': null,
      'volume_issue_pages': '19-page practice-plan extract; six-week curriculum',
      'doi': null,
      'url': null,
      'source_type': 'official_coaching_curriculum',
      'peer_reviewed': 0,
      'quality_assessment': 'Official coaching curriculum, not a peer-reviewed intervention study. The supplied extract does not identify publication year, participant age, sex, or a tested population. Practice-segment times must not be interpreted as validated single-exercise doses.',
      'metadata_json': '{"document":"greco2-PracticePlan.pdf","weeks":6,"sessions_per_week":3,"age":"not_reported","sex":"not_reported"}',
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    const drills = <Map<String, String>>[
      {'key':'WAC-EX-233','pages':'8-9'},
      {'key':'WAC-EX-234','pages':'14-15'},
      {'key':'WAC-EX-235','pages':'15-17'},
      {'key':'WAC-EX-236','pages':'17,19'},
      {'key':'WAC-EX-237','pages':'11,19'},
      {'key':'WAC-EX-238','pages':'15'},
      {'key':'WAC-EX-239','pages':'12-13'},
      {'key':'WAC-EX-240','pages':'13-14'},
      {'key':'WAC-EX-241','pages':'18-19'},
      {'key':'WAC-EX-242','pages':'9'},
    ];
    var inserted = 0;
    await db.transaction((txn) async {
      for (final drill in drills) {
        final exercises = await txn.query('exercise_library', columns: ['id'],
          where: 'catalog_key = ?', whereArgs: [drill['key']], limit: 1);
        if (exercises.isEmpty) continue;
        final exerciseId = exercises.single['id'] as int;
        for (final age in const ['براعم', 'ناشئين']) {
          final key = 'greco_level2:' + drill['key']! + ':' + age + ':suitability:v1';
          final existing = await txn.query('exercise_population_suitability',
            columns: ['id'], where: 'suitability_key = ?', whereArgs: [key], limit: 1);
          if (existing.isNotEmpty) continue;
          await txn.insert('exercise_population_suitability', {
            'suitability_key': key,
            'exercise_id': exerciseId,
            'age_group': age,
            'suitability_status': 'مناسب بشروط',
            'training_level_guidance': 'العمر ومستوى الخبرة غير محددين في الدليل؛ يحدد المستوى بعد مراجعة العمر البيولوجي والخبرة وإتقان المهارة.',
            'prerequisites': 'مراجعة علمية وقرار مدرب إلزاميان قبل التوليد الآلي؛ إشراف مدرب مصارعة رومانية؛ التحقق من النضج والخبرة والألم والإصابات؛ الالتزام باشتراطات السلامة الخاصة بالتدريب.',
            'regression_guidance': 'تبسيط المهمة، خفض المقاومة، إبطاء الإشارة، أو أداء الجزء التمهيدي دون شريك/على دمية وفق نوع التدريب.',
            'progression_guidance': 'لا تدرج قبل اكتمال المراجعتين؛ بعد الاعتماد تزداد واقعية الموقف أو سرعة الإشارة تدريجيًا مع ثبات التقنية.',
            'rationale': 'المصدر دليل منهجي روماني يورد هذا النوع من المهارات؛ لا يحدد الفئة العمرية أو الجنس ولا يقدم جرعة مفردة. لذلك لا تُستنتج الملاءمة من اسم المستوى وحده.',
            'evidence_basis': 'curriculum_pending_review',
            'source_id': sourceId,
            'source_page': drill['pages'],
            'source_section': 'USA Wrestling Core Curriculum — Level 2 Greco-Roman practice plan',
            'review_status': 'pending_scientific_review',
            'coach_approval_status': 'pending_coach_review',
            'created_at': now,
            'updated_at': now,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
          inserted++;
        }
      }
    });
    return inserted;
  }
  /// Migrates the already-reviewed Wrestling+ evidence labels into the normalized
  /// source/dose registry. It links only existing catalog keys and never changes
  /// exercise rows or coach-entered dose fields.
  Future<int> ensureWrestlingPlusDoseEvidenceRecords() async {
    final db = await database;
    const sourceId = 'doi:10.1186/s13018-025-05911-z';
    const sourceTitle =
        'Effects of the wrestling+ injury prevention program in freestyle wrestlers: a two-arm randomized controlled trial';
    const sourceAuthors = 'Bayati, R., Shamsi Majelan, A., & Zarei, H.';
    const sourceUrl = 'https://doi.org/10.1186/s13018-025-05911-z';
    final now = DateTime.now().toIso8601String();
    var inserted = 0;

    await db.transaction((txn) async {
      await txn.insert('exercise_evidence_sources', {
        'source_id': sourceId,
        'title': sourceTitle,
        'authors': sourceAuthors,
        'year': 2025,
        'journal': 'BMC Sports Science, Medicine and Rehabilitation',
        'doi': '10.1186/s13018-025-05911-z',
        'url': sourceUrl,
        'source_type': 'peer_reviewed_randomized_controlled_trial',
        'peer_reviewed': 1,
        'quality_assessment': 'Primary study; protocol fields are recorded only where explicitly reported.',
        'created_at': now,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await txn.update(
        'exercise_evidence_sources',
        {
          'source_type': 'peer_reviewed_controlled_intervention_study',
          'quality_assessment':
              'Full text reviewed. The study compares a controlled two-arm intervention, but allocation is described inconsistently (cluster randomization versus participant-level matching/allocation). Do not overstate the randomization method. Figure 4 gives a 14-slot warm-up; only exact catalog movement matches are linked.',
          'updated_at': now,
        },
        where: 'source_id = ?',
        whereArgs: [sourceId],
      );

      for (final entry in WrestlingExerciseSeed.entries) {
        if (entry['dose_evidence_class'] != 'direct_protocol' ||
            entry['dose_source_url'] != sourceUrl) {
          continue;
        }
        final catalogKey = entry['catalog_key']?.toString();
        if (catalogKey == null || catalogKey.isEmpty) continue;
        final evidenceKey = 'wrestling_plus_2025:$catalogKey';
        final existingEvidence = await txn.query(
          'exercise_dose_evidence',
          columns: ['id'],
          where: 'evidence_key = ?',
          whereArgs: [evidenceKey],
          limit: 1,
        );
        final exerciseRows = await txn.query(
          'exercise_library',
          columns: ['id'],
          where: 'catalog_key = ?',
          whereArgs: [catalogKey],
          limit: 1,
        );
        if (existingEvidence.isNotEmpty) {
          // Repair an earlier import that created the evidence row before
          // its catalog exercise was present. Only attach the exact seed key,
          // and only while both scientific and coach reviews are still pending.
          if (exerciseRows.isNotEmpty) {
            await txn.update(
              'exercise_dose_evidence',
              {
                'exercise_id': exerciseRows.first['id'],
                'updated_at': now,
              },
              where: "evidence_key = ? AND exercise_id IS NULL AND review_status = 'pending_scientific_review' AND coach_approval_status = 'pending_coach_review'",
              whereArgs: [evidenceKey],
            );
          }
          continue;
        }
        if (exerciseRows.isEmpty) continue;

        final protocolNote = entry['dose_evidence_note']?.toString() ?? '';
        await txn.insert('exercise_dose_evidence', {
          'evidence_key': evidenceKey,
          'exercise_id': exerciseRows.first['id'],
          'candidate_exercise_name': entry['exercise_name'],
          'source_id': sourceId,
          'dose_class': 'direct_protocol',
          'age_group': 'ناشئين',
          'age_min': 16,
          'age_max': 17,
          'sex': 'ذكور',
          'wrestling_style': 'حرة',
          'training_level': 'متقدم',
          'training_age_years_min': 2,
          'sample_size': 80,
          'sample_description':
              'Male cadet freestyle wrestlers aged 16–17 years; at least 2 years of training experience; study classification Tier 3 (highly trained/national level).',
          'goal': 'Injury-prevention warm-up',
          'sets': null,
          'reps': null,
          'work_seconds': null,
          'rest_between_reps_seconds': null,
          'rest_between_sets_seconds': null,
          'intensity_value': null,
          'intensity_method': null,
          'frequency_per_week': 3,
          'intervention_weeks': 24,
          'session_duration_seconds': 1200,
          'progression_description':
              'Three progressive levels, each lasting 8 weeks; supervised intervention.',
          'execution_protocol': protocolNote,
          'source_page': entry['dose_source_page'],
          'source_section': 'Methods—Participants and Intervention',
          'table_figure': 'Figure 4',
          'reported_fields_json': jsonEncode([
            'age_min',
            'age_max',
            'sex',
            'wrestling_style',
            'training_age_years_min',
            'sample_size',
            'frequency_per_week',
            'intervention_weeks',
            'session_duration_seconds',
            'progression_description',
            'exercise_work_protocol_text',
          ]),
          'unreported_fields_json': jsonEncode([
            'sets',
            'reps',
            'rest_between_reps_seconds',
            'rest_between_sets_seconds',
            'intensity_value',
            'intensity_method',
            'exercise_work_seconds_numeric',
          ]),
          'derived_fields_json': '[]',
          'applicability_json': jsonEncode({
            'age_group_match': 'ناشئين فقط؛ العينة 16–17 سنة',
            'sex_match': 'ذكور فقط',
            'style_match': 'حرة فقط',
            'training_level_match': 'Tier 3 / highly trained',
            'younger_children_transfer': 'not validated',
            'greco_roman_transfer': 'not validated',
            'female_transfer': 'not validated',
          }),
          'limitations':
              'The published figure provides exercise-specific work descriptions but does not establish every numeric dose component. Do not infer missing sets, repetitions, rest, or intensity.',
          'safety_constraints':
              'Neck and partner-resisted movements require qualified supervision and exercise-specific risk review.',
          'review_status': 'pending_scientific_review',
          'coach_approval_status': 'pending_coach_review',
          'created_at': now,
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        inserted++;
      }

      // Reclassify four earlier Wrestling+ links whose source movement is
      // composite or variant-specific rather than an exact match to the
      // current catalog exercise. Keep the exercise rows and source metadata;
      // only detach the unsupported dose-to-exercise association.
      const uncertainWrestlingPlusMatches = <String, String>{
        'WAC-EX-221':
            'تضم الدراسة ثلاثة مستويات مختلفة للتوازن على ساق واحدة؛ المستوى الأول قرفصاء/مد، والمستويان التاليان يضيفان الدوران وBosu. لا تطابق جرعة 30 ثانية لكل ساق هذا المدخل بصيغته الحالية.',
        'WAC-EX-223':
            'يمسك الشريك قدمي اللاعب ويرفعهما أثناء الضغط في الدراسة، بينما يصف المدخل مساعدة الشريك لتنظيم/تقليل المقاومة؛ دور الشريك مختلف، لذلك لا تنسب مدة 45 ثانية لهذا المدخل.',
        'WAC-EX-225':
            'الدقيقة المنشورة تخص نشاطًا مركبًا للمصارعة في الوقوف يتضمن Pummeling والخداع والمناوشة باليدين، ولا تمثل جرعة Pummeling منفردًا.',
        'WAC-EX-226':
            'يحدد المصدر الدفع من خلف الشريك مع الحفاظ على الوقفة، بينما لا يحدد المدخل موضع الدفع من الخلف؛ يظل مرشحًا حتى تتأكد مطابقة التنفيذ.',
      };
      for (final entry in uncertainWrestlingPlusMatches.entries) {
        await txn.update(
          'exercise_library',
          {
            'evidence_class': 'coach_adaptation',
            'evidence_note': entry.value,
            'dosage_notes': 'لا توجد جرعة مباشرة مطابقة لهذا المدخل. ' + entry.value,
            'dose_basis': 'not_reported',
            'dose_evidence_class': 'not_established',
            'dose_evidence_note': entry.value,
          },
          where: 'catalog_key = ? AND review_status = ?',
          whereArgs: [entry.key, 'needs_review'],
        );
        await txn.update(
          'exercise_dose_evidence',
          {
            'exercise_id': null,
            'dose_class': 'direct_protocol',
            'limitations': entry.value,
            'updated_at': now,
          },
          where: "evidence_key = ? AND review_status = 'pending_scientific_review' AND coach_approval_status = 'pending_coach_review'",
          whereArgs: ['wrestling_plus_2025:${entry.key}'],
        );
      }

      // Preserve the whole Wrestling+ schedule as a program-level record,
      // separately from the exact exercise-level links above.
      const programLevelKey = 'wrestling_plus_2025:program-level';
      final existingProgramRecord = await txn.query(
        'exercise_dose_evidence',
        columns: ['id'],
        where: 'evidence_key = ?',
        whereArgs: [programLevelKey],
        limit: 1,
      );
      if (existingProgramRecord.isEmpty) {
        await txn.insert('exercise_dose_evidence', {
          'evidence_key': programLevelKey,
          'candidate_exercise_name': 'Wrestling+ — برنامج إحماء وقائي من 14 بندًا',
          'source_id': sourceId,
          'dose_class': 'direct_protocol',
          'age_group': 'ناشئين',
          'age_min': 16,
          'age_max': 17,
          'sex': 'ذكور',
          'wrestling_style': 'حرة',
          'training_level': 'متقدم',
          'training_age_years_min': 2,
          'sample_size': 80,
          'sample_description':
              '80 male cadet freestyle wrestlers aged 16–17 years; at least 2 years of experience; Tier 3/highly trained.',
          'goal': 'Injury-prevention warm-up program',
          'frequency_per_week': 3,
          'intervention_weeks': 24,
          'session_duration_seconds': 1200,
          'progression_description':
              'Three levels of 8 weeks each; progression based on performance at the preceding level.',
          'execution_protocol':
              'Program-level record only: 14 numbered exercise slots in Figure 4 (six in Part 1, five level-based slots in Part 2, and three in Part 3); 20 minutes per session, three times weekly for 24 weeks. This is not a dose for any single exercise.',
          'source_page': '3–7',
          'source_section': 'Methods—Participants and Intervention',
          'table_figure': 'Figure 4',
          'reported_fields_json': jsonEncode([
            'age_min','age_max','sex','wrestling_style',
            'training_age_years_min','sample_size','frequency_per_week',
            'intervention_weeks','session_duration_seconds',
            'exercise_slot_count','three_level_progression'
          ]),
          'unreported_fields_json': jsonEncode([
            'individual_exercise_rest','quantified_intensity',
            'external_load','objective_level_advancement_criteria',
            'exercise_specific_progression_details'
          ]),
          'limitations':
              'Direct population is male freestyle cadet wrestlers aged 16–17 with at least 2 years of experience. Do not transfer this program schedule to younger children, girls, or Greco-Roman wrestlers. Individual movements are linked only where an exact catalog match is supported.',
          'safety_constraints':
              'Neck and partner-resisted movements require qualified supervision and exercise-specific risk review.',
          'review_status': 'pending_scientific_review',
          'coach_approval_status': 'pending_coach_review',
          'created_at': now,
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
    return inserted;
  }

  /// Adds further primary-study protocol records with explicit population strata.
  /// Records are staged for review; candidate-only movements are not auto-added
  /// to the exercise catalog and no existing coach dose is changed.
  Future<int> ensureAdditionalYouthDoseEvidenceRecords() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    const sources = <Map<String, Object?>>[
      {
        'source_id': 'doi:10.56580/geomedi65',
        'title': 'The methodology of developing speed and strength abilities in boys aged 10-12 who are engaged in Greco-Roman wrestling',
        'authors': 'Edisher Machaidze et al.; N. Kucher',
        'year': 2025,
        'journal': 'Modern Issues of Medicine and Management',
        'doi': '10.56580/geomedi65',
        'url': 'https://doi.org/10.56580/geomedi65',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed; partial protocol reporting. Exact repetitions and some dose elements absent.',
      },
      {
        'source_id': 'doi:10.3390/sports13120428',
        'title': 'Applied Research on the Impact of a Neuromotor Development Program on the Lower Limb Strength of Junior Athletes in Greco-Roman Wrestling',
        'authors': 'F. Vasilescu, N. Leonte, C. M. Porfireanu, V. Tudor',
        'year': 2025,
        'journal': 'Sports',
        'doi': '10.3390/sports13120428',
        'url': 'https://doi.org/10.3390/sports13120428',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed; detailed weekly exercise table; no quantified intensity and limited rest/progression reporting.',
      },
      {
        'source_id': 'doi:10.33438/ijdshs.1633914',
        'title': 'Investigation of the Effects of Reaction (Spark) and Calisthenic Training on Performance Development in 12-14 Year Old Wrestlers',
        'authors': 'A. Yavuz, S. Dağdelen',
        'year': 2025,
        'journal': 'International Journal of Disabilities Sports and Health Sciences',
        'doi': '10.33438/ijdshs.1633914',
        'url': 'https://doi.org/10.33438/ijdshs.1633914',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed; schedule has reporting inconsistencies and the reported mean age conflicts with the stated age range.',
      },
    ];

    final records = <Map<String, Object?>>[
      {
        'evidence_key': 'vasilescu_2025:WAC-EX-065',
        'candidate_exercise_name': 'قفز جانبي يتبعه اختراق (دراسة رومانية؛ مرشح غير مرتبط)',
        'source_id': 'doi:10.3390/sports13120428',
        'dose_class': 'direct_protocol',
        'age_group': 'براعم',
        'age_min': 10,
        'age_max': 12,
        'sex': 'غير محدد',
        'wrestling_style': 'رومانية',
        'training_level': 'غير محدد',
        'sample_size': 28,
        'sample_description': '28 junior Greco-Roman wrestlers, 14 experimental and 14 control; age 10–12; sex not reported; minimum experience described ambiguously as 6 months–1 year.',
        'goal': 'Plyometric speed-strength integrated with wrestling penetration',
        'sets': 3,
        'reps': '6 لكل جانب',
        'frequency_per_week': 2,
        'execution_protocol': 'Lateral jumps followed by penetration into attack position; listed Day 1 and Day 3 in Table 3. The source does not specify a partner obstacle.',
        'source_page': '7',
        'source_section': 'Weekly training program',
        'table_figure': 'Table 3, Day 1 and Day 3',
        'reported_fields_json': jsonEncode(['age_min','age_max','wrestling_style','sample_size','sets','reps','frequency_per_week']),
        'unreported_fields_json': jsonEncode(['sex','intensity_value','rest_between_sets_seconds','exercise_specific_progression','training_maturation']),
        'progression_description': 'The overall program is described as progressive across macrocycles/mesocycles; no exercise-specific progression is reported.',
        'limitations': 'Sex is not reported. The 17-month program date range differs slightly between the study-design text and Table 2. No intensity or rest is given for this drill.',
      },
      {
        'evidence_key': 'vasilescu_2025:WAC-EX-066',
        'catalog_key': 'WAC-EX-066',
        'candidate_exercise_name': 'قفز من وضع الحراسة',
        'source_id': 'doi:10.3390/sports13120428',
        'dose_class': 'direct_protocol',
        'age_group': 'براعم',
        'age_min': 10,
        'age_max': 12,
        'sex': 'غير محدد',
        'wrestling_style': 'رومانية',
        'training_level': 'غير محدد',
        'sample_size': 28,
        'sample_description': '28 junior Greco-Roman wrestlers, 14 experimental and 14 control; age 10–12; sex not reported.',
        'goal': 'Plyometric explosiveness from wrestling guard',
        'sets': null,
        'reps': '10 reps/set; 3 sets on Day 1 and 2 sets on Day 2',
        'frequency_per_week': 2,
        'execution_protocol': 'Jumps from guard position; Day 1: 3×10; Day 2: 2×10 (Table 3).',
        'source_page': '7',
        'source_section': 'Weekly training program',
        'table_figure': 'Table 3, Day 1 and Day 2',
        'reported_fields_json': jsonEncode(['age_min','age_max','wrestling_style','sample_size','reps','sets_by_session','frequency_per_week']),
        'unreported_fields_json': jsonEncode(['sex','intensity_value','rest_between_sets_seconds','exercise_specific_progression','training_maturation']),
        'progression_description': 'Overall program described as progressive; no jump-specific progression is specified.',
        'limitations': 'Sex not reported; no intensity or inter-set rest. Program dates differ slightly between narrative and Table 2.',
      },
      {
        'evidence_key': 'vasilescu_2025:drop-jump-candidate',
        'candidate_exercise_name': 'قفز هبوطي مع ارتداد فوري وإعادة تموضع (Drop jump)',
        'source_id': 'doi:10.3390/sports13120428',
        'dose_class': 'direct_protocol',
        'age_group': 'براعم',
        'age_min': 10,
        'age_max': 12,
        'sex': 'غير محدد',
        'wrestling_style': 'رومانية',
        'training_level': 'غير محدد',
        'sample_size': 28,
        'sample_description': '28 junior Greco-Roman wrestlers, age 10–12; sex not reported.',
        'goal': 'Reactive strength and lower-limb neuromotor development',
        'sets': 3,
        'reps': '8',
        'frequency_per_week': 2,
        'execution_protocol': 'Drop jumps with immediate take-off and repositioning for engagement; listed Day 1 and Day 3. Kept as an unlinked candidate because the existing WAC-EX-067 describes landing then stopping, which is not the same movement.',
        'source_page': '7',
        'source_section': 'Weekly training program; exercise descriptions',
        'table_figure': 'Table 3, Day 1 and Day 3',
        'reported_fields_json': jsonEncode(['age_min','age_max','wrestling_style','sample_size','sets','reps','frequency_per_week','movement_description']),
        'unreported_fields_json': jsonEncode(['sex','intensity_value','rest_between_sets_seconds','drop_height','contact_time_target','exercise_specific_progression']),
        'progression_description': 'Overall program is described as progressive; no drop-jump-specific progression is supplied.',
        'limitations': 'Do not attach to WAC-EX-067: the existing WAC exercise is a controlled landing with a stop, not an immediate rebound. Candidate needs scientific and coach review before catalog addition.',
      },
      {
        'evidence_key': 'vasilescu_2025:WAC-EX-026',
        'catalog_key': 'WAC-EX-026',
        'candidate_exercise_name': 'رمي كرة طبية رأسي',
        'source_id': 'doi:10.3390/sports13120428',
        'dose_class': 'direct_protocol',
        'age_group': 'براعم',
        'age_min': 10,
        'age_max': 12,
        'sex': 'غير محدد',
        'wrestling_style': 'رومانية',
        'training_level': 'غير محدد',
        'sample_size': 28,
        'sample_description': '28 junior Greco-Roman wrestlers, age 10–12; sex not reported.',
        'goal': 'Explosive upper-body strength',
        'sets': 3,
        'reps': '8',
        'frequency_per_week': 1,
        'execution_protocol': 'Vertical medicine-ball throws from strength positions; explicitly listed on Day 2 as 3×8.',
        'source_page': '7',
        'source_section': 'Weekly training program',
        'table_figure': 'Table 3, Day 2',
        'reported_fields_json': jsonEncode(['age_min','age_max','wrestling_style','sample_size','sets','reps','frequency_per_week']),
        'unreported_fields_json': jsonEncode(['sex','ball_mass','intensity_value','rest_between_sets_seconds','exercise_specific_progression']),
        'progression_description': 'No exercise-specific progression is reported.',
        'limitations': 'The paper does not report medicine-ball mass, intensity, or rest for this exercise.',
      },
      {
        'evidence_key': 'vasilescu_2025:WAC-EX-051',
        'candidate_exercise_name': 'رمي كرة طبية جانبي (وضع البداية غير محدد)',
        'source_id': 'doi:10.3390/sports13120428',
        'dose_class': 'direct_protocol',
        'age_group': 'براعم',
        'age_min': 10,
        'age_max': 12,
        'sex': 'غير محدد',
        'wrestling_style': 'رومانية',
        'training_level': 'غير محدد',
        'sample_size': 28,
        'sample_description': '28 junior Greco-Roman wrestlers, age 10–12; sex not reported.',
        'goal': 'Rotational explosive strength',
        'sets': 3,
        'reps': '8 لكل جانب',
        'frequency_per_week': 1,
        'execution_protocol': 'Lateral medicine-ball throws from strength positions; explicitly listed on Day 2 as 3×8 per side.',
        'source_page': '7',
        'source_section': 'Weekly training program',
        'table_figure': 'Table 3, Day 2',
        'reported_fields_json': jsonEncode(['age_min','age_max','wrestling_style','sample_size','sets','reps','frequency_per_week']),
        'unreported_fields_json': jsonEncode(['sex','ball_mass','intensity_value','rest_between_sets_seconds','exercise_specific_progression']),
        'progression_description': 'No exercise-specific progression is reported.',
        'limitations': 'The paper does not report medicine-ball mass, intensity, or rest for this exercise.',
      },
      {
        'evidence_key': 'machaidze_2025:partner-pushups',
        'candidate_exercise_name': 'ضغط متخصص بمقاومة شريك متقارب الوزن',
        'source_id': 'doi:10.56580/geomedi65',
        'dose_class': 'direct_protocol',
        'age_group': 'براعم',
        'age_min': 10,
        'age_max': 12,
        'sex': 'ذكور',
        'wrestling_style': 'رومانية',
        'training_level': 'غير محدد',
        'training_age_years_min': 3,
        'training_age_years_max': 4,
        'sample_size': 30,
        'sample_description': '30 boys aged 10–12 in initial training groups, in years 3–4 of training; 15 experimental and 15 control.',
        'goal': 'Strength and speed-strength',
        'sets_protocol_text': 'Performed in sets; exact number of sets not reported.',
        'reps': 'Progressively increasing repetitions; exact repetition counts not reported.',
        'frequency_per_week': 5,
        'intervention_weeks': 8,
        'rest_protocol_text': '3–5 minutes between sets; rest periods filled with relaxation techniques.',
        'execution_protocol': 'Specialized push-ups using a partner of approximately equal body weight; short-duration-tension method.',
        'source_page': '2–3',
        'source_section': 'Materials and Methods',
        'reported_fields_json': jsonEncode(['age_min','age_max','sex','wrestling_style','sample_size','training_age_years_min','training_age_years_max','frequency_per_week','intervention_weeks','reps_progression_text','rest_protocol_text']),
        'unreported_fields_json': jsonEncode(['sets','exact_reps','intensity_value','session_duration_seconds','exercise_specific_frequency']),
        'progression_description': 'Repetitions progressively increased; no numeric progression schedule is reported.',
        'limitations': 'Exact sets, repetitions, exercise-specific weekly frequency and load are not reported. Do not convert the testing 20-second duration into intervention dose.',
      },
      {
        'evidence_key': 'machaidze_2025:partner-pullups',
        'candidate_exercise_name': 'عقلة / سحب على العقلة',
        'source_id': 'doi:10.56580/geomedi65',
        'dose_class': 'direct_protocol',
        'age_group': 'براعم',
        'age_min': 10,
        'age_max': 12,
        'sex': 'ذكور',
        'wrestling_style': 'رومانية',
        'training_level': 'غير محدد',
        'training_age_years_min': 3,
        'training_age_years_max': 4,
        'sample_size': 30,
        'sample_description': '30 boys aged 10–12 in initial training groups, in years 3–4 of training.',
        'goal': 'Strength and speed-strength',
        'sets_protocol_text': 'Performed in sets; exact number of sets not reported.',
        'reps': 'Progressively increasing repetitions; exact repetition counts not reported.',
        'frequency_per_week': 5,
        'intervention_weeks': 8,
        'rest_protocol_text': '3–5 minutes between sets; rest periods filled with relaxation techniques.',
        'execution_protocol': 'Specialized pull-ups; short-duration-tension method.',
        'source_page': '2–3',
        'source_section': 'Materials and Methods',
        'reported_fields_json': jsonEncode(['age_min','age_max','sex','wrestling_style','sample_size','training_age_years_min','training_age_years_max','frequency_per_week','intervention_weeks','reps_progression_text','rest_protocol_text']),
        'unreported_fields_json': jsonEncode(['sets','exact_reps','intensity_value','session_duration_seconds','exercise_specific_frequency']),
        'progression_description': 'Repetitions progressively increased; no numeric progression schedule is reported.',
        'limitations': 'Exact sets, repetitions, exercise-specific weekly frequency and load are not reported.',
      },
      {
        'evidence_key': 'machaidze_2025:partner-squats',
        'candidate_exercise_name': 'قرفصاء بمقاومة شريك متقارب الوزن',
        'source_id': 'doi:10.56580/geomedi65',
        'dose_class': 'direct_protocol',
        'age_group': 'براعم',
        'age_min': 10,
        'age_max': 12,
        'sex': 'ذكور',
        'wrestling_style': 'رومانية',
        'training_level': 'غير محدد',
        'training_age_years_min': 3,
        'training_age_years_max': 4,
        'sample_size': 30,
        'sample_description': '30 boys aged 10–12 in initial training groups, in years 3–4 of training.',
        'goal': 'Strength and speed-strength',
        'sets_protocol_text': 'Performed in sets; exact number of sets not reported.',
        'reps': 'Progressively increasing repetitions; exact repetition counts not reported.',
        'frequency_per_week': 5,
        'intervention_weeks': 8,
        'rest_protocol_text': '3–5 minutes between sets; rest periods filled with relaxation techniques.',
        'execution_protocol': 'Squats with a partner of approximately equal body weight; short-duration-tension method.',
        'source_page': '2–3',
        'source_section': 'Materials and Methods',
        'reported_fields_json': jsonEncode(['age_min','age_max','sex','wrestling_style','sample_size','training_age_years_min','training_age_years_max','frequency_per_week','intervention_weeks','reps_progression_text','rest_protocol_text']),
        'unreported_fields_json': jsonEncode(['sets','exact_reps','intensity_value','session_duration_seconds','exercise_specific_frequency']),
        'progression_description': 'Repetitions progressively increased; no numeric progression schedule is reported.',
        'limitations': 'Exact sets, repetitions, exercise-specific weekly frequency and load are not reported.',
      },
      {
        'evidence_key': 'yavuz_2025:calisthenic-circuit',
        'candidate_exercise_name': 'دائرة كاليسثنيكس متعددة المحطات (بروتوكول جماعي)',
        'source_id': 'doi:10.33438/ijdshs.1633914',
        'dose_class': 'direct_protocol',
        'age_group': 'غير محدد',
        'age_min': 12,
        'age_max': 14,
        'sex': 'ذكور',
        'wrestling_style': 'غير محدد',
        'training_level': 'غير محدد',
        'training_age_years_min': 2,
        'sample_size': 15,
        'sample_description': '15 male wrestlers; stated age range 12–14, but reported mean age 11.93±0.70 is below the stated range; at least 2 years training and regular competition.',
        'goal': 'Calisthenic strength endurance',
        'sets': 3,
        'reps': '10 stations listed; the paper names more than 10 activities and does not clarify station allocation.',
        'work_seconds': 20,
        'rest_between_reps_seconds': 40,
        'rest_between_sets_seconds': 300,
        'frequency_per_week': 1,
        'intervention_weeks': 10,
        'execution_protocol': 'Thursday circuit in Table 1: 3 sets, 5 min rest between sets, 10 stations, 20 s work/40 s rest. The listed exercise names exceed the stated number of stations.',
        'source_page': '3',
        'source_section': 'Training Program',
        'table_figure': 'Table 1, Thursday calisthenics',
        'reported_fields_json': jsonEncode(['age_min','age_max','sex','training_age_years_min','sample_size','sets','work_seconds','rest_between_reps_seconds','rest_between_sets_seconds','intervention_weeks','frequency_per_week']),
        'unreported_fields_json': jsonEncode(['wrestling_style','intensity_value','station_to_exercise_mapping','exact_session_inclusion','progression']),
        'progression_description': 'No week-by-week progression is reported.',
        'limitations': 'The stated mean age conflicts with the age range; Wednesday is omitted from the schedule; station count and named activities do not match; do not assign this circuit dose to each station individually.',
      },
    ];

    var inserted = 0;
    await db.transaction((txn) async {
      for (final source in sources) {
        await txn.insert('exercise_evidence_sources', {
          ...source,
          'created_at': now,
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      for (final record in records) {
        final key = record['evidence_key']!.toString();
        final catalogKey = record['catalog_key']?.toString();
        int? exerciseId;
        if (catalogKey != null) {
          final matches = await txn.query(
            'exercise_library',
            columns: ['id'],
            where: 'catalog_key = ?',
            whereArgs: [catalogKey],
            limit: 1,
          );
          if (matches.isNotEmpty) exerciseId = matches.first['id'] as int;
        }
        final exists = await txn.query(
          'exercise_dose_evidence',
          columns: ['id'],
          where: 'evidence_key = ?',
          whereArgs: [key],
          limit: 1,
        );
        if (exists.isNotEmpty) {
          // Repair an earlier unlinked import only when the exact catalog key
          // is now present and the evidence has not been scientifically or
          // coach-approved. Candidate-only records have no catalog_key.
          if (exerciseId != null) {
            await txn.update(
              'exercise_dose_evidence',
              {'exercise_id': exerciseId, 'updated_at': now},
              where: "evidence_key = ? AND exercise_id IS NULL AND review_status = 'pending_scientific_review' AND coach_approval_status = 'pending_coach_review'",
              whereArgs: [key],
            );
          }
          continue;
        }
        final row = Map<String, Object?>.from(record)
          ..remove('catalog_key')
          ..['exercise_id'] = exerciseId
          ..['created_at'] = now
          ..['updated_at'] = now
          ..['review_status'] = 'pending_scientific_review'
          ..['coach_approval_status'] = 'pending_coach_review';
        await txn.insert(
          'exercise_dose_evidence',
          row,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        inserted++;
      }

      // The source is Greco-Roman, while WAC-EX-065 is explicitly Freestyle.
      // Keep the published dose as an unlinked candidate; do not transfer it
      // across styles merely because the movement label is similar.
      await txn.update(
        'exercise_dose_evidence',
        {
          'exercise_id': null,
          'candidate_exercise_name':
              'قفز جانبي يتبعه اختراق (دراسة رومانية؛ مرشح غير مرتبط)',
          'limitations':
              'The source sample is Greco-Roman, whereas WAC-EX-065 is catalogued as Freestyle. The movement label is similar, but no cross-style transfer is assumed; keep the source protocol unlinked pending a coach/scientific style-applicability review. Sex, intensity, rest and exercise-specific progression are not reported.',
          'updated_at': now,
        },
        where: "evidence_key = ? AND review_status = 'pending_scientific_review' AND coach_approval_status = 'pending_coach_review'",
        whereArgs: ['vasilescu_2025:WAC-EX-065'],
      );

      // The source reports lateral medicine-ball throws but does not specify
      // the starting position. Keep this protocol as an unlinked candidate:
      // the catalog entry WAC-EX-051 explicitly requires a standing start.
      // This also repairs databases that imported the earlier, overly broad link.
      await txn.update(
        'exercise_dose_evidence',
        {
          'exercise_id': null,
          'candidate_exercise_name': 'رمي كرة طبية جانبي (وضع البداية غير محدد)',
          'limitations': 'Table 3 reports lateral medicine-ball throws (3×8/side), but does not specify the starting position. No exact match is confirmed to WAC-EX-051, which requires a standing start; retain this as an unlinked source candidate. Ball mass, intensity, rest and exercise-specific progression are not reported.',
          'updated_at': now,
        },
        where: "evidence_key = ? AND review_status = 'pending_scientific_review' AND coach_approval_status = 'pending_coach_review'",
        whereArgs: ['vasilescu_2025:WAC-EX-051'],
      );
    });
    return inserted;
  }

  /// Stores the adult elite female drop-jump protocol in the advanced/adult
  /// stratum. It remains an unlinked candidate and is never a youth default.
  Future<int> ensureAdultFemaleDropJumpEvidenceRecord() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    const sourceId = 'doi:10.1016/j.heliyon.2024.e38146';
    await db.insert('exercise_evidence_sources', {
      'source_id': sourceId,
      'title': 'Effects of different drop height training on lower limb explosive, anaerobic power, and change of direction performance in Chinese elite female wrestler',
      'authors': 'Yin-Chuan Bai et al.; Yu-Peng Shen',
      'year': 2024,
      'journal': 'Heliyon',
      'doi': '10.1016/j.heliyon.2024.e38146',
      'url': 'https://doi.org/10.1016/j.heliyon.2024.e38146',
      'source_type': 'peer_reviewed_intervention_study',
      'peer_reviewed': 1,
      'quality_assessment': 'Full text reviewed; dose schedule reported, but individual readiness and youth applicability not established.',
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    const evidenceKey = 'bai_2024:elite_female_drop_jump';
    final existing = await db.query(
      'exercise_dose_evidence',
      columns: ['id'],
      where: 'evidence_key = ?',
      whereArgs: [evidenceKey],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      // "متقدم" is a training-experience level, not an age group. This
      // adult-only study does not belong to either youth age category.
      // Correct only records still awaiting both scientific and coach review.
      await db.update(
        'exercise_dose_evidence',
        {
          'age_group': 'غير محدد',
          'applicability_json': jsonEncode({
            'age_group_match': 'عينة بالغة؛ لا تُصنف ضمن براعم أو ناشئين',
            'sex_match': 'إناث',
            'style_match': 'غير محدد في الدراسة',
            'training_level_match': 'نخبة / متقدم',
            'youth_transfer': 'not validated; do not use as youth prescription',
            'greco_roman_transfer': 'not established',
            'freestyle_transfer': 'not established',
          }),
          'updated_at': now,
        },
        where: "evidence_key = ? AND review_status = 'pending_scientific_review' AND coach_approval_status = 'pending_coach_review'",
        whereArgs: [evidenceKey],
      );
      return 0;
    }

    await db.insert('exercise_dose_evidence', {
      'evidence_key': evidenceKey,
      'candidate_exercise_name': 'قفز هبوطي ارتدادي من صندوق (Drop-jump intervention)',
      'source_id': sourceId,
      'dose_class': 'direct_protocol',
      'age_group': 'غير محدد',
      'sex': 'إناث',
      'wrestling_style': 'غير محدد',
      'training_level': 'متقدم',
      'sample_size': 40,
      'sample_description': '40 elite Chinese female wrestlers; reported group mean ages approximately 24.5–26.6 years; wrestling style not identified in the extracted study description.',
      'goal': 'Lower-limb explosive power, anaerobic power, and change-of-direction performance',
      'sets': 5,
      'reps': 'Weeks 1–2: 8; weeks 3–4: 12; weeks 5–6: 15; weeks 7–8: 20',
      'frequency_per_week': 3,
      'intervention_weeks': 8,
      'rest_between_sets_seconds': 120,
      'rest_protocol_text': 'At least 48 hours between training sessions.',
      'execution_protocol': 'Drop-jump training with group-specific box heights of 20, 40, 60, or 80 cm. The exact box-height allocation and participant-level adjustment must be checked against the source tables before any practical transfer.',
      'source_page': '2, 4–6',
      'source_section': 'Methods, Sections 2.1–2.4',
      'table_figure': 'Tables 1–2',
      'reported_fields_json': jsonEncode([
        'sample_size',
        'sex',
        'training_level',
        'sets',
        'reps_progression',
        'frequency_per_week',
        'intervention_weeks',
        'rest_between_sets_seconds',
        'inter_session_rest_hours',
        'drop_height_groups_cm',
      ]),
      'unreported_fields_json': jsonEncode([
        'wrestling_style',
        'exact_individual_age',
        'training_age',
        'maturation_status',
        'rest_between_reps_seconds',
        'individual_height_adjustment_rule',
        'concurrent_wrestling_load',
      ]),
      'progression_description': 'Five sets per session; repetitions increase by two-week block: 8, 12, 15, then 20. Drop-height groups are 20/40/60/80 cm.',
      'applicability_json': jsonEncode({
        'age_group_match': 'عينة بالغة؛ لا تُصنف ضمن براعم أو ناشئين',
        'sex_match': 'إناث',
        'style_match': 'غير محدد في الدراسة',
        'training_level_match': 'نخبة',
        'youth_transfer': 'not validated; do not use as youth prescription',
        'greco_roman_transfer': 'not established',
        'freestyle_transfer': 'not established',
      }),
      'limitations': 'Adult elite female evidence only. It is not a validated protocol for براعم or ناشئين. Style was not identified. Do not assume that a higher drop height is suitable for every athlete.',
      'safety_constraints': 'Requires prior landing competency, qualified supervision, appropriate box-height selection, and monitoring of lower-limb symptoms and landing quality.',
      'review_status': 'pending_scientific_review',
      'coach_approval_status': 'pending_coach_review',
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    return 1;
  }

  /// Adds population-profile and assessment references without treating them
  /// as exercise prescriptions. Metadata stays source-level until exact full-text
  /// protocols are verified.
  Future<int> ensureAdditionalPopulationResearchSources() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final sources = <Map<String, Object?>>[
      {
        'source_id': 'doi:10.3390/sports8060081',
        'title': 'Body Composition and Physical Fitness Profiles of Elite Female Japanese Wrestlers Aged <12 Years until >20 Years',
        'authors': 'H. Arakawa, Daichi Yamashita, T. Arimitsu, Takashi Kawano, Takahiro Wada, S. Shimizu',
        'year': 2020,
        'journal': 'Sports',
        'doi': '10.3390/sports8060081',
        'url': 'https://doi.org/10.3390/sports8060081',
        'source_type': 'cross_sectional_population_profile',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Female elite Japanese cohort, 114 wrestlers, five source-defined age categories; cross-sectional profiling only, not an intervention or dose source.',
        'metadata_json': jsonEncode({
          'population': '114 elite Japanese female wrestlers',
          'age_categories': ['U-12 (<12)', 'U-15 (<15)', 'U-17 (<17)', 'U-20 (<20)', 'Senior (>20)'],
          'sample_counts': {'U-12':25,'U-15':29,'U-17':19,'U-20':27,'Senior':14},
          'style': 'not reported',
          'measures': ['BMI','body fat','fat-free mass','FFMI','grip strength','back strength','incline sit-up','rope climbing','300 m intermittent running'],
          'training_dose': 'not applicable; cross-sectional profile',
          'limitations': 'Elite national-camp cohort; no male comparator, no longitudinal data, no training-age years; source age labels must be preserved exactly.'
        }),
      },
      {
        'source_id': 'doi:10.3389/fphys.2025.1492446',
        'title': 'Respiratory muscle training improves aerobic capacity and respiratory muscle strength in youth wrestlers',
        'authors': 'Mehmet Ismail Tosun, Erkan Demirkan, Abdurrahim Kaplan, Yasemin Ari Yilmaz, Irem Eker Arici, Michael Favre, Veysi Aslan, Mehmet Kutlu',
        'year': 2025,
        'journal': 'Frontiers in Physiology',
        'volume_issue_pages': '16, Article 1492446',
        'doi': '10.3389/fphys.2025.1492446',
        'url': 'https://doi.org/10.3389/fphys.2025.1492446',
        'source_type': 'peer_reviewed_controlled_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Controlled intervention with a comparison group; although the methods describe simple random allocation, the authors acknowledge that a formal randomization procedure was not implemented. Do not label this source as a confirmed randomized controlled trial. A reproducible device-based inspiratory-muscle protocol is reported for adolescent male freestyle wrestlers. It is retained at program/source level because the intervention requires a specific respiratory loading device and does not match an existing wrestling exercise row. No progression was applied; the authors identify this as a limitation.',
        'metadata_json': jsonEncode({
          'population': '26 recruited; 22 completed and analyzed (11 intervention, 11 control); male freestyle wrestlers.',
          'age': 'Eligibility 14–16 years; analyzed sample mean 14.8 ± 0.4 years. Preserve eligibility range separately from mean.',
          'training_age': 'At least 4 years of wrestling training; no prior respiratory muscle training.',
          'wrestling_style': 'Freestyle (all participants).',
          'intervention': 'Inspiratory respiratory muscle training (RMT) added to regular wrestling training.',
          'protocol': 'POWERbreathe Classic Blue device; 30 inspiratory repetitions at 50% of each participant’s maximal inspiratory pressure (MIP); 3 sessions/week (Monday, Wednesday, Friday) for 12 weeks.',
          'timing': 'The paper states RMT sessions were conducted 1 hour before and 1 hour after wrestling practice. It does not clearly explain whether this means one session at either time or two daily bouts; do not multiply the 30 repetitions without clarification.',
          'concurrent_training': 'Both groups continued wrestling training 5 days/week.',
          'outcomes': ['maximal inspiratory pressure (MIP)','peak inspiratory flow (PIF)','inspiratory volume','Yo-Yo Endurance Level 1 distance','estimated VO2max'],
          'reported_effects': 'Intervention group changes: MIP +9.57%, PIF +14.77%, inspiratory volume +10.46%, Yo-Yo distance +8.22%, estimated VO2max +4.93%.',
          'unreported': ['rest between repetitions','within-session set structure','RMT session duration','quantitative progression','progressive overload','device-independent alternative'],
          'limitations': 'Small male-only freestyle sample; no female or Greco-Roman data. The authors report no progressive overload across 12 weeks and acknowledge this may have made later training load insufficient. VO2max was estimated from Yo-Yo test rather than directly measured. The paper notes that formal randomization procedure was not implemented.',
          'applicability': 'Age eligibility 14–16 aligns with the older youth/cadet-age range but does not justify use for younger براعم. Keep as an optional specialist respiratory adjunct, not a default wrestling drill or a replacement for technical/physical training.',
          'source_locations': 'Participants and eligibility: §2.1; training device, 30 repetitions at 50% MIP and schedule: §2.4.1; outcomes: Table 1; limitations and lack of progression: §6.'
        }),
        'created_at': now,
        'updated_at': now,
      },
      {
        'source_id': 'doi:10.1177/17479541251346725',
        'title': 'Effects of core stabilization exercises on trunk muscle strength, upper extremity performance, and balance in female wrestlers: A randomized controlled trial',
        'authors': 'Merve Turgut, E. Atici, Gamze Aydın',
        'year': 2025,
        'journal': 'International Journal of Sports Science & Coaching',
        'doi': '10.1177/17479541251346725',
        'url': 'https://doi.org/10.1177/17479541251346725',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Consensus independently confirms the program-level schedule; exact exercise-level list and dose remain unavailable. No exercise-level prescription imported.',
        'metadata_json': jsonEncode({
          'population': '20 female wrestlers; mean age 17.5 ± 2.16 years',
          'groups': 'Core stabilization n=10; control n=10',
          'style': 'not reported in available abstract',
          'intervention': 'Progressive core stabilization in addition to regular wrestling training',
          'program_dose': '30 minutes/day, 3 days/week, 6 weeks, added to regular wrestling training (verified from Methods excerpt by independent Consensus review).',
          'exercise_dose': 'Exact exercise names, sets/reps, rest, and progression details are not yet verified; do not create exercise-specific dose records.',
          'outcomes': ['trunk flexion strength','medicine-ball throw','closed kinetic chain upper-extremity test','upper-extremity Y-balance','functional reach'],
          'limitations': 'Exact age range, style, training age, and full intervention protocol require full text; do not infer age-group assignment from mean ± SD.'
        }),
      },
      {
        'source_id': 'doi:10.1055/a-1128-7166',
        'title': 'Strength Training Induces Greater Increase in Handgrip Strength than Wrestling Training per se',
        'authors': 'Konstantina Karatrantou, Christina Katsoula, Nikolaos Tsiakaras, P. Ioakimidis, V. Gerodimos',
        'year': 2020,
        'journal': 'International Journal of Sports Medicine',
        'doi': '10.1055/a-1128-7166',
        'url': 'https://doi.org/10.1055/a-1128-7166',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Abstract reviewed; full text unavailable in current retrieval. Program-level frequency and duration are reported, but exercise-specific protocol is not.',
        'metadata_json': jsonEncode({
          'population': '72 young wrestlers: 36 children aged 8–10 and 36 adolescents aged 13–15',
          'sex': 'not specified in available abstract',
          'style': 'not specified in available abstract',
          'intervention': 'Specialized handgrip training added to wrestling training',
          'program_dose': '4 months; 2 sessions/week; more than 14 specialized sessions required for greater adaptation',
          'exercise_dose': 'Exact exercise names, sets, reps, intensity, and rest not available in abstract; do not populate exercise-dose records.',
          'limitations': 'Do not infer sex or wrestling style. Full-text extraction needed before any exercise mapping.'
        }),
      },
      {
        'source_id': 'doi:10.1519/JSC.0000000000005260',
        'title': 'Plyometric and Ballistic Training Have Similar Effects on Young Amateur Male Wrestlers’ Athletic Performance',
        'authors': 'A. Haghighi, Hamidreza Hosseinzadeh Shandiz, S. A. Hosseini-Kakhak, H. Shahrabadi, V. Coswig, P. Gentil',
        'year': 2025,
        'journal': 'Journal of Strength and Conditioning Research',
        'doi': '10.1519/JSC.0000000000005260',
        'url': 'https://doi.org/10.1519/JSC.0000000000005260',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Abstract reviewed; full text unavailable in current retrieval. Program-level dose only; no exercise-level numeric prescription imported.',
        'metadata_json': jsonEncode({
          'population': '20 amateur male wrestlers aged 16–18',
          'sex': 'male',
          'style': 'not specified in available abstract',
          'level': 'young amateur',
          'intervention': 'Resistance-plyometric versus resistance-ballistic training alongside wrestling training',
          'program_dose': '6 weeks; 3 sessions/week; preseason',
          'outcomes': ['bench press strength','leg press strength','bench press endurance','leg press endurance','T-test agility','3 kg medicine-ball throw','Sargent jump','flying mare','duck under','rear throw'],
          'exercise_dose': 'Exact exercise lists, sets, reps, resistance, rest, and progression require full text.'
        }),
      },
      {
        'source_id': 'doi:10.22161/jhed.7.4.7',
        'title': 'Selecting a Specialized Physical Assessment Test for Female Wrestlers Aged 14–15',
        'authors': 'Ta Dinh Duc',
        'year': 2025,
        'journal': 'Journal of Humanities and Education Development',
        'doi': '10.22161/jhed.7.4.7',
        'url': 'https://doi.org/10.22161/jhed.7.4.7',
        'source_type': 'female_youth_assessment_selection',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Assessment-selection study, not a training intervention; age labels in validation tables conflict with stated target ages.',
        'metadata_json': jsonEncode({
          'population': '40 female freestyle wrestlers; stated target age 14–15',
          'expert_panel': '31 lecturers and coaches; 28 candidate tests screened, 14 selected',
          'selected_tests': [
            '30 m high-start run (time, seconds)',
            '15 s reflex picking/lifting test (count; unit abbreviation not defined)',
            'Prone push-ups for 1 min (count)',
            'Standing long jump (cm)',
            'Bouncing with equal-weight partner for 30 s (count)',
            'Double pick-up with equal-weight partner for 30 s (count)',
            'Crawl in place for 1 min (count)',
            'Bouncing after 1 min / lie down after 1 min (inconsistent name; rounds)',
            'Continuous partner bouncing at maximum (count; duration not fixed)',
            'Continuous partner double pick-up at maximum (count; duration not fixed)',
            'Maximum rainbow rotation (revolutions)',
            'Forward bend (cm)',
            'Rainbow rotation forward-backward for 30 s (rounds)',
            'Rainbow height (cm)'
          ],
          'reported_validity_reliability': 'Overall reliability r=0.905–0.991; informativeness/validity r=0.805–0.899. Only first four tests have clearly attributable test-specific validity coefficients.',
          'age_discrepancy': 'Methods state ages 14–15 and n=40; validation tables label age 15 n=22 and age 16 n=18.',
          'protocol_limits': 'No complete standardized administration instructions or rest intervals; several movement terms and the abbreviation sl are undefined.',
          'training_dose': 'not applicable; assessment selection only'
        }),
      },
      {
        'source_id': 'doi:10.65149/eajss.2026.v6i5.a001',
        'title': 'Methodology for the development of general and special physical training in young wrestlers',
        'authors': 'Abdullayev Nurbek Iqbol Ugli',
        'year': 2026,
        'journal': 'Eurasian Journal of Sport Science',
        'doi': '10.65149/eajss.2026.v6i5.a001',
        'url': 'https://doi.org/10.65149/eajss.2026.v6i5.a001',
        'source_type': 'youth_wrestling_methodology_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Study describes 24 wrestlers aged 13–15 but does not report a reproducible intervention protocol or numerical general/special load ratio.',
        'metadata_json': jsonEncode({
          'population': '24 wrestlers aged 13–15',
          'sex': 'not reported',
          'wrestling_style': 'not specified',
          'training_stage': 'educational-training stage',
          'training_age': 'not reported',
          'study_design': 'Pedagogical experiment with experimental/control groups; allocation details not reported.',
          'intervention': 'An age-conscious exercise set and combinations are discussed, but sessions and exercise-specific intervention content are not reproducibly listed.',
          'intervention_dose': 'Not reported: duration, frequency, sets, reps, work/rest, intensity, progression, and phase distribution.',
          'assessment_battery': ['60 m dash','3×10 m shuttle run','1000 m run','pull-ups','push-ups','prone push-ups for 15 s','standing long jump','sit-ups','sit-and-reach','handgrip dynamometry','technical-tactical action tests','bridge and coordination tests','reaction-time and tapping tests'],
          'results_note': 'Some end-point group differences are reported (including 32 special technical-tactical actions and landing accuracy), but the intervention dose is absent.',
          'limitations': 'Do not infer the advertised optimal general/special load ratio; assessment tests are not training prescriptions.'
        }),
      },
      {
        'source_id': 'doi:10.65149/eajss.2025.v5i11.a001',
        'title': 'The importance of physical training in the training process for female wrestlers at the practice-training stage',
        'authors': 'Mekhribon Abdurakhmonova',
        'year': 2025,
        'journal': 'Eurasian Journal of Sport Science',
        'doi': '10.65149/eajss.2025.v5i11.a001',
        'url': 'https://doi.org/10.65149/eajss.2025.v5i11.a001',
        'source_type': 'female_youth_assessment_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. The reported results are initial group comparisons; no reproducible intervention protocol or training dose is described.',
        'metadata_json': jsonEncode({
          'population': '40 female Kurash wrestlers aged 12–14; control n=20, experimental n=20',
          'sport_style': 'Kurash; no freestyle/Greco-Roman classification is stated',
          'study_design': 'Pedagogical experiment is listed among methods, but results report group fitness comparisons at the beginning; no intervention content or allocation method is described.',
          'general_assessments': ['30 m sprint','100 m sprint','standing-to-lying transition 10 times','supine leg raise 10 times','standing long jump'],
          'special_assessments': ['over-shoulder throw with rubber band for 10 s','squats/standing while carrying equal-weight partner','rope climb','bridge transitions for 1 min','sweeping technique test'],
          'reported_results': 'All reported control/experimental comparisons are nonsignificant (P>0.05).',
          'protocol_discrepancy': 'Sweeping duration is 20 seconds in the special-test table but 20 minutes in abstract/narrative; unresolved.',
          'training_dose': 'not reported; no training sets, rest, frequency, intervention duration, or progression described',
          'limitations': 'Assessment tasks and test means must not be treated as training prescriptions.'
        }),
      },
    ];
    var inserted = 0;
    for (final source in sources) {
      final existing = await db.query(
        'exercise_evidence_sources',
        columns: ['source_id'],
        where: 'source_id = ?',
        whereArgs: [source['source_id']],
        limit: 1,
      );
      if (existing.isNotEmpty) continue;
      await db.insert('exercise_evidence_sources', {
        ...source,
        'created_at': now,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      inserted++;
    }
    return inserted;
  }

  /// Imports the directly reported grip-training schedule from Aydin & Baş
  /// (2023). Only Wrist Roller is linked to an existing exact catalog movement;
  /// other named exercises remain unlinked candidates pending duplicate review.
  Future<int> ensureAydinGripTrainingEvidenceRecords() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    const sourceId = 'doi:10.32706/tusbid.1301113';
    await db.insert('exercise_evidence_sources', {
      'source_id': sourceId,
      'title': 'The Effects of Specialized Grip Strength Training on Hand-Grip Performance of Male Wrestlers Aged 13-17',
      'authors': 'İ. Aydin, O. Baş',
      'year': 2023,
      'journal': 'Türkiye Spor Bilimleri Dergisi',
      'doi': '10.32706/tusbid.1301113',
      'url': 'https://doi.org/10.32706/tusbid.1301113',
      'source_type': 'peer_reviewed_intervention_study',
      'peer_reviewed': 1,
      'quality_assessment': 'Full text reviewed. Table 1 gives exercise-specific doses, but the Methods section conflicts with the table on set count; table-level values are retained with the discrepancy flagged.',
      'metadata_json': jsonEncode({
        'population': '40 male wrestlers aged 13–17; experimental n=20, control n=20',
        'training_age_years': '4–8; mean 6.03 ± 1.61',
        'style': 'not reported',
        'program': '8 weeks; 24 sessions; Monday/Wednesday/Friday; added to annual wrestling plan',
        'dose_discrepancy': 'Methods text describes five stations, five sets and 15 repetitions; Table 1 specifies four sets for listed exercises and 30-second holds for Pinch Grip and Support Grip. Preserve table-specific entries and flag conflict.',
        'unreported': ['intensity/load','rest','progression','exercise equipment/resistance specification','tempo','unilateral/bilateral method']
      }),
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    final exerciseRows = await db.query(
      'exercise_library',
      columns: ['id'],
      where: 'catalog_key = ?',
      whereArgs: ['WAC-EX-059'],
      limit: 1,
    );
    final wristRollerId = exerciseRows.isEmpty ? null : exerciseRows.single['id'] as int;
    const entries = <Map<String, Object?>>[
      {
        'evidence_key': 'aydin_2023:WAC-EX-059',
        'catalog_key': 'WAC-EX-059',
        'candidate_exercise_name': 'لف أسطوانة المعصم (Wrist Roller)',
        'sets': 4,
        'reps': '15',
        'execution_protocol': 'Table 1: Wrist Roller 4×15, scheduled Monday, Wednesday, and Friday; added to the regular annual wrestling training plan.',
        'source_page': 'PDF p. 3',
        'table_figure': 'Table 1',
        'exercise_id_link': true,
      },
      {
        'evidence_key': 'aydin_2023:candidate_crush_grip',
        'candidate_exercise_name': 'Crush Grip',
        'sets': 4,
        'reps': '15',
        'execution_protocol': 'Table 1: Crush Grip 4×15, scheduled Monday, Wednesday, and Friday. Exact tool and execution details are not described.',
        'source_page': 'PDF p. 3',
        'table_figure': 'Table 1',
        'exercise_id_link': false,
      },
      {
        'evidence_key': 'aydin_2023:candidate_pinch_grip',
        'candidate_exercise_name': 'Pinch Grip',
        'sets': 4,
        'reps': '30 sec hold',
        'execution_protocol': 'Table 1: Pinch Grip 4×30 seconds, scheduled Monday, Wednesday, and Friday. Exact tool and execution details are not described.',
        'source_page': 'PDF p. 3',
        'table_figure': 'Table 1',
        'exercise_id_link': false,
      },
      {
        'evidence_key': 'aydin_2023:candidate_support_grip',
        'candidate_exercise_name': 'Support Grip',
        'sets': 4,
        'reps': '30 sec hold',
        'execution_protocol': 'Table 1: Support Grip 4×30 seconds, scheduled Monday, Wednesday, and Friday. Exact tool and execution details are not described.',
        'source_page': 'PDF p. 3',
        'table_figure': 'Table 1',
        'exercise_id_link': false,
      },
      {
        'evidence_key': 'aydin_2023:candidate_towel_curl',
        'candidate_exercise_name': 'Towel Curl',
        'sets': 4,
        'reps': '15',
        'execution_protocol': 'Table 1: Towel Curl 4×15, scheduled Monday, Wednesday, and Friday. Exact tool, resistance, and execution details are not described.',
        'source_page': 'PDF p. 3',
        'table_figure': 'Table 1',
        'exercise_id_link': false,
      },
    ];

    var inserted = 0;
    await db.transaction((txn) async {
      for (final entry in entries) {
        final key = entry['evidence_key'] as String;
        final existing = await txn.query(
          'exercise_dose_evidence',
          columns: ['id'],
          where: 'evidence_key = ?',
          whereArgs: [key],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          // Repair only the known exact Wrist Roller link when an earlier
          // idempotent import staged it before the catalog row was available.
          // Never replace an existing link or alter reviewed/coach-approved rows.
          if (key == 'aydin_2023:WAC-EX-059' && wristRollerId != null) {
            await txn.update(
              'exercise_dose_evidence',
              {'exercise_id': wristRollerId, 'updated_at': now},
              where: 'evidence_key = ? AND exercise_id IS NULL',
              whereArgs: [key],
            );
          }
          continue;
        }
        final linked = entry['exercise_id_link'] == true;
        await txn.insert('exercise_dose_evidence', {
          'evidence_key': key,
          'exercise_id': linked ? wristRollerId : null,
          'candidate_exercise_name': entry['candidate_exercise_name'],
          'source_id': sourceId,
          'dose_class': 'direct_protocol',
          'age_group': 'غير محدد',
          'age_min': 13,
          'age_max': 17,
          'sex': 'ذكور',
          'wrestling_style': 'غير محدد',
          'training_level': 'غير محدد',
          'training_age_years_min': 4,
          'training_age_years_max': 8,
          'sample_size': 40,
          'sample_description': '40 male wrestlers aged 13–17; experimental n=20, control n=20; mean sport experience 6.03 ± 1.61 years, range 4–8 years. Style and competitive level not reported. The 13–17 age range is not assigned to one WAC age category because it may span categories.',
          'goal': 'Grip strength',
          'sets': entry['sets'],
          'reps': entry['reps'],
          'frequency_per_week': 3,
          'intervention_weeks': 8,
          'execution_protocol': entry['execution_protocol'],
          'source_page': entry['source_page'],
          'source_section': 'Intervention / specialized grip training',
          'table_figure': entry['table_figure'],
          'reported_fields_json': jsonEncode([
            'age_min','age_max','sex','sample_size','training_age_years_min',
            'training_age_years_max','sets','reps','frequency_per_week',
            'intervention_weeks','weekly_schedule'
          ]),
          'unreported_fields_json': jsonEncode([
            'wrestling_style','training_level','intensity_value','rest_between_reps_seconds',
            'rest_between_sets_seconds','progression_description','equipment',
            'resistance_load','tempo','unilateral_or_bilateral','session_duration_seconds'
          ]),
          'applicability_json': jsonEncode({
            'wac_age_group_mapping': 'غير محدد؛ age range 13–17 may span more than one WAC age category',
            'exact_source_age_range': '13–17 years',
            'sex_match': 'ذكور',
            'style_match': 'غير محدد',
            'training_age_match': '4–8 years; mean 6.03 ± 1.61',
            'coach_use': 'Pending scientific review and coach approval; do not infer missing load/rest/progression.'
          }),
          'limitations': 'Table 1 exercise-specific prescription conflicts with Methods text: Methods describes five stations, five sets and 15 repetitions, while Table 1 lists four sets and includes 30-second holds for Pinch/Support Grip. Preserve Table 1 values for each named entry and flag the discrepancy. Exact style, equipment, intensity, rest, and progression are not reported.',
          'safety_constraints': 'Grip resistance and duration require coach supervision and age-appropriate equipment; monitor hand/wrist discomfort. Do not infer maximal grip loading.',
          'review_status': 'pending_scientific_review',
          'coach_approval_status': 'pending_coach_review',
          'created_at': now,
          'updated_at': now,
        });
        inserted++;
      }
    });

    // Ayd23 spans ages 13–17; do not force the whole sample into one
    // local age category. Repair only records still awaiting both reviews.
    await db.update(
      'exercise_dose_evidence',
      {
        'age_group': 'غير محدد',
        'applicability_json': jsonEncode({
          'wac_age_group_mapping':
              'غير محدد؛ age range 13–17 may span more than one WAC age category',
          'exact_source_age_range': '13–17 years',
          'sex_match': 'ذكور',
          'style_match': 'غير محدد',
          'training_age_match': '4–8 years; mean 6.03 ± 1.61',
          'coach_use':
              'Pending scientific review and coach approval; do not infer missing load/rest/progression.'
        }),
        'updated_at': now,
      },
      where: "source_id = ? AND review_status = 'pending_scientific_review' AND coach_approval_status = 'pending_coach_review'",
      whereArgs: [sourceId],
    );

    // Resolve the exact catalog link after all idempotent inserts as well.
    // This covers databases where the dose row existed before the catalog row.
    final finalWristRollerRows = await db.query(
      'exercise_library',
      columns: ['id'],
      where: 'catalog_key = ?',
      whereArgs: ['WAC-EX-059'],
      limit: 1,
    );
    if (finalWristRollerRows.isNotEmpty) {
      await db.update(
        'exercise_dose_evidence',
        {
          'exercise_id': finalWristRollerRows.single['id'],
          'updated_at': now,
        },
        where: 'evidence_key = ? AND exercise_id IS NULL',
        whereArgs: ['aydin_2023:WAC-EX-059'],
      );
    }
    return inserted;
  }


  /// Adds full-text extracted evidence for youth wrestling core and
  /// speed-strength interventions. Only exact catalog matches are linked;
  /// program-level and unnamed exercise protocols remain source metadata.
  /// Imports are additive and idempotent; no coach-entered values are changed.
  Future<int> ensureAdditionalFullTextWrestlingEvidence() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final sources = <Map<String, Object?>>[
      {
        'source_id': 'doi:10.26466/OPUS.856167',
        'title': 'Serbest Stil Güreşçilerde 8 Haftalık Core Egzersizlerinin Maksimal Kuvvet, Dikey Sıçrama Ve Esneklik Üzerine Olan Etkisinin İncelenmesi',
        'authors': 'E. Tural, S. Kahya, A. Tiryaki, M. Çebi, Levent Ceylan',
        'year': 2021,
        'journal': 'OPUS',
        'doi': '10.26466/OPUS.856167',
        'url': 'https://doi.org/10.26466/OPUS.856167',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Program-level table reports an 8-week plank-variation core schedule, but the 12 individual exercises are unnamed and table notation is not fully explained; no exercise-level rows are imported.',
        'metadata_json': jsonEncode({
          'population': '20 male freestyle wrestlers aged 15–17; experimental n=10, control n=10',
          'training_age': 'Mean 4.05 ± 1.538 years (overall sample)',
          'intervention': 'Plank-based core program after regular wrestling training; 12 core exercises/variations for anterior, lateral and posterior trunk muscles; fixed/static style.',
          'program_dose': '8 weeks; Monday/Wednesday/Friday (3 days/week). Table 1: weeks 1–4: 1 set × 2 repetitions, duration 2 × 30 s, rest 2 × 45 s; weeks 5–6: 1 set × 2 repetitions, duration 2 × 45 s, rest 2 × 60 s; weeks 7–8: 2 sets × 2 repetitions, duration 2 × 45 s, rest 2 × 60 s.',
          'dose_interpretation_limit': 'The table does not explain whether repetitions, holds and rest apply to each exercise or to a larger sequence. The 12 exercises are not named. The eight-stage plank assessment is a test, not the intervention exercise list.',
          'unreported': ['individual exercise names','exercise-by-exercise dose allocation','intensity/RPE','session duration','warm-up/cool-down','attendance/adherence'],
          'source_location': 'Methods: Data Collection and 8-Week Core Exercise Program, PDF pp. 6–7 (printed pp. 4568–4569); Table 1, PDF p. 7.',
          'limitations': 'Do not attach the program-level table to WAC-EX-019 or WAC-EX-020 because the 12 variations are unnamed and the notation is ambiguous.'
        }),
      },
      {
        'source_id': 'doi:10.56580/geomedi65',
        'title': 'The methodology of developing speed and strength abilities in boys aged 10-12 who are engaged in Greco-Roman wrestling',
        'authors': 'Edisher Machaidze, S. Novakovskiy, S. Kondratovich, N. Kucher',
        'year': 2025,
        'journal': 'Modern Issues of Medicine and Management',
        'doi': '10.56580/geomedi65',
        'url': 'https://doi.org/10.56580/geomedi65',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Intervention methods and some program-level set/rest data are reported, but most exact exercise prescriptions are incomplete and cannot be assigned to individual catalog entries.',
        'metadata_json': jsonEncode({
          'population': '30 boys aged 10–12 in Greco-Roman wrestling; experimental n=15, control n=15; third/fourth year of initial training groups.',
          'intervention': 'Author-developed 8-week speed-strength program; experimental and control groups trained 5 times/week.',
          'program_dose': 'Short-duration tension method: push-ups, pull-ups and partner squats with a partner of approximately equal body mass; sets with progressively increasing repetitions; 3–5 min rest between sets. Repeated-effort method: twice/week at end of main session, 2–3 sets per exercise. Circuit training: twice/week, 4–5 circuits. Game-based activities in concluding part of each session.',
          'additional_content': 'Medicine balls and shot puts, and activities overcoming own or partner body weight; exact exercise names and doses not specified.',
          'unreported': ['starting/ending repetition counts','number of sets for short-duration tension method','exercise allocation to repeated-effort/circuit methods','circuit work/rest and duration','load/intensity','session duration','week-by-week quantitative progression'],
          'source_location': 'Materials and Methods, PDF pp. 2–3; assessment Table 1, PDF p. 4.',
          'assessment_separation': 'Standing long jump, standing high jump, triple jump, pull-ups 20 s, push-ups 20 s and sit-ups 20 s are assessment tests; they are not training prescriptions. Pull-ups and push-ups are also named in the intervention but their test timing must not be imported as workout dose.',
          'limitations': 'Do not transfer program-level methods or set/rest values to an individual catalog exercise without an explicit exercise-method assignment in the source.'
        }),
      },
      {
        'source_id': 'doi:10.37547/ijp/volume06issue04-98',
        'title': 'Development of Speed-Strength Qualities in Freestyle Wrestlers Aged 14-16 Based on Experimental Training Methods',
        'authors': 'Gaipov Elyorbek Sadullaevich',
        'year': 2026,
        'journal': 'International Journal of Pedagogics',
        'doi': '10.37547/ijp/volume06issue04-98',
        'url': 'https://doi.org/10.37547/ijp/volume06issue04-98',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Table 1 gives a phased 8-week intervention menu and selected exercise doses; rest and quantitative intensity are not reported. Journal quality/quartile was not independently rated.',
        'metadata_json': jsonEncode({
          'population': '24 male freestyle wrestlers aged 14–16; experimental n=12, control n=12; 3–4 years training experience.',
          'intervention': '8-week speed-strength program; Monday/Wednesday/Friday (3 sessions/week). Table 1 describes a 40–50 min main exercise block; it is unclear whether this equals the full session duration.',
          'phase_outline': {
            'weeks_1_2': ['squat jumps 3×8','standing long jumps 3×6','10 m sprint from push-up start 4 reps','bounding 3×15 m','lateral jumps 3×12','fast jump rope 3×1 min','depth jumps from 30 cm 3×6','medicine-ball chest throws 3×8','core circuit 2 rounds'],
            'weeks_3_4': ['hurdle hops 4×6','resisted sprint starts 4×10 m','jump squats 3×8','box jumps 3×5','medicine-ball overhead throws 3×6','zigzag runs 4 reps','depth jumps from 40 cm 4×5','resisted sprints 4×10 m','core circuit 2 rounds'],
            'weeks_5_6': ['reactive bounding 4×10 m','weighted jump squats 3×6','sprint relays 3 reps','step jumps 3×6','side medicine-ball throws 3×8','ladder drills 3×20 s','depth jumps from 50 cm 3×5','band-resisted sprints 4×10 m','core work 2 rounds'],
            'weeks_7_8': ['complex box+depth jumps 3×3','light sled push 3×15 m','sprint finish drills 4×10 m','vertical jumps 4×6','overhead medicine-ball throws 3×5','jumping lunges 3×10','test simulations 2×8','plyometric combination sets 2×4','light sparring and recovery 1×10 min']
          },
          'unreported': ['rest between repetitions/sets/exercises','quantitative intensity','external load for weighted jumps','resistance level for resisted sprints','individualized loading rules','separate warm-up/cool-down duration'],
          'source_location': 'Table 1, PDF p. 2; Methods and Results, PDF pp. 1–3.',
          'assessment_separation': 'Standing long jump, vertical jump and 10 m sprint are also pre/post assessment tests; their test use does not add a separate training dose.',
          'limitations': 'Exact source population is male freestyle wrestlers aged 14–16. Do not generalize to younger age groups, female wrestlers or Greco-Roman without separate evidence. Do not treat the 40–50 min main block as confirmed full session duration.'
        }),
      },
    ];

    const records = <Map<String, Object?>>[
      {
        'evidence_key': 'sadullaevich_2026:WAC-EX-027:squat-jumps',
        'catalog_key': 'WAC-EX-027',
        'candidate_exercise_name': 'قفزة قرفصاء',
        'sets': 3, 'reps': '8',
        'execution_protocol': 'Table 1, weeks 1–2: squat jumps 3×8, Monday session.',
        'source_page': 'PDF p. 2', 'table_figure': 'Table 1',
      },
      {
        'evidence_key': 'sadullaevich_2026:WAC-EX-028:standing-long-jump',
        'catalog_key': 'WAC-EX-028',
        'candidate_exercise_name': 'وثب طويل من الثبات',
        'sets': 3, 'reps': '6',
        'execution_protocol': 'Table 1, weeks 1–2: standing long jumps 3×6, Monday session.',
        'source_page': 'PDF p. 2', 'table_figure': 'Table 1',
      },
      {
        'evidence_key': 'sadullaevich_2026:WAC-EX-030:jump-rope',
        'catalog_key': 'WAC-EX-030',
        'candidate_exercise_name': 'نط الحبل بإيقاع سريع',
        'sets': 3, 'work_seconds': 60,
        'execution_protocol': 'Table 1, weeks 1–2: fast-pace jump rope 3×1 minute, Wednesday session.',
        'source_page': 'PDF p. 2', 'table_figure': 'Table 1',
      },
      {
        'evidence_key': 'sadullaevich_2026:WAC-EX-024:chest-throw',
        'catalog_key': 'WAC-EX-024',
        'candidate_exercise_name': 'رمي كرة طبية أمامي من الصدر',
        'sets': 3, 'reps': '8',
        'execution_protocol': 'Table 1, weeks 1–2: medicine-ball chest throws 3×8, Friday session.',
        'source_page': 'PDF p. 2', 'table_figure': 'Table 1',
      },
      {
        'evidence_key': 'sadullaevich_2026:WAC-EX-026:overhead-throw',
        'catalog_key': 'WAC-EX-026',
        'candidate_exercise_name': 'رمي كرة طبية رأسي',
        'sets': 3, 'reps': '6 (weeks 3–4); 5 (weeks 7–8)',
        'execution_protocol': 'Table 1: medicine-ball overhead throws 3×6 in weeks 3–4 (Wednesday); overhead medicine-ball throws 3×5 in weeks 7–8 (Wednesday). Ball mass and throwing direction details are not quantified.',
        'source_page': 'PDF p. 2', 'table_figure': 'Table 1',
      },
      {
        'evidence_key': 'sadullaevich_2026:WAC-EX-051:side-throw',
        'catalog_key': 'WAC-EX-051',
        'candidate_exercise_name': 'رمي كرة طبية جانبي من الوقفة',
        'sets': 3, 'reps': '8',
        'execution_protocol': 'Table 1, weeks 5–6: side medicine-ball throws 3×8, Wednesday session.',
        'source_page': 'PDF p. 2', 'table_figure': 'Table 1',
      },
      {
        'evidence_key': 'sadullaevich_2026:WAC-EX-033:zigzag-run',
        'catalog_key': 'WAC-EX-033',
        'candidate_exercise_name': 'جري متعرج بين الأقماع',
        'reps': '4 runs',
        'execution_protocol': 'Table 1, weeks 3–4: zigzag runs, 4 repetitions (Wednesday session); no set count reported.',
        'source_page': 'PDF p. 2', 'table_figure': 'Table 1',
      },
      {
        'evidence_key': 'sadullaevich_2026:WAC-EX-080:sled-push',
        'catalog_key': 'WAC-EX-080',
        'candidate_exercise_name': 'دفع زلاجة خفيفة بوضع المصارعة',
        'sets': 3, 'reps': '15 m',
        'execution_protocol': 'Table 1, weeks 7–8: light sled push 3×15 m, Monday session.',
        'source_page': 'PDF p. 2', 'table_figure': 'Table 1',
      },
      {
        'evidence_key': 'sadullaevich_2026:candidate-depth-jumps',
        'candidate_exercise_name': 'Depth jumps / قفزات عمق ارتدادية (candidate; not linked)',
        'sets_protocol_text': 'Weeks 1–2: 3×6 from 30 cm; weeks 3–4: 4×5 from 40 cm; weeks 5–6: 3×5 from 50 cm.',
        'execution_protocol': 'Table 1 reports depth jumps at 30 cm (3×6), 40 cm (4×5), and 50 cm (3×5) across successive two-week blocks. Kept unlinked because WAC-EX-067 is a controlled low drop landing followed by a stop, not a confirmed rebound depth jump.',
        'source_page': 'PDF p. 2', 'table_figure': 'Table 1',
      },
    ];

    var inserted = 0;
    await db.transaction((txn) async {
      for (final source in sources) {
        await txn.insert('exercise_evidence_sources', {
          ...source, 'created_at': now, 'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        // The Machaidze source already exists from the abstract-level batch.
        // Merge the new full-text extraction into a nested metadata key so the
        // earlier record is enriched rather than replaced or duplicated.
        if (source['source_id'] == 'doi:10.56580/geomedi65') {
          final existingSource = await txn.query(
            'exercise_evidence_sources',
            columns: ['metadata_json'],
            where: 'source_id = ?',
            whereArgs: [source['source_id']],
            limit: 1,
          );
          if (existingSource.isNotEmpty) {
            final rawMetadata = existingSource.single['metadata_json']?.toString();
            final merged = rawMetadata == null || rawMetadata.isEmpty
                ? <String, dynamic>{}
                : Map<String, dynamic>.from(jsonDecode(rawMetadata) as Map);
            merged['full_text_review'] =
                jsonDecode(source['metadata_json'] as String);
            merged['full_text_review_status'] = 'full_text_reviewed';
            await txn.update(
              'exercise_evidence_sources',
              {
                'metadata_json': jsonEncode(merged),
                'quality_assessment': source['quality_assessment'],
                'updated_at': now,
              },
              where: 'source_id = ?',
              whereArgs: [source['source_id']],
            );
          }
        }
      }
      for (final record in records) {
        final key = record['evidence_key']!.toString();
        final existing = await txn.query(
          'exercise_dose_evidence', columns: ['id'],
          where: 'evidence_key = ?', whereArgs: [key], limit: 1,
        );
        if (existing.isNotEmpty) continue;
        int? exerciseId;
        final catalogKey = record['catalog_key']?.toString();
        if (catalogKey != null) {
          final matches = await txn.query(
            'exercise_library', columns: ['id'],
            where: 'catalog_key = ?', whereArgs: [catalogKey], limit: 1,
          );
          if (matches.isNotEmpty) exerciseId = matches.single['id'] as int;
        }
        await txn.insert('exercise_dose_evidence', {
          'evidence_key': key,
          'exercise_id': exerciseId,
          'candidate_exercise_name': record['candidate_exercise_name'],
          'source_id': 'doi:10.37547/ijp/volume06issue04-98',
          'dose_class': 'direct_protocol',
          'age_group': 'ناشئين',
          'age_min': 14, 'age_max': 16,
          'sex': 'ذكور', 'wrestling_style': 'حرة',
          'training_level': 'غير محدد',
          'training_age_years_min': 3, 'training_age_years_max': 4,
          'sample_size': 24,
          'sample_description': '24 male freestyle wrestlers aged 14–16; experimental n=12, control n=12; training experience 3–4 years.',
          'goal': 'Speed-strength / explosive power',
          'sets': record['sets'], 'reps': record['reps'],
          'work_seconds': record['work_seconds'],
          'frequency_per_week': 3, 'intervention_weeks': 8,
          'sets_protocol_text': record['sets_protocol_text'],
          'execution_protocol': record['execution_protocol'],
          'source_page': record['source_page'],
          'source_section': 'Intervention schedule',
          'table_figure': record['table_figure'],
          'reported_fields_json': jsonEncode([
            'age_min','age_max','sex','wrestling_style','training_age_years_min',
            'training_age_years_max','sample_size','frequency_per_week',
            'intervention_weeks','source_table_1'
          ]),
          'unreported_fields_json': jsonEncode([
            'rest_between_reps_seconds','rest_between_sets_seconds',
            'intensity_value','external_load','individualized_load',
            'full_session_duration_seconds','exercise_specific_progression_rule'
          ]),
          'applicability_json': jsonEncode({
            'wac_age_group_mapping': 'ناشئين',
            'exact_source_age_range': '14–16 years',
            'sex_match': 'ذكور',
            'style_match': 'حرة',
            'training_age_match': '3–4 years',
            'coach_use': 'Pending scientific review and coach approval; preserve phase-specific protocol text and do not infer rest or intensity.'
          }),
          'limitations': 'Exact protocol is reported in Table 1, but rest intervals and quantitative intensity are absent. The 40–50 min label refers to the main exercise block and is not confirmed as total session duration. Source population is male freestyle wrestlers aged 14–16 only.',
          'safety_constraints': 'Plyometric and medicine-ball work requires appropriate landing competency, suitable equipment/load, progressive supervision, and monitoring of pain or movement quality. No maximal loading should be inferred.',
          'review_status': 'pending_scientific_review',
          'coach_approval_status': 'pending_coach_review',
          'created_at': now, 'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        inserted++;
      }
    });

    // Idempotent second-pass linking: if a catalog row becomes available only
    // after the evidence insert, connect it now. Existing non-null links are
    // never changed, and candidate-only records remain unlinked.
    for (final record in records) {
      final catalogKey = record['catalog_key']?.toString();
      if (catalogKey == null || catalogKey.isEmpty) continue;
      final matches = await db.query(
        'exercise_library',
        columns: ['id'],
        where: 'catalog_key = ?',
        whereArgs: [catalogKey],
        limit: 1,
      );
      if (matches.isEmpty) continue;
      await db.update(
        'exercise_dose_evidence',
        {
          'exercise_id': matches.single['id'],
          'updated_at': now,
        },
        where: 'evidence_key = ? AND exercise_id IS NULL',
        whereArgs: [record['evidence_key']],
      );
    }
    return inserted;
  }


  /// Adds full-text strength, coordination, technical-skill and game-based
  /// wrestling sources. Only Flo23 has explicit exercise-level examples, but
  /// those movements do not exactly match existing catalog items; they remain
  /// unlinked candidates. Other studies stay source-only.
  Future<int> ensureFullTextStrengthAndSkillSources() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final sources = <Map<String, Object?>>[
      {
        'source_id': 'doi:10.29081/gsjesh.2023.24.2.03',
        'title': 'Using the Specific Means of Greco-Roman Wrestling to Increase the Level of Strength in Juniors (16-18 Years Old)',
        'authors': 'Vasilescu Florentin, Nicoleta Leonte, Corina Țifrea, N. Neagu, Ofelia Popescu',
        'year': 2023,
        'journal': 'GYMNASIUM',
        'doi': '10.29081/gsjesh.2023.24.2.03',
        'url': 'https://doi.org/10.29081/gsjesh.2023.24.2.03',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Seven example exercise protocols are stated, but sample-size, sex and wrestling-style reporting contain caveats; exact catalog movement matches were not established, so records remain unlinked.',
        'metadata_json': jsonEncode({
          'population': 'English abstract/Methods report 18 cadet wrestlers aged 16–18, experimental n=9 and control n=9; several weight categories; Cadet Wrestling Section, Bucharest.',
          'sample_discrepancy': 'Romanian-language section later reports 16 participants (8/group), conflicting with English abstract/Methods and participant tables. Preserve both counts.',
          'sex': 'Not explicitly reported.',
          'wrestling_style': 'Not explicitly specified for the experimental cohort; Greco-Roman appears in title/context only.',
          'training_age': 'Not reported.',
          'program_schedule': '3 sessions/week; 40 minutes/session; intervention dates 5 April 2021–6 April 2022 across preparatory and competitive periods. The exact intervention week count and session-by-session exercise allocation are not given.',
          'exercise_examples': [
            'Barbell deadlift 4×10, 1 min rest between sets; upright hold 1–2 s; load not reported.',
            'Bent-over barbell row 4×10, 1 min rest; raised-position hold 2 s; load not reported.',
            'Kettlebell swing 4×12, 1 min rest; kettlebell mass not reported.',
            'Barbell squat 4×8, 1 min rest; thighs parallel; 1 s hold; load not reported.',
            'Parallel-bar push-ups 4×10, 1 min rest; added load not specified.',
            'Push-ups between benches 4×12, 1 min rest; explosive return; weight on feet mentioned but not quantified.',
            'Fitness-ball plank 1 min hold; sets/repetitions/rest not reported.'
          ],
          'unreported': ['sex','exact wrestling style of sample','training age','exact intervention duration in weeks','load/intensity/RPE','progression schedule','session allocation of each exercise'],
          'assessment_separation': 'Partner squat, partner deadlift, partner swing, partner carry, sit-up and 5 kg medicine-ball tests are assessments, not training exercises or exercise doses.',
          'source_location': 'Procedure and exercise examples, PDF pp. 5–8 (printed pp. 35–38); assessment tests, PDF pp. 9–11 (printed pp. 39–41).',
          'limitations': 'The study title/context names Greco-Roman but participant-level style is not explicitly confirmed. Do not map barbell movements or unstable-surface plank to similar but different WAC catalog movements.'
        }),
      },
      {
        'source_id': 'doi:10.33607/BJSHS.V3I70.484',
        'title': 'The Influence of Coordination Training on the Index Level of Coordination Motor Abilities in Greco-Roman Wrestlers Aged 13–14',
        'authors': 'D. Gierczuk, J. Sadowski',
        'year': 2018,
        'journal': 'Baltic Journal of Sport and Health Sciences',
        'doi': '10.33607/BJSHS.V3I70.484',
        'url': 'https://doi.org/10.33607/BJSHS.V3I70.484',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Program-level coordination volume and complexity progression are reported; individual drill names, sets and repetitions are not.',
        'metadata_json': jsonEncode({
          'population': '32 boys, Greco-Roman wrestlers aged 13–14 (mean 13.6 ± 0.51); experimental n=16, control n=16.',
          'training_age': 'Mean 1.5 years; training volume approximately 6 hours/week.',
          'intervention': 'Six-month pedagogical experiment; 84 sessions, reported as 3 sessions/week; equal total training-work volume between groups.',
          'weekly_rotation': ['Session 1: balance and rhythmization','Session 2: reaction speed and time-space orientation','Session 3: kinesthetic differentiation, motor adjustment and movement combining'],
          'additional_weekly_work': 'Special coordination circuit plus wrestling coordination games/plays once/week. Circuit described as seven stages, six stations per stage, and 12 minutes per ability. Wrestling games/plays lasted 30–45 minutes.',
          'cumulative_volume': '180 minutes per examined coordination ability across the full six-month experiment. The paper does not clarify whether this includes or is additional to the circuit and games.',
          'progression': 'First three months: exercise complexity 1–2 on a five-point scale; final three months: complexity 3–5.',
          'unreported': ['drill-by-drill exercise names','sets','repetitions','rest intervals','quantified intensity','station-to-ability mapping','whether 180 min includes the circuit/games'],
          'maturation': 'Body mass, height and slenderness indices were compared; pubertal stage itself was not measured.',
          'assessment_separation': 'Table 1 contains 14 coordination test indices; these are assessments, not the intervention drill list.',
          'source_location': 'Methods, PDF p. 2 (printed p. 28); assessment Table 1, PDF p. 3.',
          'limitations': 'Do not create exercise-level dose rows or infer drill names from the assessment battery.'
        }),
      },
      {
        'source_id': 'doi:10.24195/olympicus/2025-3.2',
        'title': 'Силова підготовка спортсменів із греко-римської боротьби на етапі попередньої базової підготовки',
        'authors': 'O. Adamenko, Володимир Олександрович Косенчук',
        'year': 2025,
        'journal': 'Olympicus',
        'doi': '10.24195/olympicus/2025-3.2',
        'url': 'https://doi.org/10.24195/olympicus/2025-3.2',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Greco-Roman population and program-level session schedule are reported, but no named intervention exercises or total program duration are provided.',
        'metadata_json': jsonEncode({
          'population': '20 Greco-Roman wrestlers aged 14–16; experimental n=10 and control n=10; all reported as II sports rank.',
          'sex': 'Not reported.',
          'training_age': 'Not reported.',
          'program_schedule': 'Two academic hours per session, 3 times/week. Total intervention duration in weeks/months is not stated.',
          'methodology_groups': ['external resistance','overcoming body weight or partner mass','complex exercises','strength games','alternating muscular tension and relaxation'],
          'equipment': ['kettlebells','barbells','medicine balls','partner','wrestling dummy','rope','gymnastic rings'],
          'methods': ['circuit','combined','short-duration efforts','training to failure','variable and analytical influence'],
          'unreported': ['named training exercises','sets','repetitions','external loads','rest','exercise order','total program duration','progression'],
          'assessment_separation': 'Push-ups, pull-ups, standing long jump, dummy throws for 20 s and medicine-ball throws are pre/post assessments, not intervention exercise doses.',
          'source_location': 'Methods, PDF p. 3 (printed p. 12); background discussion, PDF p. 2 (printed p. 11); outcome Table 1, PDF p. 3.',
          'limitations': 'The discussion of wrestling opponents of increasing strength/weight every 1–3 minutes is background theory, not the tested program prescription.'
        }),
      },
      {
        'source_id': 'doi:10.52188/ijpess.v5i4.1473',
        'title': 'Effects of Eye-Tracking Learning on Ground Pinning and Throw Defense Skills in Novice Greco-Roman Wrestlers',
        'authors': 'Monaf Ibrahim Hassan',
        'year': 2025,
        'journal': 'Indonesian Journal of Physical Education and Sport Science',
        'doi': '10.52188/ijpess.v5i4.1473',
        'url': 'https://doi.org/10.52188/ijpess.v5i4.1473',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Overall schedule and staged progression are reported; additional eye-tracking dose is not separately quantified.',
        'metadata_json': jsonEncode({
          'population': '32 male novice Greco-Roman wrestlers aged 12–14; experimental n=16, control n=16.',
          'program_schedule': 'Both groups: 8 weeks, 3 sessions/week, 90 minutes/session (24 sessions). Experimental group integrated eye-tracking work into conventional wrestling; control group received conventional training.',
          'progression': {
            'weeks_1_2': 'Eye-tracking warm-ups, simple gaze-following drills, basic ground-pinning and throw-defense practice.',
            'weeks_3_4': 'Eye-tracking combined with ground-pinning drills, throw-defense maneuvers and reaction-time exercises.',
            'weeks_5_6': 'Complex sparring/live wrestling emphasizing anticipation and focused gaze; feedback on eye-tracking attention.',
            'weeks_7_8': 'Full wrestling simulations, throw-defense drills, gaze tracking and ground-control reinforcement.'
          },
          'equipment': 'Tobii Pro Glasses 3 portable eye-tracking glasses.',
          'additional_eye_tracking_dose': 'Not separately quantified within the 90-minute sessions. A 10–15 minute recommendation appears in coaching implications, not as the delivered experimental dose.',
          'unreported': ['minutes per eye-tracking task','repetitions per drill','specific visual stimuli and gaze targets','feedback frequency and format','rest intervals','quantified intensity'],
          'assessment_separation': 'Ground pinning and throw-defense 30-second tasks are pre/post assessment protocols, not the intervention dose.',
          'source_location': 'Methods—Procedures, printed p. 448 (PDF p. 4); Table 2, printed pp. 448–449 (PDF pp. 4–5); coaching implications, printed p. 452 (PDF p. 8).',
          'limitations': 'Do not import the coaching recommendation of 10–15 min/session as the study intervention dose.'
        }),
      },
      {
        'source_id': 'doi:10.15314/tsed.1743497',
        'title': 'An Investigation of Motor Development in 10-12 Year Old Children New to Wrestling: A Controlled Intervention Study',
        'authors': 'M. Karavelioğlu, Serkan Aydın, Gökhan Hadi',
        'year': 2026,
        'journal': 'Turkish Journal of Sport and Exercise',
        'doi': '10.15314/tsed.1743497',
        'url': 'https://doi.org/10.15314/tsed.1743497',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Game-based program structure and overall schedule are reported; individual game rules, repetitions and work/rest are not.',
        'metadata_json': jsonEncode({
          'population': '42 boys aged 10–12, described as new to wrestling; experimental n=21 and control n=21. Control group did not participate in systematic training.',
          'program_schedule': '8 weeks; Monday/Wednesday/Friday (3 days/week); approximately 60 min/session.',
          'session_structure': 'Warm-up 10–15 min; basic wrestling techniques and motor skills 35–40 min; cool-down/stretching 5–10 min.',
          'activities': ['low-intensity running','jump rope','movement games','group competitions','capture the flag','fishing net','dynamic stretching','skipping','lunges','arm swings','posture, balance and positioning','agility ladder','slalom runs','cone direction changes','double diving','waist wrap','counterbalance','pull-push','wrestling games','push-ups','planks','sit-ups','breathing-regulation games','static stretching'],
          'progression': 'Training intensity is said to increase gradually over the eight weeks, but no week-by-week or quantitative progression is supplied.',
          'unreported': ['sets','repetitions','rest intervals','game rules/constraints','quantitative intensity','formal feedback protocol','prior-experience range'],
          'source_location': 'Methods—Participants and Applied Game Based Wrestling Training Program, PDF p. 3 (journal p. 341); group characteristics Table 2, PDF p. 5.',
          'limitations': 'Do not infer specific game constraints or drill doses from the general activity list.'
        }),
      },
      {
        'source_id': 'doi:10.18662/rrem/15.4/796',
        'title': 'Optimising the Competitive Performance of Junior Greco-Roman Wrestlers by Consolidating and Improving Their Takedown Techniques',
        'authors': 'F. Vasilescu, Nicoleta Leonte, Ofelia Popescu',
        'year': 2023,
        'journal': 'Revista Romaneasca pentru Educatie Multidimensionala',
        'doi': '10.18662/rrem/15.4/796',
        'url': 'https://doi.org/10.18662/rrem/15.4/796',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Skill-learning and video-analysis methods are described, but the session schedule is ambiguous and no reproducible exercise dose is provided.',
        'metadata_json': jsonEncode({
          'population': '18 advanced junior Greco-Roman wrestlers aged 15–17; experimental n=9 and control n=9; national championship competitors.',
          'sex': 'Not reported.',
          'training_age': 'Not reported.',
          'intervention': 'Experimental group received video-analysis lessons and specific means designed from biomechanical analysis; six instructional sessions described as occurring at an interval of two weekly cycles (wording ambiguous).',
          'research_dates': '19 February–9 September 2022; not established as the exact intervention duration.',
          'technical_actions': ['direct waist lock','waist lock and arm wrap','waist lock and lift-off','waist lock, lift-off and balancing','arm push takedown','headlock/arm-lock variants','inverted headlock/arm lock/hand clench','arm/body lock','cross-grip/hand-clench','body-lock/arm-lock'],
          'practice_design': ['frequent partner changes','changing starting positions','progressively increasing partner opposition','practice rapid execution after obtaining grip','practice at different moments and under fatigue','select individual effective technical variants','simple-to-complex progression','whole/part practice based on complexity','demonstrations and explanations'],
          'video_themes': ['technical/biomechanical analysis','off-balance actions','defense/counterattack combinations','force interaction','centre-of-mass position/displacement','error correction','competition-fight analysis'],
          'unreported': ['clear weekly frequency','session duration','sets','repetitions','work/rest','total intervention duration','formal feedback frequency'],
          'assessment_separation': 'Initial/final friendly-competition technical-action counts are outcome measures, not prescribed drill repetitions.',
          'source_location': 'Participants and Procedure, PDF pp. 5–9 (printed pp. 328–332); competition outcome Tables 3–4, PDF pp. 9–10.',
          'limitations': 'Do not treat the research date range as the intervention duration; do not infer sex or training age.'
        }),
      },
      {
        'source_id': 'doi:10.31185/wjoss.536',
        'title': 'تأثير تمرينات في تطوير بعض القدرات الحركية ومستوى أداء حركات السقوط على الرجلين لناشئي المصارعة الحرة',
        'authors': 'بشار بنوان حسن الزاملي',
        'year': 2024,
        'journal': 'مجلة واسط للعلوم الرياضية',
        'doi': '10.31185/wjoss.536',
        'url': 'https://doi.org/10.31185/wjoss.536',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed in Arabic. Intervention exercises and training schedule are not reproducibly listed; test protocols and sample inconsistencies are preserved.',
        'metadata_json': jsonEncode({
          'population': '14 junior wrestlers total; 10 experimental and 4 exploratory participants; stated age 15–17.',
          'sex': 'Not explicitly reported.',
          'wrestling_style': 'Freestyle.',
          'training_age': 'Mean 2.591 years; median 2.500; SD 0.539; individual range not reported.',
          'intervention': 'The paper says exercises were prepared for the experimental group to develop motor abilities and leg-takedown performance, but does not publish the exercise list or reproducible training schedule.',
          'program_dose': 'Not reported: weekly frequency, session duration, total duration, sets, reps, work/rest, intensity and progression.',
          'test_protocols': ['snatch skill three repetitions at maximal speed','arch test horizontal/vertical flexibility','standing long jump','half-squat with weights for 1 min at 50% 1RM (assessment only)','outside leg-takedown time, one attempt','front leg takedown','takedown then side throw','takedown and lift then backward throw'],
          'reporting_discrepancies': ['4 exploratory participants in abstract/sample description vs 10 students outside the research sample in exploratory-trial section','pretest date 3 March 2024 vs motor ability measurement period 1–14 May 2023','post-test date not reported','agility named as a target but no clear separate agility test in results'],
          'source_location': 'Sample and age, PDF pp. 1 and 5 (printed pp. 430, 434); test protocols, PDF pp. 6–9 (printed pp. 435–438); discussion, PDF p. 15 (printed p. 444); result Tables 1–4, PDF pp. 5 and 13–14.',
          'limitations': 'The 50% 1RM one-minute half-squat is an assessment protocol, not a training prescription. Do not infer exercise-level dose.'
        }),
      },
    ];

    const doseRecords = <Map<String, Object?>>[
      {
        'evidence_key': 'vasilescu_2023_strength_candidate:barbell-deadlift',
        'candidate_exercise_name': 'Barbell deadlift',
        'sets': 4, 'reps': '10',
        'rest_between_sets_seconds': 60,
        'execution_protocol': 'Full text exercise example: barbell deadlift 4×10; 1-minute rest between sets; hold upright position for 1–2 seconds. Barbell load is not specified.',
        'source_page': 'PDF pp. 6–8', 'source_section': 'Procedure / specific exercise means',
      },
      {
        'evidence_key': 'vasilescu_2023_strength_candidate:bent-over-row',
        'candidate_exercise_name': 'Bent-over barbell row',
        'sets': 4, 'reps': '10',
        'rest_between_sets_seconds': 60,
        'execution_protocol': 'Full text exercise example: bent-over barbell row 4×10; 1-minute rest between sets; hold raised position for 2 seconds. Barbell load is not specified.',
        'source_page': 'PDF pp. 6–8', 'source_section': 'Procedure / specific exercise means',
      },
      {
        'evidence_key': 'vasilescu_2023_strength_candidate:kettlebell-swing',
        'candidate_exercise_name': 'Kettlebell swing',
        'sets': 4, 'reps': '12',
        'rest_between_sets_seconds': 60,
        'execution_protocol': 'Full text exercise example: kettlebell swing 4×12; 1-minute rest between sets; swing between legs and raise above head. Kettlebell mass is not specified.',
        'source_page': 'PDF pp. 6–8', 'source_section': 'Procedure / specific exercise means',
      },
      {
        'evidence_key': 'vasilescu_2023_strength_candidate:barbell-squat',
        'candidate_exercise_name': 'Barbell squat',
        'sets': 4, 'reps': '8',
        'rest_between_sets_seconds': 60,
        'execution_protocol': 'Full text exercise example: barbell squat 4×8; 1-minute rest between sets; descend until thighs are parallel and hold for 1 second. Barbell load is not specified.',
        'source_page': 'PDF pp. 6–8', 'source_section': 'Procedure / specific exercise means',
      },
      {
        'evidence_key': 'vasilescu_2023_strength_candidate:parallel-bar-push-up',
        'candidate_exercise_name': 'Parallel-bar push-ups',
        'sets': 4, 'reps': '10',
        'rest_between_sets_seconds': 60,
        'execution_protocol': 'Full text exercise example: parallel-bar push-ups 4×10; 1-minute rest between sets; added load not specified.',
        'source_page': 'PDF pp. 6–8', 'source_section': 'Procedure / specific exercise means',
      },
      {
        'evidence_key': 'vasilescu_2023_strength_candidate:bench-push-up',
        'candidate_exercise_name': 'Push-ups between benches',
        'sets': 4, 'reps': '12',
        'rest_between_sets_seconds': 60,
        'execution_protocol': 'Full text exercise example: push-ups between benches 4×12; 1-minute rest between sets; explosive return. Text mentions a weight on the feet but does not report its mass.',
        'source_page': 'PDF pp. 6–8', 'source_section': 'Procedure / specific exercise means',
      },
      {
        'evidence_key': 'vasilescu_2023_strength_candidate:fitness-ball-plank',
        'candidate_exercise_name': 'Plank on fitness ball',
        'work_seconds': 60,
        'execution_protocol': 'Full text exercise example: plank on a fitness ball for a 1-minute hold. Sets, repetitions, rest and added resistance are not reported.',
        'source_page': 'PDF pp. 6–8', 'source_section': 'Procedure / specific exercise means',
      },
    ];

    var inserted = 0;
    await db.transaction((txn) async {
      for (final source in sources) {
        await txn.insert('exercise_evidence_sources', {
          ...source, 'created_at': now, 'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      for (final record in doseRecords) {
        final key = record['evidence_key']!.toString();
        final exists = await txn.query(
          'exercise_dose_evidence', columns: ['id'],
          where: 'evidence_key = ?', whereArgs: [key], limit: 1,
        );
        if (exists.isNotEmpty) continue;
        await txn.insert('exercise_dose_evidence', {
          'evidence_key': key,
          'exercise_id': null,
          'candidate_exercise_name': record['candidate_exercise_name'],
          'source_id': 'doi:10.29081/gsjesh.2023.24.2.03',
          'dose_class': 'direct_protocol',
          'age_group': 'غير محدد',
          'age_min': 16, 'age_max': 18,
          'sex': 'غير محدد', 'wrestling_style': 'غير محدد',
          'training_level': 'غير محدد',
          'sample_size': 18,
          'sample_description': 'English abstract/Methods and tables report 18 cadet wrestlers aged 16–18 (9/group); Romanian text reports 16 (8/group). Sex, participant-level style and training age are not reported.',
          'goal': 'Strength development',
          'sets': record['sets'], 'reps': record['reps'],
          'work_seconds': record['work_seconds'],
          'rest_between_sets_seconds': record['rest_between_sets_seconds'],
          'frequency_per_week': 3,
          'session_duration_seconds': 2400,
          'execution_protocol': record['execution_protocol'],
          'source_page': record['source_page'],
          'source_section': record['source_section'],
          'reported_fields_json': jsonEncode([
            'age_min','age_max','sample_size','frequency_per_week',
            'session_duration_seconds',
            if (record['sets'] != null) 'sets',
            if (record['reps'] != null) 'reps',
            if (record['rest_between_sets_seconds'] != null) 'rest_between_sets_seconds',
            if (record['work_seconds'] != null) 'work_seconds',
            'exercise_execution_note'
          ]),
          'unreported_fields_json': jsonEncode([
            'sex','wrestling_style','training_age_years_min',
            'training_age_years_max','intervention_weeks','intensity_value',
            'external_load','progression_description','exercise_allocation_by_session',
            if (record['sets'] == null) 'sets',
            if (record['reps'] == null) 'reps',
            if (record['rest_between_sets_seconds'] == null) 'rest_between_sets_seconds',
            if (record['work_seconds'] == null) 'work_seconds'
          ]),
          'applicability_json': jsonEncode({
            'wac_age_group_mapping': 'غير محدد; source interval 16–18 and app age-boundary fit not confirmed',
            'sex_match': 'غير محدد',
            'style_match': 'غير محدد at participant level',
            'coach_use': 'Unlinked candidate only; do not attach to similar but different catalog movements without identity review.'
          }),
          'limitations': 'The paper gives example exercises but no exact load/intensity or progression. Participant count conflicts (18 vs 16). Sex and participant-level wrestling style are not explicitly stated. The study title/context mentions Greco-Roman but does not establish each participant’s style. Do not force-link to similar WAC movements.',
          'safety_constraints': 'External resistance and unstable-surface plank require coach supervision and age-appropriate loading; no load should be inferred.',
          'review_status': 'pending_scientific_review',
          'coach_approval_status': 'pending_coach_review',
          'created_at': now, 'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        inserted++;
      }
    });
    return inserted;
  }

  /// Stores a bibliographic source independently from any exercise dose.
  /// Existing source metadata is updated only by an explicit source_id match.
  Future<void> saveExerciseEvidenceSource(Map<String, Object?> source) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final sourceId = source['source_id']?.toString();
    final title = source['title']?.toString();
    if (sourceId == null || sourceId.isEmpty || title == null || title.isEmpty) {
      throw ArgumentError('source_id and title are required');
    }
    await db.insert('exercise_evidence_sources', {
      ...source,
      'created_at': source['created_at'] ?? now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Adds one population-specific dose evidence record. Missing protocol fields
  /// must remain null and be listed in unreported_fields_json.
  Future<int> addExerciseDoseEvidence(Map<String, Object?> evidence) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final key = evidence['evidence_key']?.toString();
    final sourceId = evidence['source_id']?.toString();
    final doseClass = evidence['dose_class']?.toString();
    if (key == null || key.isEmpty || sourceId == null || sourceId.isEmpty) {
      throw ArgumentError('evidence_key and source_id are required');
    }
    const classes = {
      'direct_protocol',
      'scientifically_inferred',
      'experimental_proposed',
      'not_established',
    };
    if (!classes.contains(doseClass)) {
      throw ArgumentError('Unsupported dose_class');
    }
    if (doseClass == 'direct_protocol' &&
        (evidence['source_page'] == null ||
         evidence['reported_fields_json'] == null ||
         evidence['unreported_fields_json'] == null)) {
      throw ArgumentError('Direct protocols require source location and explicit reported/unreported fields');
    }
    return db.insert('exercise_dose_evidence', {
      ...evidence,
      'created_at': evidence['created_at'] ?? now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<List<Map<String, Object?>>> getExerciseDoseEvidence({
    int? exerciseId,
    String? ageGroup,
    double? sampleAgeMin,
    double? sampleAgeMax,
    bool sampleAgeUnspecified = false,
    String? sex,
    String? wrestlingStyle,
    String? trainingLevel,
    String? reviewStatus,
    bool unlinkedOnly = false,
  }) async {
    final clauses = <String>[];
    final args = <Object?>[];
    void addFilter(String column, Object? value) {
      if (value == null || value.toString().isEmpty) return;
      clauses.add('$column = ?');
      args.add(value);
    }
    addFilter('d.exercise_id', exerciseId);
    addFilter('d.age_group', ageGroup);
    if (sampleAgeUnspecified) {
      clauses.add('d.age_min IS NULL AND d.age_max IS NULL');
    } else if (sampleAgeMin != null && sampleAgeMax != null) {
      clauses.add('COALESCE(d.age_min, d.age_max) <= ? AND COALESCE(d.age_max, d.age_min) >= ?');
      args.add(sampleAgeMax);
      args.add(sampleAgeMin);
    }
    addFilter('d.sex', sex);
    addFilter('d.wrestling_style', wrestlingStyle);
    addFilter('d.training_level', trainingLevel);
    addFilter('d.review_status', reviewStatus);
    if (unlinkedOnly) clauses.add('d.exercise_id IS NULL');
    return (await database).rawQuery('''
      SELECT d.*, s.title AS source_title, s.authors AS source_authors,
             s.year AS source_year, s.doi AS source_doi, s.url AS source_url
      FROM exercise_dose_evidence d
      LEFT JOIN exercise_evidence_sources s ON s.source_id = d.source_id
      ${clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}'}
      ORDER BY d.created_at DESC, d.id DESC
    ''', args);
  }

  /// Returns age/experience suitability from legacy youth rows and flexible age-band rows.
  /// Legacy records remain untouched; custom bands are additive.
  Future<List<Map<String, Object?>>> getExercisePopulationSuitability({
    int? exerciseId,
    String? ageGroup,
    String? reviewStatus,
  }) async {
    final db = await database;
    final clauses = <String>[];
    final args = <Object?>[];
    if (exerciseId != null) {
      clauses.add('p.exercise_id = ?');
      args.add(exerciseId);
    }
    if (ageGroup != null && ageGroup.isNotEmpty) {
      clauses.add('p.age_group = ?');
      args.add(ageGroup);
    }
    if (reviewStatus != null && reviewStatus.isNotEmpty) {
      clauses.add('p.review_status = ?');
      args.add(reviewStatus);
    }
    final legacyRows = await db.rawQuery('''
      SELECT p.*, e.exercise_name, e.catalog_key,
             s.title AS source_title, s.authors AS source_authors,
             s.year AS source_year, s.doi AS source_doi, s.url AS source_url
      FROM exercise_population_suitability p
      JOIN exercise_library e ON e.id = p.exercise_id
      LEFT JOIN exercise_evidence_sources s ON s.source_id = p.source_id
      ${clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}'}
      ORDER BY e.exercise_name COLLATE NOCASE, p.age_group
    ''', args);
    if (ageGroup == null || ageGroup.isEmpty) return legacyRows;
    final customClauses = <String>['p.age_group = ?'];
    final customArgs = <Object?>[ageGroup];
    if (exerciseId != null) {
      customClauses.add('p.exercise_id = ?');
      customArgs.add(exerciseId);
    }
    if (reviewStatus != null && reviewStatus.isNotEmpty) {
      customClauses.add('p.review_status = ?');
      customArgs.add(reviewStatus);
    }
    final customRows = await db.rawQuery('''
      SELECT -p.id AS id, p.id AS custom_suitability_id,
             p.suitability_key, p.exercise_id, p.age_group, p.age_min, p.age_max,
             p.suitability_status, p.training_level_guidance, p.prerequisites,
             p.regression_guidance, p.progression_guidance, p.rationale,
             p.evidence_basis, p.source_id, p.source_page, p.source_section,
             p.review_status, p.coach_approval_status, p.created_at, p.updated_at,
             e.exercise_name, e.catalog_key,
             s.title AS source_title, s.authors AS source_authors,
             s.year AS source_year, s.doi AS source_doi, s.url AS source_url
      FROM exercise_population_custom_age_suitability p
      JOIN exercise_library e ON e.id = p.exercise_id
      LEFT JOIN exercise_evidence_sources s ON s.source_id = p.source_id
      WHERE ${customClauses.join(' AND ')}
      ORDER BY e.exercise_name COLLATE NOCASE, p.age_min, p.age_max
    ''', customArgs);
    return [...legacyRows, ...customRows];
  }

  /// Adds a suitability proposal for a custom age band. It remains pending
  /// until the existing scientific-review and coach-approval workflow accepts it.
  Future<int> addCustomAgeExerciseSuitability({
    required String suitabilityKey,
    required int exerciseId,
    required String ageGroup,
    required double ageMin,
    required double ageMax,
    required String suitabilityStatus,
    required String trainingLevelGuidance,
    required String prerequisites,
    required String regressionGuidance,
    required String progressionGuidance,
    required String rationale,
    String evidenceBasis = 'scientific_principles_inference',
  }) async {
    if (suitabilityKey.trim().isEmpty || ageGroup.trim().isEmpty ||
        ageMin < 0 || ageMax < ageMin) {
      throw ArgumentError('اسم الفئة وحدود العمر غير صحيحة.');
    }
    const allowed = {'مناسب','مناسب بشروط','غير موصى به حاليًا'};
    if (!allowed.contains(suitabilityStatus)) {
      throw ArgumentError('حالة الملاءمة غير صحيحة.');
    }
    final db = await database;
    final now = DateTime.now().toIso8601String();
    return db.insert('exercise_population_custom_age_suitability', {
      'suitability_key': suitabilityKey.trim(),
      'exercise_id': exerciseId,
      'age_group': ageGroup.trim(),
      'age_min': ageMin,
      'age_max': ageMax,
      'suitability_status': suitabilityStatus,
      'training_level_guidance': trainingLevelGuidance,
      'prerequisites': prerequisites,
      'regression_guidance': regressionGuidance,
      'progression_guidance': progressionGuidance,
      'rationale': rationale,
      'evidence_basis': evidenceBasis,
      'review_status': 'pending_scientific_review',
      'coach_approval_status': 'pending_coach_review',
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  /// Scientific review is independent from exercise-library review and coach approval.
  /// Approval requires a registered source and a precise page or section locator.
  Future<int> reviewExercisePopulationScientifically({
    required int suitabilityId,
    required String reviewStatus,
    required String reviewerName,
    required String sourceId,
    String? sourcePage,
    String? sourceSection,
    String? notes,
  }) async {
    const allowed = {'scientifically_approved','scientific_rejected'};
    if (!allowed.contains(reviewStatus)) throw ArgumentError('حالة المراجعة العلمية غير صحيحة');
    if (reviewerName.trim().isEmpty) throw ArgumentError('اسم المراجع العلمي مطلوب');
    if (sourceId.trim().isEmpty) throw ArgumentError('المصدر العلمي مطلوب');
    if ((sourcePage?.trim().isNotEmpty != true) &&
        (sourceSection?.trim().isNotEmpty != true)) {
      throw ArgumentError('رقم الصفحة أو القسم المحدد في المصدر مطلوب');
    }
    final db = await database;
    final isCustom = suitabilityId < 0;
    final targetId = suitabilityId.abs();
    final table = isCustom
        ? 'exercise_population_custom_age_suitability'
        : 'exercise_population_suitability';
    final historyTable = isCustom
        ? 'exercise_population_custom_age_review_history'
        : 'exercise_population_review_history';
    final idColumn = isCustom ? 'custom_suitability_id' : 'suitability_id';
    return db.transaction((txn) async {
      final rows = await txn.query(table,
        where: 'id = ?', whereArgs: [targetId], limit: 1);
      if (rows.isEmpty) throw StateError('سجل الملاءمة العمرية غير موجود');
      final record = rows.first;
      final sourceRows = await txn.query('exercise_evidence_sources',
        where: 'source_id = ?', whereArgs: [sourceId.trim()], limit: 1);
      if (sourceRows.isEmpty) throw StateError('المصدر العلمي غير مسجل في فهرس المراجع');
      final source = sourceRows.first;
      if (source['title']?.toString().trim().isNotEmpty != true ||
          source['authors']?.toString().trim().isNotEmpty != true ||
          source['year'] == null) {
        throw StateError('بيانات المصدر غير مكتملة: يلزم العنوان والمؤلفون وسنة النشر');
      }
      final now = DateTime.now().toIso8601String();
      final previous = record['review_status']?.toString() ?? 'pending_scientific_review';
      final changed = await txn.update(table, {
        'review_status': reviewStatus,
        'coach_approval_status': 'pending_coach_review',
        'source_id': sourceId.trim(),
        'source_page': sourcePage?.trim(),
        'source_section': sourceSection?.trim(),
        'updated_at': now,
      }, where: 'id = ?', whereArgs: [targetId]);
      if (changed > 0) {
        await txn.insert(historyTable, {
          idColumn: targetId,
          'exercise_id': record['exercise_id'],
          'age_group': record['age_group'],
          'review_stage': 'scientific',
          'reviewer_name': reviewerName.trim(),
          'previous_status': previous,
          'new_status': reviewStatus,
          'source_id': sourceId.trim(),
          'source_page': sourcePage?.trim(),
          'source_section': sourceSection?.trim(),
          'notes': notes,
          'reviewed_at': now,
        });
      }
      return changed;
    });
  }

  /// Coach approval is blocked until scientific approval and suitability conditions are met.
  Future<int> reviewExercisePopulationByCoach({
    required int suitabilityId,
    required String approvalStatus,
    required String coachName,
    String? notes,
  }) async {
    const allowed = {'coach_approved','coach_rejected'};
    if (!allowed.contains(approvalStatus)) throw ArgumentError('حالة اعتماد المدرب غير صحيحة');
    if (coachName.trim().isEmpty) throw ArgumentError('اسم المدرب مطلوب');
    final db = await database;
    final isCustom = suitabilityId < 0;
    final targetId = suitabilityId.abs();
    final table = isCustom
        ? 'exercise_population_custom_age_suitability'
        : 'exercise_population_suitability';
    final historyTable = isCustom
        ? 'exercise_population_custom_age_review_history'
        : 'exercise_population_review_history';
    final idColumn = isCustom ? 'custom_suitability_id' : 'suitability_id';
    return db.transaction((txn) async {
      final rows = await txn.query(table,
        where: 'id = ?', whereArgs: [targetId], limit: 1);
      if (rows.isEmpty) throw StateError('سجل الملاءمة العمرية غير موجود');
      final record = rows.first;
      if (record['review_status'] != 'scientifically_approved') {
        throw StateError('لا يمكن اعتماد المدرب قبل الموافقة العلمية على الملاءمة العمرية');
      }
      if (record['source_id']?.toString().trim().isNotEmpty != true ||
          ((record['source_page']?.toString().trim().isNotEmpty != true) &&
           (record['source_section']?.toString().trim().isNotEmpty != true))) {
        throw StateError('سجل الملاءمة يفتقد مرجعًا علميًا محددًا');
      }
      if (approvalStatus == 'coach_approved' &&
          record['suitability_status'] == 'غير موصى به حاليًا') {
        throw StateError('لا يمكن اعتماد تدريب مصنفًا غير موصى به حاليًا');
      }
      final now = DateTime.now().toIso8601String();
      final previous = record['coach_approval_status']?.toString() ?? 'pending_coach_review';
      final changed = await txn.update(table, {
        'coach_approval_status': approvalStatus,
        'updated_at': now,
      }, where: 'id = ?', whereArgs: [targetId]);
      if (changed > 0) {
        await txn.insert(historyTable, {
          idColumn: targetId,
          'exercise_id': record['exercise_id'],
          'age_group': record['age_group'],
          'review_stage': 'coach',
          'reviewer_name': coachName.trim(),
          'previous_status': previous,
          'new_status': approvalStatus,
          'source_id': record['source_id'],
          'source_page': record['source_page'],
          'source_section': record['source_section'],
          'notes': notes,
          'reviewed_at': now,
        });
      }
      return changed;
    });
  }

  Future<List<Map<String, Object?>>> getExercisePopulationReviewHistory(int suitabilityId) async {
    final db = await database;
    if (suitabilityId < 0) {
      return db.query(
        'exercise_population_custom_age_review_history',
        where: 'custom_suitability_id = ?',
        whereArgs: [suitabilityId.abs()],
        orderBy: 'reviewed_at DESC, id DESC',
      );
    }
    return db.query(
      'exercise_population_review_history',
      where: 'suitability_id = ?',
      whereArgs: [suitabilityId],
      orderBy: 'reviewed_at DESC, id DESC',
    );
  }

  Future<List<Map<String, Object?>>> getExerciseEvidenceSources() async {
    return (await database).rawQuery('''
      SELECT s.*, COUNT(d.id) AS dose_record_count
      FROM exercise_evidence_sources s
      LEFT JOIN exercise_dose_evidence d ON d.source_id = s.source_id
      GROUP BY s.source_id
      ORDER BY s.year DESC, s.title COLLATE NOCASE ASC
    ''');
  }

  /// Adds verified Wrestling+ protocol metadata to existing catalog rows without
  /// overwriting coach-entered doses or previously reviewed evidence.
  Future<int> ensureWrestlingPlusDoseEvidenceEnrichment() async {
    final db = await database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exercise_enrichment_registry(
        enrichment_key TEXT PRIMARY KEY,
        imported_at TEXT NOT NULL,
        item_count INTEGER NOT NULL
      )
    ''');
    const enrichmentKey = 'wrestling_plus_2025_protocol_v1';
    final alreadyApplied = await db.query(
      'exercise_enrichment_registry',
      where: 'enrichment_key = ?',
      whereArgs: [enrichmentKey],
      limit: 1,
    );
    if (alreadyApplied.isNotEmpty) return 0;

    var updated = 0;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final marker = await txn.query(
        'exercise_enrichment_registry',
        where: 'enrichment_key = ?',
        whereArgs: [enrichmentKey],
        limit: 1,
      );
      if (marker.isNotEmpty) return;

      for (final entry in WrestlingExerciseSeed.entries) {
        if (entry['dose_evidence_class'] != 'direct_protocol') continue;
        final key = entry['catalog_key']?.toString();
        if (key == null || key.isEmpty) continue;
        final rows = await txn.query(
          'exercise_library',
          where: 'catalog_key = ?',
          whereArgs: [key],
          limit: 1,
        );
        if (rows.isEmpty) continue;
        final row = rows.first;
        final hasExistingDoseEvidence =
            (row['dose_evidence_class'] != null &&
                row['dose_evidence_class'] != 'not_established') ||
            row['dose_evidence_note'] != null ||
            row['dose_source_title'] != null ||
            row['dose_source_author'] != null ||
            row['dose_source_year'] != null ||
            row['dose_source_page'] != null ||
            row['dose_source_url'] != null ||
            row['dose_protocol_population'] != null ||
            row['dose_protocol_context'] != null;
        final hasCoachDose =
            row['recommended_sets'] != null ||
            row['recommended_reps'] != null ||
            row['recommended_work_seconds'] != null ||
            row['recommended_rest_seconds'] != null ||
            row['recommended_intensity'] != null ||
            (row['dose_basis'] != null && row['dose_basis'] != 'not_reported');
        if (hasExistingDoseEvidence || hasCoachDose) continue;

        await txn.update(
          'exercise_library',
          {
            'dose_basis': entry['dose_basis'],
            'dose_evidence_class': entry['dose_evidence_class'],
            'dose_evidence_note': entry['dose_evidence_note'],
            'dose_source_title': entry['dose_source_title'],
            'dose_source_author': entry['dose_source_author'],
            'dose_source_year': entry['dose_source_year'],
            'dose_source_page': entry['dose_source_page'],
            'dose_source_url': entry['dose_source_url'],
            'dose_protocol_population': entry['dose_protocol_population'],
            'dose_protocol_context': entry['dose_protocol_context'],
            'updated_at': now,
          },
          where: 'id = ? AND dose_evidence_class = ?',
          whereArgs: [row['id'], 'not_established'],
        );
        updated++;
      }

      // WAC-EX-219 is retained, but its current description is not the
      // "Showing Hands" exercise shown in Figure 4. Correct only untouched,
      // still-unreviewed seed metadata; never overwrite a coach review.
      final mismatched = await txn.query(
        'exercise_library',
        columns: ['id', 'evidence_note', 'dosage_notes'],
        where: 'catalog_key = ? AND evidence_class = ? AND review_status = ?',
        whereArgs: ['WAC-EX-219', 'source_extracted', 'needs_review'],
        limit: 1,
      );
      if (mismatched.isNotEmpty) {
        final row = mismatched.first;
        final oldEvidence = row['evidence_note']?.toString() ?? '';
        final oldDose = row['dosage_notes']?.toString() ?? '';
        if (oldEvidence.startsWith('تدريب مستخرج من برنامج Wrestling+') &&
            oldDose.startsWith('الزمن المنشور في برنامج Wrestling+')) {
          await txn.update(
            'exercise_library',
            {
              'evidence_class': 'coach_adaptation',
              'evidence_note': 'هذا المدخل بصيغته الحالية (دفع الشريك من الوقوف) لا يطابق وصف تمرين إظهار اليدين في Figure 4 من دراسة Wrestling+؛ لذلك لا يُعد مستخرجًا حرفيًا من هذا المصدر ولا تُنسب إليه جرعة الدراسة. يبقى كتكييف تدريبي يحتاج مراجعة المدرب.',
              'dosage_notes': 'لا توجد جرعة مباشرة مثبتة لهذا الوصف في المرجع المرتبط. لا تعتمد عبارة مجموعتين × دقيقة لهذا المدخل قبل مطابقة تعريف التدريب مع البروتوكول.',
              'updated_at': now,
            },
            where: 'id = ? AND evidence_class = ? AND review_status = ?',
            whereArgs: [row['id'], 'source_extracted', 'needs_review'],
          );
          updated++;
        }
      }

      await txn.insert('exercise_enrichment_registry', {
        'enrichment_key': enrichmentKey,
        'imported_at': now,
        'item_count': updated,
      });
    });
    return updated;
  }

  /// New entries remain unreviewed until a coach verifies the source and content.
  void _validateRecommendedExerciseDose({
    int? sets, String? reps, int? workSeconds, int? restSeconds, String? intensity,
  }) {
    final values = [sets, reps?.trim().isNotEmpty == true, workSeconds, restSeconds, intensity?.trim().isNotEmpty == true];
    final hasAny = values.any((value) => value != null && value != false);
    if (!hasAny) return;
    if (sets == null || sets < 1 || reps?.trim().isNotEmpty != true ||
        workSeconds == null || workSeconds < 1 || restSeconds == null || restSeconds < 0 ||
        !{'منخفضة','متوسطة','مرتفعة','قصوى'}.contains(intensity)) {
      throw ArgumentError('الجرعة المقترحة يجب أن تشمل المجموعات والتكرارات وزمن العمل والراحة والشدة معًا');
    }
  }

  void _validateDoseEvidence({
    required String doseEvidenceClass, String? doseEvidenceNote,
    String? sourceTitle, String? sourceAuthor, int? sourceYear,
    String? sourcePage, String? protocolPopulation, String? protocolContext,
  }) {
    const allowed = {'not_established','direct_protocol','evidence_inferred','experimental_proposed'};
    if (!allowed.contains(doseEvidenceClass)) {
      throw ArgumentError('تصنيف دليل الجرعة غير صحيح');
    }
    if (doseEvidenceClass == 'direct_protocol') {
      final missing = <String>[];
      if (sourceTitle?.trim().isNotEmpty != true) missing.add('عنوان المرجع');
      if (sourceAuthor?.trim().isNotEmpty != true) missing.add('المؤلف');
      if (sourceYear == null) missing.add('سنة النشر');
      if (sourcePage?.trim().isNotEmpty != true) missing.add('الصفحة/موضع البروتوكول');
      if (protocolPopulation?.trim().isNotEmpty != true) missing.add('العينة/الفئة');
      if (protocolContext?.trim().isNotEmpty != true) missing.add('سياق البروتوكول');
      if (missing.isNotEmpty) {
        throw ArgumentError('الجرعة الموثقة مباشرة تتطلب: ${missing.join('، ')}');
      }
    }
    if (doseEvidenceClass != 'not_established' &&
        doseEvidenceNote?.trim().isNotEmpty != true) {
      throw ArgumentError('أضف ملاحظة تشرح أساس تصنيف دليل الجرعة وحدوده');
    }
  }

  Future<int> addExerciseLibraryEntry({
    required String exerciseName, required String category,
    String? description, String? executionSteps, String? targetCapacities,
    String ageGroup = 'براعم وناشئون', String wrestlingStyle = 'كلاهما',
    String? equipment, String? dosageNotes, String? safetyNotes,
    String? sourceTitle, String? sourceAuthor, int? sourceYear,
    String? sourcePage, String? sourceUrl, String? coachNotes,
    String? wrestlingSituation, String? technicalFocus, String? commonErrors,
    String? progression, String? regression, String? contraindications,
    int? recommendedSets, String? recommendedReps, int? recommendedWorkSeconds,
    int? recommendedRestSeconds, String? recommendedIntensity,
    String doseEvidenceClass = 'not_established',
    String? doseEvidenceNote, String? doseSourceTitle, String? doseSourceAuthor,
    int? doseSourceYear, String? doseSourcePage, String? doseSourceUrl,
    String? doseProtocolPopulation, String? doseProtocolContext,
  }) async {
    _validateRecommendedExerciseDose(
      sets: recommendedSets, reps: recommendedReps,
      workSeconds: recommendedWorkSeconds, restSeconds: recommendedRestSeconds,
      intensity: recommendedIntensity,
    );
    const categories = {'قدرات بدنية عامة','قدرات بدنية خاصة','تدريبات وظيفية','مهارات فنية','تدريبات تكتيكية','استشفاء ووقاية'};
    if (!categories.contains(category)) throw ArgumentError('تصنيف التدريب غير صحيح');
    if (exerciseName.trim().isEmpty) throw ArgumentError('اسم التدريب مطلوب');
    _validateDoseEvidence(doseEvidenceClass: doseEvidenceClass, doseEvidenceNote: doseEvidenceNote, sourceTitle: doseSourceTitle, sourceAuthor: doseSourceAuthor, sourceYear: doseSourceYear, sourcePage: doseSourcePage, protocolPopulation: doseProtocolPopulation, protocolContext: doseProtocolContext);
    final now = DateTime.now().toIso8601String();
    return (await database).insert('exercise_library', {
      'exercise_name': exerciseName.trim(), 'category': category,
      'description': description, 'execution_steps': executionSteps,
      'target_capacities': targetCapacities, 'age_group': ageGroup,
      'wrestling_style': wrestlingStyle, 'equipment': equipment,
      'dosage_notes': dosageNotes,
      'recommended_sets': recommendedSets, 'recommended_reps': recommendedReps?.trim(),
      'recommended_work_seconds': recommendedWorkSeconds, 'recommended_rest_seconds': recommendedRestSeconds,
      'recommended_intensity': recommendedIntensity,
      'safety_notes': safetyNotes,
      'source_title': sourceTitle, 'source_author': sourceAuthor,
      'source_year': sourceYear, 'source_page': sourcePage,
      'source_url': sourceUrl, 'review_status': 'needs_review',
      'dose_evidence_class': doseEvidenceClass, 'dose_evidence_note': doseEvidenceNote,
      'dose_source_title': doseSourceTitle, 'dose_source_author': doseSourceAuthor,
      'dose_source_year': doseSourceYear, 'dose_source_page': doseSourcePage,
      'dose_source_url': doseSourceUrl, 'dose_protocol_population': doseProtocolPopulation,
      'dose_protocol_context': doseProtocolContext,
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
    String? reviewStatus, String? doseEvidenceClass, String? search,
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
    const doseEvidenceClasses = {
      'not_established',
      'direct_protocol',
      'evidence_inferred',
      'experimental_proposed',
    };
    if (doseEvidenceClass != null) {
      if (!doseEvidenceClasses.contains(doseEvidenceClass)) {
        throw ArgumentError('تصنيف دليل الجرعة غير صحيح');
      }
      where.add('dose_evidence_class = ?');
      args.add(doseEvidenceClass);
    }
    if (approvedOnly) { where.add("review_status = 'coach_approved'"); }
    if (wrestlingStyle != null && wrestlingStyle != 'كلاهما') {
      where.add("(wrestling_style = ? OR wrestling_style = 'كلاهما')");
      args.add(wrestlingStyle);
    }
    if (search != null && search.trim().isNotEmpty) {
      where.add('(exercise_name LIKE ? OR description LIKE ? OR target_capacities LIKE ? OR execution_steps LIKE ? OR wrestling_situation LIKE ? OR technical_focus LIKE ? OR equipment LIKE ? OR common_errors LIKE ?)');
      final q = '%' + search.trim() + '%'; args.addAll([q,q,q,q,q,q,q,q]);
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
    int? recommendedSets, String? recommendedReps, int? recommendedWorkSeconds,
    int? recommendedRestSeconds, String? recommendedIntensity,
    String doseEvidenceClass = 'not_established',
    String? doseEvidenceNote, String? doseSourceTitle, String? doseSourceAuthor,
    int? doseSourceYear, String? doseSourcePage, String? doseSourceUrl,
    String? doseProtocolPopulation, String? doseProtocolContext,
  }) async {
    _validateRecommendedExerciseDose(
      sets: recommendedSets, reps: recommendedReps,
      workSeconds: recommendedWorkSeconds, restSeconds: recommendedRestSeconds,
      intensity: recommendedIntensity,
    );
    if (exerciseName.trim().isEmpty) throw ArgumentError('اسم التدريب مطلوب');
    _validateDoseEvidence(doseEvidenceClass: doseEvidenceClass, doseEvidenceNote: doseEvidenceNote, sourceTitle: doseSourceTitle, sourceAuthor: doseSourceAuthor, sourceYear: doseSourceYear, sourcePage: doseSourcePage, protocolPopulation: doseProtocolPopulation, protocolContext: doseProtocolContext);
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
        'equipment': equipment, 'dosage_notes': dosageNotes,
        'recommended_sets': recommendedSets, 'recommended_reps': recommendedReps?.trim(),
        'recommended_work_seconds': recommendedWorkSeconds, 'recommended_rest_seconds': recommendedRestSeconds,
        'recommended_intensity': recommendedIntensity,
        'safety_notes': safetyNotes,
        'source_title': sourceTitle, 'source_author': sourceAuthor,
        'source_year': sourceYear, 'source_page': sourcePage, 'source_url': sourceUrl,
        'dose_evidence_class': doseEvidenceClass, 'dose_evidence_note': doseEvidenceNote,
        'dose_source_title': doseSourceTitle, 'dose_source_author': doseSourceAuthor,
        'dose_source_year': doseSourceYear, 'dose_source_page': doseSourcePage,
        'dose_source_url': doseSourceUrl, 'dose_protocol_population': doseProtocolPopulation,
        'dose_protocol_context': doseProtocolContext,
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
    String? objectiveLink, String section = 'الجزء الرئيسي', int? sets, String? reps, int? workSeconds,
    int? restSeconds, int? allocatedSeconds, String? intensity, String? coachNotes,
  }) async {
    final db = await database;
    final exercise = await db.query('exercise_library',
      columns: ['id'], where: 'id = ?', whereArgs: [exerciseId], limit: 1);
    if (exercise.isEmpty) throw StateError('التدريب غير موجود في المكتبة');
    return db.transaction((txn) async {
      final result = await txn.insert('session_exercises', {
        'session_id': sessionId, 'exercise_id': exerciseId, 'order_index': orderIndex,
        'section': section, 'objective_link': objectiveLink, 'sets': sets, 'reps': reps,
        'work_seconds': workSeconds, 'rest_seconds': restSeconds,
        'allocated_seconds': allocatedSeconds, 'intensity': intensity, 'coach_notes': coachNotes,
        'created_at': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await _invalidateSessionReview(txn, sessionId);
      return result;
    });
  }

  Future<List<Map<String, Object?>>> getSessionExercises(int sessionId) async =>
      (await database).rawQuery('''
        SELECT se.*, e.exercise_name, e.category, e.target_capacities,
               e.recommended_intensity, e.wrestling_style,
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
        ORDER BY CASE se.section WHEN 'الإحماء' THEN 0 WHEN 'الجزء الرئيسي' THEN 1 WHEN 'التهدئة' THEN 2 ELSE 3 END, se.order_index ASC, se.id ASC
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
        SELECT se.id, se.session_id, s.program_id
        FROM session_exercises se
        JOIN training_sessions s ON s.id = se.session_id
        WHERE se.id = ? LIMIT 1
      ''', [sessionExerciseId]);
      if (linked.isEmpty) throw StateError('التدريب المرتبط بالوحدة غير موجود');
      final row = linked.first;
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

      // Any change to the athlete/objective assignment invalidates previously
      // generated individual doses; they must be regenerated for the new roster.
      await txn.delete('session_exercise_athlete_doses',
        where: 'session_exercise_id = ?', whereArgs: [sessionExerciseId]);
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

  /// Saves per-athlete dose proposals for athletes already assigned to this exercise.
  /// Existing shared session_exercises dose fields remain unchanged.
  Future<void> setSessionExerciseAthleteDoses(
    int sessionExerciseId,
    Map<int, Map<String, Object?>> dosesByAthlete,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      final linked = await txn.rawQuery(
        'SELECT session_id FROM session_exercises WHERE id = ? LIMIT 1',
        [sessionExerciseId],
      );
      if (linked.isEmpty) throw StateError('التدريب المرتبط بالوحدة غير موجود');
      final sessionId = linked.first['session_id'] as int;
      for (final entry in dosesByAthlete.entries) {
        final dose = entry.value;
        final objective = dose['_objective_name']?.toString().trim() ?? '';
        if (objective.isEmpty) {
          throw ArgumentError('لا يمكن حفظ جرعة فردية دون هدف اللاعب');
        }
        final assigned = await txn.query(
          'session_exercise_athlete_assignments',
          columns: ['id'],
          where: 'session_exercise_id = ? AND athlete_id = ?',
          whereArgs: [sessionExerciseId, entry.key],
          limit: 1,
        );
        if (assigned.isEmpty) {
          throw StateError('لا يمكن حفظ جرعة للاعب غير مسند لهذا التدريب');
        }
      }
      await txn.delete(
        'session_exercise_athlete_doses',
        where: 'session_exercise_id = ?',
        whereArgs: [sessionExerciseId],
      );
      final now = DateTime.now().toIso8601String();
      for (final entry in dosesByAthlete.entries) {
        final proposal = Map<String, Object?>.from(entry.value);
        final objective = proposal.remove('_objective_name')?.toString() ?? '';
        final comparison = proposal.remove('_comparison_to_shared')?.toString() ?? 'not_compared';
        final context = proposal.remove('_individualization_note')?.toString();
        await txn.insert('session_exercise_athlete_doses', {
          'session_exercise_id': sessionExerciseId,
          'athlete_id': entry.key,
          'objective_name': objective,
          'dose_json': jsonEncode(proposal),
          'comparison_to_shared': comparison,
          'context_note': context,
          'created_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await _invalidateSessionReview(txn, sessionId);
    });
  }

  Future<List<Map<String, Object?>>> getSessionExerciseAthleteDoses(
    int sessionExerciseId,
  ) async =>
      (await database).rawQuery('''
        SELECT d.*, a.name AS athlete_name
        FROM session_exercise_athlete_doses d
        JOIN athletes a ON a.id = d.athlete_id
        WHERE d.session_exercise_id = ?
        ORDER BY a.name COLLATE NOCASE
      ''', [sessionExerciseId]);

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
    required String objectiveLink, String section = 'الجزء الرئيسي', int? sets, String? reps,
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
        'section': section, 'objective_link': objectiveLink.trim(), 'sets': sets, 'reps': reps?.trim(),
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

  Future<int> importApprovedDevelopmentTargetsToProgram(int programId) async {
    final db = await database;
    return db.transaction((txn) async {
      final program = await txn.query('training_programs',
        columns: ['id'], where: 'id = ?', whereArgs: [programId], limit: 1);
      if (program.isEmpty) throw StateError('البرنامج غير موجود');
      final roster = await txn.query('training_program_athletes',
        where: 'program_id = ?', whereArgs: [programId]);
      var inserted = 0;
      final now = DateTime.now().toIso8601String();
      for (final athlete in roster) {
        final athleteId = athlete['athlete_id'] as int;
        final approved = await txn.query('athlete_development_target_reviews',
          where: "athlete_id = ? AND status = 'approved'",
          whereArgs: [athleteId]);
        for (final target in approved) {
          final count = await txn.rawInsert('''
            INSERT OR IGNORE INTO program_athlete_objectives
              (program_id, athlete_id, capacity_name, selection_source, selection_reason, created_at)
            VALUES (?, ?, ?, 'coach_review', ?, ?)
          ''', [programId, athleteId, target['target_name'],
            target['rationale'] ?? 'اعتمده المدرب في مراجعة عناصر التطوير', now]);
          inserted += count;
        }
      }
      if (inserted > 0) {
        await _invalidateProgramReview(txn, programId,
          reason: 'استيراد أهداف فردية اعتمدها المدرب؛ يلزم إعادة مراجعة البرنامج');
      }
      return inserted;
    });
  }

  Future<List<Map<String, Object?>>> getDevelopmentTargetReviews(int athleteId) async =>
      (await database).query(
        'athlete_development_target_reviews',
        where: 'athlete_id = ?',
        whereArgs: [athleteId],
        orderBy: "CASE status WHEN 'pending' THEN 0 WHEN 'approved' THEN 1 ELSE 2 END, target_name COLLATE NOCASE",
      );

  Future<int> saveDevelopmentTargetReview({
    required int athleteId,
    required String targetName,
    required String source,
    String? rationale,
    String status = 'pending',
    String? coachNote,
  }) async {
    final name = targetName.trim();
    if (name.isEmpty) throw ArgumentError('اسم عنصر التطوير مطلوب');
    if (!{'pending', 'approved', 'rejected'}.contains(status)) {
      throw ArgumentError('حالة مراجعة عنصر التطوير غير صالحة');
    }
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final existing = await db.query(
      'athlete_development_target_reviews',
      columns: ['id'],
      where: 'athlete_id = ? AND target_name = ?',
      whereArgs: [athleteId, name],
      limit: 1,
    );
    final values = <String, Object?>{
      'athlete_id': athleteId,
      'target_name': name,
      'source': source,
      'rationale': rationale,
      'status': status,
      'coach_note': coachNote,
      'updated_at': now,
    };
    if (existing.isNotEmpty) {
      return db.update('athlete_development_target_reviews', values,
        where: 'id = ?', whereArgs: [existing.first['id']]);
    }
    values['created_at'] = now;
    return db.insert('athlete_development_target_reviews', values);
  }

  Future<int> updateDevelopmentTargetReview({
    required int id,
    required String targetName,
    String? rationale,
    String? coachNote,
  }) async {
    final name = targetName.trim();
    if (name.isEmpty) throw ArgumentError('اسم عنصر التطوير مطلوب');
    final db = await database;
    final existing = await db.query('athlete_development_target_reviews',
      columns: ['id', 'athlete_id'],
      where: 'id = ?', whereArgs: [id], limit: 1);
    if (existing.isEmpty) throw StateError('عنصر التطوير غير موجود');
    final duplicate = await db.query('athlete_development_target_reviews',
      columns: ['id'],
      where: 'athlete_id = ? AND target_name = ? AND id != ?',
      whereArgs: [existing.first['athlete_id'], name, id], limit: 1);
    if (duplicate.isNotEmpty) throw StateError('يوجد عنصر بالاسم نفسه لهذا المصارع');
    return db.update('athlete_development_target_reviews', {
      'target_name': name,
      'rationale': rationale,
      'coach_note': coachNote,
      'updated_at': DateTime.now().toIso8601String(),
    }, where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, Object?>>> getApprovedDevelopmentTargets(int athleteId) async =>
      (await database).query(
        'athlete_development_target_reviews',
        where: "athlete_id = ? AND status = 'approved'",
        whereArgs: [athleteId],
        orderBy: 'target_name COLLATE NOCASE',
      );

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
      SELECT se.id, se.exercise_id, se.order_index, se.section, se.objective_link,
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
      ORDER BY CASE se.section WHEN 'الإحماء' THEN 0 WHEN 'الجزء الرئيسي' THEN 1 WHEN 'التهدئة' THEN 2 ELSE 3 END, se.order_index ASC, se.id ASC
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
    final individualDoses = await txn.rawQuery('''
      SELECT d.id, d.session_exercise_id, d.athlete_id, d.objective_name,
             d.dose_json, d.comparison_to_shared, d.context_note,
             d.created_at, a.name AS athlete_name
      FROM session_exercise_athlete_doses d
      JOIN session_exercises se ON se.id = d.session_exercise_id
      JOIN athletes a ON a.id = d.athlete_id
      WHERE se.session_id = ?
      ORDER BY d.session_exercise_id ASC, a.name COLLATE NOCASE
    ''', [sessionId]);
    return jsonEncode({
      'unit': unit,
      'exercises': exercises,
      'individual_assignments': individualAssignments,
      'individual_doses': individualDoses,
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
    double? targetRpe,
  }) async {
    if (targetRpe != null && (targetRpe < 0 || targetRpe > 10)) {
      throw ArgumentError('RPE المستهدف يجب أن يكون بين 0 و10');
    }
    final db = await database;
    return db.transaction((txn) async {
      final id = await txn.insert('training_sessions', {
        'program_id': programId, 'session_date': sessionDate, 'phase': phase,
        'objective': objective.trim(), 'duration_minutes': durationMinutes,
        'intensity': intensity, 'target_rpe': targetRpe, 'warmup': warmup, 'main_content': mainContent.trim(),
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
    double? targetRpe,
  }) async {
    if (targetRpe != null && (targetRpe < 0 || targetRpe > 10)) {
      throw ArgumentError('RPE المستهدف يجب أن يكون بين 0 و10');
    }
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
        'target_rpe': targetRpe,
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

  /// Applies a future unit intensity only after explicit coach confirmation.
  /// The change invalidates its previous approval so the coach reviews the revised load.
  Future<int> updateTrainingSessionIntensity({
    required int id,
    required String intensity,
    String? coachNote,
  }) async {
    if (!{'منخفضة','متوسطة','مرتفعة','قصوى'}.contains(intensity)) {
      throw ArgumentError('شدة الحمل المختارة غير صحيحة');
    }
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query('training_sessions',
        columns: ['notes'], where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) throw StateError('الوحدة التدريبية التالية غير موجودة');
      final oldNotes = rows.first['notes']?.toString().trim() ?? '';
      final newNotes = [oldNotes, if (coachNote != null && coachNote.trim().isNotEmpty) coachNote.trim()].where((v) => v.isNotEmpty).join('\\n');
      final changed = await txn.update('training_sessions', {
        'intensity': intensity,
        'notes': newNotes.isEmpty ? null : newNotes,
      }, where: 'id = ?', whereArgs: [id]);
      if (changed > 0) await _invalidateSessionReview(txn, id);
      return changed;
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
    return db.transaction((txn) async {
      final sessions = await txn.query('training_sessions',
        columns: ['duration_minutes','warmup_minutes','main_minutes','cooldown_minutes'],
        where: 'id = ?', whereArgs: [id], limit: 1);
      if (sessions.isEmpty) throw StateError('الوحدة التدريبية غير موجودة');
      final unit = sessions.first;
      final exercises = await txn.query('session_exercises',
        columns: ['section','sets','reps','work_seconds','rest_seconds','intensity'],
        where: 'session_id = ?', whereArgs: [id]);
      if (exercises.isEmpty) {
        throw StateError('لا يمكن تسجيل التنفيذ: أضف تدريبات فعلية إلى الوحدة أولاً.');
      }
      var totalExerciseSeconds = 0;
      final sectionSeconds = <String,int>{'الإحماء':0,'الجزء الرئيسي':0,'التهدئة':0};
      final sectionCounts = <String,int>{'الإحماء':0,'الجزء الرئيسي':0,'التهدئة':0};
      for (final exercise in exercises) {
        final sets = (exercise['sets'] as num?)?.toInt();
        final work = (exercise['work_seconds'] as num?)?.toInt();
        final rest = (exercise['rest_seconds'] as num?)?.toInt();
        final reps = exercise['reps']?.toString().trim() ?? '';
        final intensity = exercise['intensity']?.toString().trim() ?? '';
        if (sets == null || sets < 1 || work == null || work < 1 ||
            rest == null || rest < 0 || reps.isEmpty || intensity.isEmpty) {
          throw StateError('استكمل جرعة كل تدريب: المجموعات والتكرارات وزمن العمل والراحة والشدة.');
        }
        final exerciseSeconds = sets * work + (sets - 1) * rest;
        totalExerciseSeconds += exerciseSeconds;
        final section = exercise['section']?.toString() ?? 'الجزء الرئيسي';
        sectionSeconds[section] = (sectionSeconds[section] ?? 0) + exerciseSeconds;
        sectionCounts[section] = (sectionCounts[section] ?? 0) + 1;
      }
      final targetSeconds = ((unit['duration_minutes'] as num).toInt()) * 60;
      final segmentFields = <String,String>{
        'الإحماء':'warmup_minutes',
        'الجزء الرئيسي':'main_minutes',
        'التهدئة':'cooldown_minutes',
      };
      final segmentValues = segmentFields.map((section, field) =>
        MapEntry(section, (unit[field] as num?)?.toInt()));
      final hasAnySegment = segmentValues.values.any((value) => value != null);
      var effectiveSeconds = totalExerciseSeconds;
      if (hasAnySegment) {
        if (segmentValues.values.any((value) => value == null || value! <= 0)) {
          throw StateError('يجب تحديد أزمنة الإحماء والرئيسي والتهدئة جميعًا أو ترك التوزيع الزمني كله فارغًا.');
        }
        final plannedTotal = segmentValues.values.fold<int>(0, (sum, value) => sum + value! * 60);
        if (plannedTotal != targetSeconds) {
          throw StateError('مجموع أزمنة أجزاء الوحدة لا يساوي الزمن الكلي للوحدة.');
        }
        for (final entry in segmentValues.entries) {
          final section = entry.key;
          final expectedSeconds = entry.value! * 60;
          final count = sectionCounts[section] ?? 0;
          if (count > 0) {
            if (sectionSeconds[section] != expectedSeconds) {
              throw StateError('زمن تدريبات ${section} لا يساوي الزمن المحدد لهذا الجزء.');
            }
          } else if (section == 'الجزء الرئيسي') {
            throw StateError('أضف تدريبًا واحدًا على الأقل للجزء الرئيسي.');
          } else {
            // Warm-up and cool-down may remain as detailed timed prescriptions
            // in the unit text; their allocated minutes still count toward the unit.
            effectiveSeconds += expectedSeconds;
          }
        }
      }
      if (effectiveSeconds != targetSeconds) {
        final gap = (targetSeconds - effectiveSeconds).abs();
        throw StateError('الزمن المحسوب للوحدة ${effectiveSeconds ~/ 60} د و${effectiveSeconds % 60} ث، بينما الزمن المطلوب ${targetSeconds ~/ 60} د. الفرق $gap ثانية. عدّل الجرعات حتى يتطابقا تمامًا.');
      }
      return txn.update('training_sessions', {'completed': 1},
        where: 'id = ?', whereArgs: [id]);
    });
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
    if (!rpe.isFinite || rpe < 0 || rpe > 10) throw ArgumentError('يجب أن تكون قيمة RPE بين 0 و10');
    if (actualDurationMinutes <= 0) throw ArgumentError('مدة الوحدة الفعلية يجب أن تكون أكبر من صفر');
    final db = await database;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final sessions = await txn.rawQuery('''
        SELECT s.completed AS completed,
          EXISTS(SELECT 1 FROM training_program_athletes pa
            WHERE pa.program_id = s.program_id AND pa.athlete_id = ?) AS athlete_is_rostered
        FROM training_sessions s WHERE s.id = ? LIMIT 1
      ''', [athleteId, sessionId]);
      if (sessions.isEmpty) throw StateError('الوحدة التدريبية غير موجودة');
      final session = sessions.first;
      if ((session['athlete_is_rostered'] as int? ?? 0) != 1) {
        throw StateError('هذا المصارع غير مسجل ضمن قائمة مصارعي البرنامج المرتبط بهذه الوحدة');
      }
      if ((session['completed'] as int? ?? 0) != 1) {
        throw StateError('سجل الوحدة كمكتملة بعد تنفيذها قبل إدخال الحمل التدريبي');
      }
      return txn.insert('training_load_records', {
        'session_id': sessionId, 'athlete_id': athleteId, 'rpe': rpe,
        'actual_duration_minutes': actualDurationMinutes,
        'session_load': rpe * actualDurationMinutes, 'notes': notes,
        'recorded_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  /// Stores measured execution outcomes for a technical, tactical, or live-wrestling task.
  /// These are observed values, not generated repetitions or assumed performance.
  Future<int> saveTaskExecutionRecord({
    required int sessionId,
    required int sessionExerciseId,
    required int athleteId,
    required String taskType,
    int? attemptsPlanned,
    int? attemptsCompleted,
    int? successfulAttempts,
    double? qualityScore,
    int? decisionOpportunities,
    int? appropriateDecisions,
    int? successfulActions,
    String? partnerResistance,
    String? taskVariability,
    String? constraintsJson,
    String? feedbackFrequency,
    int? liveBoutDurationSeconds,
    int? liveBoutCount,
    int? liveBoutRecoverySeconds,
    String? taskOpenness,
    String? cueSource,
    int? responseLatencyMs,
    String? boutType,
    String? partnerCompatibility,
    int? competitivePressureRating,
    String? tacticalObjective,
    String? qualityCriteriaJson,
    String? progressionCriteria,
    String? regressionCriteria,
    String? coachNotes,
  }) async {
    const taskTypes = {'technical_skill', 'tactical_scenario', 'live_wrestling'};
    if (!taskTypes.contains(taskType)) throw ArgumentError('نوع المهمة غير صحيح');
    for (final value in [attemptsPlanned, attemptsCompleted, successfulAttempts,
      decisionOpportunities, appropriateDecisions, successfulActions,
      liveBoutDurationSeconds, liveBoutCount, liveBoutRecoverySeconds,
      responseLatencyMs]) {
      if (value != null && value < 0) throw ArgumentError('لا تقبل القياسات أرقامًا سالبة');
    }
    if (competitivePressureRating != null &&
        (competitivePressureRating < 1 || competitivePressureRating > 5)) {
      throw ArgumentError('تقدير الضغط التنافسي يجب أن يكون من 1 إلى 5');
    }
    if (qualityScore != null && (!qualityScore.isFinite || qualityScore < 0 || qualityScore > 10)) {
      throw ArgumentError('درجة الجودة يجب أن تكون بين 0 و10');
    }
    if (attemptsCompleted != null && attemptsPlanned != null && attemptsCompleted > attemptsPlanned) {
      throw ArgumentError('المحاولات المكتملة لا تتجاوز المخطط لها');
    }
    if (successfulAttempts != null && attemptsCompleted != null && successfulAttempts > attemptsCompleted) {
      throw ArgumentError('المحاولات الناجحة لا تتجاوز المكتملة');
    }
    if (appropriateDecisions != null && decisionOpportunities != null && appropriateDecisions > decisionOpportunities) {
      throw ArgumentError('القرارات المناسبة لا تتجاوز فرص القرار');
    }
    if (successfulActions != null && decisionOpportunities != null && successfulActions > decisionOpportunities) {
      throw ArgumentError('التصرفات الناجحة لا تتجاوز فرص القرار المسجلة');
    }
    final db = await database;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final rows = await txn.rawQuery('''
        SELECT s.completed AS completed,
          EXISTS(SELECT 1 FROM session_exercises se
            WHERE se.id = ? AND se.session_id = s.id) AS exercise_belongs,
          EXISTS(SELECT 1 FROM training_program_athletes pa
            WHERE pa.program_id = s.program_id AND pa.athlete_id = ?) AS athlete_is_rostered
        FROM training_sessions s WHERE s.id = ? LIMIT 1
      ''', [sessionExerciseId, athleteId, sessionId]);
      if (rows.isEmpty || (rows.first['exercise_belongs'] as int? ?? 0) != 1) {
        throw StateError('التدريب غير مرتبط بهذه الوحدة');
      }
      if ((rows.first['completed'] as int? ?? 0) != 1) {
        throw StateError('سجل الوحدة كمكتملة بعد التنفيذ أولًا');
      }
      if ((rows.first['athlete_is_rostered'] as int? ?? 0) != 1) {
        throw StateError('المصارع غير مرتبط بالبرنامج');
      }
      return txn.insert('session_task_execution_records', {
        'session_id': sessionId, 'session_exercise_id': sessionExerciseId,
        'athlete_id': athleteId, 'task_type': taskType,
        'attempts_planned': attemptsPlanned, 'attempts_completed': attemptsCompleted,
        'successful_attempts': successfulAttempts, 'quality_score': qualityScore,
        'decision_opportunities': decisionOpportunities,
        'appropriate_decisions': appropriateDecisions, 'successful_actions': successfulActions,
        'partner_resistance': partnerResistance, 'task_variability': taskVariability,
        'constraints_json': constraintsJson, 'feedback_frequency': feedbackFrequency,
        'live_bout_duration_seconds': liveBoutDurationSeconds, 'live_bout_count': liveBoutCount,
        'live_bout_recovery_seconds': liveBoutRecoverySeconds,
        'task_openness': taskOpenness, 'cue_source': cueSource,
        'response_latency_ms': responseLatencyMs, 'bout_type': boutType,
        'partner_compatibility': partnerCompatibility,
        'competitive_pressure_rating': competitivePressureRating,
        'tactical_objective': tacticalObjective,
        'quality_criteria_json': qualityCriteriaJson, 'progression_criteria': progressionCriteria,
        'regression_criteria': regressionCriteria, 'coach_notes': coachNotes,
        'recorded_at': now, 'created_at': now,
      });
    });
  }

  Future<List<Map<String, Object?>>> getSessionTaskExecutionRecords(int sessionId) async {
    return (await database).rawQuery('''
      SELECT r.*, a.name AS athlete_name, el.exercise_name
      FROM session_task_execution_records r
      JOIN athletes a ON a.id = r.athlete_id
      JOIN session_exercises se ON se.id = r.session_exercise_id
      JOIN exercise_library el ON el.id = se.exercise_id
      WHERE r.session_id = ?
      ORDER BY r.recorded_at DESC, a.name COLLATE NOCASE
    ''', [sessionId]);
  }

  /// Returns longitudinal execution history for one athlete and catalog exercise.
  Future<List<Map<String, Object?>>> getAthleteExerciseTaskExecutionHistory(
    int athleteId,
    int exerciseId, {
    int limit = 10,
  }) async {
    final safeLimit = limit.clamp(1, 50).toInt();
    return (await database).rawQuery('''
      SELECT r.*, s.session_date, s.phase, s.objective,
             p.name AS program_name
      FROM session_task_execution_records r
      JOIN session_exercises se ON se.id = r.session_exercise_id
      JOIN training_sessions s ON s.id = r.session_id
      JOIN training_programs p ON p.id = s.program_id
      WHERE r.athlete_id = ? AND se.exercise_id = ?
      ORDER BY s.session_date DESC, r.recorded_at DESC, r.id DESC
      LIMIT ?
    ''', [athleteId, exerciseId, safeLimit]);
  }

  /// Returns the recorded RPE and internal load for every athlete in one unit.
  Future<List<Map<String, Object?>>> getSessionTrainingLoads(int sessionId) async {
    return (await database).rawQuery('''
      SELECT l.*, a.name AS athlete_name
      FROM training_load_records l
      JOIN athletes a ON a.id = l.athlete_id
      WHERE l.session_id = ?
      ORDER BY a.name COLLATE NOCASE
    ''', [sessionId]);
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

  /// Atomically saves a post-session response and its matching RPE/internal load.
  /// Either both records are committed, or neither record is kept.
  Future<int> savePostSessionResponseAndLoad({
    required int athleteId,
    required int sessionId,
    required int fatigueLevel,
    required int sorenessLevel,
    required int painScore,
    required double rpe,
    required int actualDurationMinutes,
    String? painLocation,
    String? symptoms,
    String? responseNotes,
    String? loadNotes,
  }) async {
    if (fatigueLevel < 1 || fatigueLevel > 5 ||
        sorenessLevel < 1 || sorenessLevel > 5 ||
        painScore < 0 || painScore > 10) {
      throw ArgumentError('راجع درجات التعب والألم');
    }
    if (!rpe.isFinite || rpe < 0 || rpe > 10) {
      throw ArgumentError('يجب أن تكون قيمة RPE بين 0 و10');
    }
    if (actualDurationMinutes <= 0) {
      throw ArgumentError('مدة الوحدة الفعلية يجب أن تكون أكبر من صفر');
    }

    final db = await database;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final sessions = await txn.rawQuery('''
        SELECT s.completed,
          EXISTS(
            SELECT 1 FROM training_program_athletes pa
            WHERE pa.program_id = s.program_id AND pa.athlete_id = ?
          ) AS athlete_is_rostered
        FROM training_sessions s WHERE s.id = ? LIMIT 1
      ''', [athleteId, sessionId]);
      if (sessions.isEmpty) throw StateError('الوحدة التدريبية غير موجودة');
      if ((sessions.first['athlete_is_rostered'] as int? ?? 0) != 1) {
        throw StateError('هذا المصارع غير مسجل ضمن قائمة مصارعي البرنامج المرتبط بهذه الوحدة');
      }
      if ((sessions.first['completed'] as int? ?? 0) != 1) {
        throw StateError('لا يمكن تسجيل استجابة ما بعد الوحدة قبل تسجيل الوحدة كمكتملة');
      }
      final athlete = await txn.query('athletes', columns: ['id'],
        where: 'id = ?', whereArgs: [athleteId], limit: 1);
      if (athlete.isEmpty) throw StateError('المصارع غير موجود');

      await txn.insert('athlete_response_records', {
        'athlete_id': athleteId,
        'session_id': sessionId,
        'response_stage': 'post',
        'fatigue_level': fatigueLevel,
        'readiness_level': null,
        'sleep_quality': null,
        'mood_level': null,
        'soreness_level': sorenessLevel,
        'pain_score': painScore,
        'pain_location': painLocation?.trim(),
        'symptoms': symptoms?.trim(),
        'notes': responseNotes?.trim(),
        'recorded_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      return txn.insert('training_load_records', {
        'session_id': sessionId,
        'athlete_id': athleteId,
        'rpe': rpe,
        'actual_duration_minutes': actualDurationMinutes,
        'session_load': rpe * actualDurationMinutes,
        'notes': loadNotes?.trim(),
        'recorded_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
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


  /// Persists the coach's explicit decision without changing any training load.
  Future<int> saveFuzzyRecommendationDecision({
    required int athleteId,
    required int sessionId,
    required String recommendation,
    required double outputScore,
    required String decision,
    required String ruleTraceJson,
    String? coachNote,
  }) async {
    if (!{'accepted', 'rejected', 'modified'}.contains(decision)) {
      throw ArgumentError('قرار المدرب غير صحيح');
    }
    if (decision == 'modified' && (coachNote == null || coachNote.trim().isEmpty)) {
      throw ArgumentError('يجب توثيق سبب تعديل توصية المحرك');
    }
    if (!outputScore.isFinite) throw ArgumentError('درجة التوصية غير صالحة');
    final db = await database;
    final links = await db.rawQuery('''
      SELECT COUNT(*) AS n FROM training_load_records
      WHERE athlete_id = ? AND session_id = ?
    ''', [athleteId, sessionId]);
    if ((links.first['n'] as int? ?? 0) == 0) {
      throw StateError('لا يوجد سجل حمل مرتبط بهذه التوصية');
    }
    return db.insert('fuzzy_recommendation_decisions', {
      'athlete_id': athleteId,
      'session_id': sessionId,
      'recommendation': recommendation,
      'output_score': outputScore,
      'decision': decision,
      'coach_note': coachNote?.trim(),
      'rule_trace_json': ruleTraceJson,
      'recorded_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> getFuzzyRecommendationDecisions(
      int athleteId, {int limit = 30}) async {
    return (await database).rawQuery('''
      SELECT d.*, s.session_date, s.objective
      FROM fuzzy_recommendation_decisions d
      JOIN training_sessions s ON s.id = d.session_id
      WHERE d.athlete_id = ?
      ORDER BY d.recorded_at DESC, d.id DESC LIMIT ?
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

  /// Returns only measurements explicitly recorded for this exact program.
  Future<List<Map<String, Object?>>> getProgramTestRecords(int programId) async =>
      (await database).rawQuery('''
        SELECT ptr.*, a.name AS athlete_name
        FROM program_test_records ptr
        JOIN athletes a ON a.id = ptr.athlete_id
        WHERE ptr.program_id = ?
        ORDER BY a.name COLLATE NOCASE, ptr.test_name COLLATE NOCASE,
          CASE ptr.measurement_stage WHEN 'pre' THEN 0 ELSE 1 END
      ''', [programId]);

  /// Saves or replaces one stage for a test within a program/athlete pair.
  /// Post measurements require a program-specific baseline for that same test.
  Future<int> saveProgramTestRecord({
    required int programId,
    required int athleteId,
    required String testKey,
    required String testName,
    required String measurementStage,
    required double resultValue,
    required String unit,
    required String direction,
    required String measuredAt,
    String? notes,
  }) async {
    if (testKey.trim().isEmpty || testName.trim().isEmpty || unit.trim().isEmpty) {
      throw ArgumentError('اسم الاختبار ووحدة القياس ومفتاح الاختبار مطلوبة');
    }
    if (!{'pre', 'post'}.contains(measurementStage)) {
      throw ArgumentError('مرحلة القياس غير صحيحة');
    }
    if (!{'higher', 'lower', 'neutral'}.contains(direction)) {
      throw ArgumentError('اتجاه التحسن غير صحيح');
    }
    if (!resultValue.isFinite || resultValue < 0) {
      throw ArgumentError('قيمة القياس يجب أن تكون رقمًا غير سالب');
    }
    final db = await database;
    return db.transaction((txn) async {
      final linked = await txn.query('training_program_athletes',
        columns: ['athlete_id'],
        where: 'program_id = ? AND athlete_id = ?',
        whereArgs: [programId, athleteId], limit: 1);
      if (linked.isEmpty) {
        throw StateError('المصارع غير مرتبط بهذا البرنامج التدريبي');
      }
      if (measurementStage == 'post') {
        final baseline = await txn.query('program_test_records',
          columns: ['id', 'unit', 'direction'],
          where: 'program_id = ? AND athlete_id = ? AND test_key = ? AND measurement_stage = ?',
          whereArgs: [programId, athleteId, testKey.trim(), 'pre'], limit: 1);
        if (baseline.isEmpty) {
          throw StateError('سجل القياس القبلي لهذا الاختبار داخل البرنامج أولاً');
        }
        if (baseline.first['unit']?.toString() != unit.trim()) {
          throw StateError('يجب أن تتطابق وحدة القياس البعدي مع القياس القبلي');
        }
        if (baseline.first['direction']?.toString() != direction) {
          throw StateError('يجب أن يتطابق اتجاه التحسن مع تعريف الاختبار في القياس القبلي');
        }
      }
      final now = DateTime.now().toIso8601String();
      return txn.insert('program_test_records', {
        'program_id': programId,
        'athlete_id': athleteId,
        'test_key': testKey.trim(),
        'test_name': testName.trim(),
        'measurement_stage': measurementStage,
        'result_value': resultValue,
        'unit': unit.trim(),
        'direction': direction,
        'measured_at': measuredAt,
        'notes': notes?.trim(),
        'created_at': now,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }
  /// Registers recently verified wrestling intervention sources at the source level.
  /// These studies are deliberately not linked to exercise catalog rows where
  /// exercise identity or exercise-specific dose is not sufficiently established.
  /// Additive and idempotent: existing sources, exercise records, and coach doses
  /// are never overwritten.
  Future<int> ensureRecentProgramLevelEvidenceSources() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final sources = <Map<String, Object?>>[
      {
        'source_id': 'doi:10.3390/ijerph19159325',
        'title': 'Effect of a Six Week In-Season Training Program on Wrestling-Specific Competitive Performance',
        'authors': 'Lucciano Francino et al.; T. Herrera-Valenzuela',
        'year': 2022,
        'journal': 'International Journal of Environmental Research and Public Health',
        'doi': '10.3390/ijerph19159325',
        'url': 'https://doi.org/10.3390/ijerph19159325',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Exact conditioning prescriptions are reported, but weekly-volume totals conflict across abstract and tables; wrestling-specific drills are not quantified at exercise level.',
        'metadata_json': jsonEncode({
          'population': '13 international-level wrestlers; 7 women; 3 Greco-Roman, 3 Freestyle, 7 Women’s Wrestling.',
          'age': 'Men 20.0 ± 4.6 years; women 20.6 ± 4.5 years; no individual age range.',
          'intervention': 'Six-week in-season/pre-championship multi-component program.',
          'schedule': 'Methods describe morning and afternoon training Monday–Saturday; abstract reports 12 sessions/week and 36 h/week.',
          'conditioning_protocols': {
            'maximal_strength': '5 sets × 2 reps at 90% 1RM; 3 min between sets.',
            'strength_endurance': '4 sets × 12 reps at 60% 1RM; 2 min between sets.',
            'power_weightlifting': '4 sets × 4 reps at 85% 1RM; 3 min rest.',
            'HIIT_short': '6 repetitions of 10 s all-out with 1 min rest.',
            'HIIT_long': '6 repetitions of 1 min at 100% maximal aerobic velocity with 3 min rest.',
            'sprint_intervals': '4 repetitions of 6 s all-out with 3 min rest.',
            'endurance_run': '30 min moderate intensity.'
          },
          'wrestling_session_structure': '20 min warm-up; 145 min central technical/tactical and high-intensity simulation; 15 min cool-down. No exercise-level sets/reps/work-rest are reported for wrestling drills.',
          'reporting_conflicts': [
            'Abstract reports 36 h/week, while Table 1 reports 1,337 min/week in week 1 and 1,227 min/week in week 6.',
            'Table 2 example week totals 1,113 min and does not reconcile with abstract or Table 1.',
            'The 30-min endurance run does not reconcile with weekly minutes in Tables 1–2.',
            'HIIT-long prescribed intervals/rest do not reconcile transparently with the tabled minutes.'
          ],
          'unreported': ['morning-session content','exercise names for strength/power movements','exercise-level progression in sets/reps/intensity','detailed technical/tactical drill doses'],
          'applicability': 'Mixed international-level adult sample; not a youth dose template. Do not infer age-group fit from group mean ages.',
          'source_locations': 'Abstract PDF p. 1; Methods §§2.1–2.3 PDF pp. 2–4; Tables 1–2 PDF p. 3.'
        }),
        'created_at': now,
        'updated_at': now,
      },
      {
        'source_id': 'doi:10.52082/jssm.2024.455',
        'title': 'Comparative Analysis of Adaptive Changes in Immunoendocrine and Physiological Responses to High-Intensity Sprint Interval Training with Progressive and Nonprogressive Loads in Young Wrestlers',
        'authors': 'Kuo Guo, Tianqi Mu',
        'year': 2024,
        'journal': 'Journal of Sports Science and Medicine',
        'volume_issue_pages': '23, 455–464',
        'doi': '10.52082/jssm.2024.455',
        'url': 'https://doi.org/10.52082/jssm.2024.455',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Sprint interval protocol is reproducible at the program level, but distance, surface, and age eligibility range are not reported.',
        'metadata_json': jsonEncode({
          'population': '30 male collegiate national-level freestyle wrestlers; progressive group n=10, non-progressive group n=10, active control n=10.',
          'group_mean_ages': '19.5 ± 0.8 years (progressive); 19.8 ± 0.9 (non-progressive); 19.9 ± 0.6 (control). These are means, not eligibility age ranges.',
          'training_background': 'More than 8 years of wrestling/competitive experience; continuous training for at least 4 years; national-level competition at least twice in preceding year.',
          'protocol': 'Running 5-second all-out efforts; 4 sets; 15 seconds self-paced running/walking after each effort (1:3 work:rest); 3 minutes active rest between sets.',
          'progressive_group': 'Repetitions per set increase weekly over 7 weeks: 6, 7, 8, 9, 10, 11, 12.',
          'nonprogressive_group': '4 sets × 9 repetitions each week for 7 weeks.',
          'frequency': '3 sessions/week, Tuesday/Thursday/Saturday, in addition to wrestling training Monday/Wednesday/Friday.',
          'session_timing': 'The SSIT program is stated as 30 min/session; a 15-min warm-up and 10-min cool-down are also described, but the total timing is not reconciled with intervals and inter-set rests.',
          'unreported': ['sprint distance','running surface','quantified recovery pace','individual age range','participant maturation status'],
          'reporting_conflicts': ['Discussion phrase “36 trials” refers to 4×9 per session; Methods/Table 2 report 756 total trials across the intervention.'],
          'applicability': 'Collegiate national-level near-adult male freestyle wrestlers; do not use as a youth default or as a 5 m/10 m acceleration prescription.',
          'source_locations': 'Participants and Table 1 PDF p. 2; training program and Table 2 PDF p. 4; Discussion PDF p. 8.'
        }),
        'created_at': now,
        'updated_at': now,
      },
      {
        'source_id': 'doi:10.1186/s13102-026-01885-5',
        'title': 'Effects of a 4-week neuromuscular balance training program on knee proprioception, functional performance, and landing errors in national-level female wrestlers: A randomized controlled trial',
        'authors': 'Ebrar Atak, Erdi Kayabınar, Büşra Kayabınar, Z. Sağ, İ. Şahin',
        'year': 2026,
        'journal': 'BMC Sports Science, Medicine and Rehabilitation',
        'doi': '10.1186/s13102-026-01885-5',
        'url': 'https://doi.org/10.1186/s13102-026-01885-5',
        'source_type': 'peer_reviewed_randomized_controlled_trial',
        'peer_reviewed': 1,
        'quality_assessment': 'Full text reviewed. Exercise names and a broad dose are reported, but the paper does not map individual doses to named exercises and does not report rest, quantitative intensity, or progression.',
        'metadata_json': jsonEncode({
          'population': '32 randomized; 22 completed and analyzed (11 per group); female national-level wrestlers.',
          'age': 'Eligibility 16–23 years; analyzed-group means 19.81 ± 1.83 (intervention) and 19.18 ± 1.66 (control).',
          'training_background': 'At least 5 years licensed wrestling experience; competed at national level in preceding two seasons.',
          'style': 'Not reported.',
          'exercises': ['single-leg stance','mini squat','dynamic lunge','lateral step movements','wall sit','drop jump','single-leg hop','double-leg broad jump'],
          'equipment_and_variations': ['balance pad','TheraBand','mini-trampoline','eyes-closed balance tasks','low-level reactive balance'],
          'program_dose': '2 sets of 5 repetitions or 30–60 seconds per set depending on exercise type; 3 days/week for 4 weeks (12 sessions); approximately 30 min/session.',
          'unreported': ['exercise-specific allocation of 5 reps versus 30–60 s','rest intervals','quantitative intensity','week-by-week progression','wrestling style','usual wrestling training volume'],
          'supervision': 'Technique was initially demonstrated and verified under supervision; athletes then completed the program independently with telephone follow-up.',
          'applicability': 'Female national-level older-adolescent/adult sample; style unspecified. Do not classify all participants into a single youth category or assign the generic dose to every named exercise.',
          'source_locations': 'Participants PDF pp. 3–4; exercise intervention PDF p. 5; Table 1 PDF p. 6.'
        }),
        'created_at': now,
        'updated_at': now,
      },
      {
        'source_id': 'doi:10.5604/01.3001.0054.6754',
        'title': 'The effect of Wrestling+ warm-up program on balance and proprioception of adolescent wrestlers',
        'authors': 'Saleh Esmailnezhad, H. Daneshmandi, Nader Samami, B. Mirzaei',
        'year': 2024,
        'journal': 'Journal of Kinesiology and Exercise Sciences',
        'doi': '10.5604/01.3001.0054.6754',
        'url': 'https://doi.org/10.5604/01.3001.0054.6754',
        'source_type': 'peer_reviewed_intervention_study',
        'peer_reviewed': 1,
        'quality_assessment': 'Abstract-level evidence only in current retrieval; no PDF available. Store program frequency/duration only; no exercise-level dose is imported.',
        'metadata_json': jsonEncode({
          'population': '24 adolescent freestyle wrestlers; experimental n=12, control n=12; mean age 15.8 ± 0.8 years.',
          'intervention': 'Wrestling+ warm-up compared with routine warm-up.',
          'program_dose': '3 sessions/week for 8 weeks.',
          'outcomes': ['static balance','dynamic balance','knee proprioception','ankle proprioception'],
          'unreported': ['exercise sequence','sets','repetitions','warm-up duration','rest','intensity','progression'],
          'applicability': 'Adolescent freestyle sample; retain as program-level evidence only until full text is obtained.'
        }),
        'created_at': now,
        'updated_at': now,
      },
      {
        'source_id': 'doi:10.1177/17479541251346725',
        'title': 'Effects of core stabilization exercises on trunk muscle strength, upper extremity performance, and balance in female wrestlers: A randomized controlled trial',
        'authors': 'Merve Turgut, E. Atici, Gamze Aydın',
        'year': 2025,
        'journal': 'International Journal of Sports Science & Coaching',
        'doi': '10.1177/17479541251346725',
        'url': 'https://doi.org/10.1177/17479541251346725',
        'source_type': 'peer_reviewed_randomized_controlled_trial',
        'peer_reviewed': 1,
        'quality_assessment': 'Abstract and prior methods extraction support a progressive core-stabilization program schedule; detailed exercise-level dose remains unavailable in current PDF retrieval.',
        'metadata_json': jsonEncode({
          'population': '20 female wrestlers; mean age 17.5 ± 2.16 years; core stabilization group n=10, control n=10.',
          'style': 'Not reported in available source record.',
          'intervention': 'Progressive core-stabilization program added to regular wrestling training.',
          'program_dose': '30 minutes/session; 3 days/week; 6 weeks.',
          'exercise_dose': 'Specific exercise names, sets/repetitions/holds, rest, and week-by-week progression not verified in accessible full text; do not create exercise-specific dose records.',
          'outcomes': ['trunk flexion strength','medicine-ball throw','closed kinetic chain upper-extremity test','upper-extremity Y-balance','functional reach'],
          'limitations': 'Mean age is not an age eligibility range; style and training age are not reported.'
        }),
        'created_at': now,
        'updated_at': now,
      },
    ];
    var inserted = 0;
    await db.transaction((txn) async {
      for (final source in sources) {
        final existing = await txn.query(
          'exercise_evidence_sources',
          columns: ['source_id'],
          where: 'source_id = ?',
          whereArgs: [source['source_id']],
          limit: 1,
        );
        if (existing.isNotEmpty) continue;
        await txn.insert(
          'exercise_evidence_sources',
          source,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        inserted++;
      }
    });
    return inserted;
  }

  /// Adds first-pass age suitability and scientifically inferred resistance doses
  /// for the first 16 general-strength catalog movements. This is additive:
  /// no exercise row, coach dose, or existing evidence record is overwritten.
  Future<int> ensureYouthResistanceInferenceBatchV1() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    const sourceId = 'doi:10.1542/peds.2020-1011';
    await db.insert('exercise_evidence_sources', {
      'source_id': sourceId,
      'title': 'Resistance Training for Children and Adolescents',
      'authors': 'Stricker, P. R., Faigenbaum, A. D., McCambridge, T. M., et al.',
      'year': 2020,
      'journal': 'Pediatrics',
      'volume_issue_pages': '145(6), e20201011',
      'doi': '10.1542/peds.2020-1011',
      'url': 'https://doi.org/10.1542/peds.2020-1011',
      'source_type': 'clinical_report_and_evidence_review',
      'peer_reviewed': 1,
      'quality_assessment': 'AAP clinical report. Supports youth resistance-training principles and broad novice progressions; it does not prescribe the exact WAC catalog exercises. All linked doses are therefore scientifically_inferred, not direct protocols.',
      'metadata_json': jsonEncode({
        'population': 'Children and adolescents; guidance is individualized by training experience, technical competence, maturity, and supervision.',
        'reported_guidance': {
          'novice': '1–2 sets × 8–12 repetitions with low resistance (approximately ≤60% 1RM), emphasizing technique.',
          'progression': 'Increase resistance gradually, commonly 5–10%, only after technique is competent.',
          'more_experienced': '2–4 sets × 6–12 repetitions may be appropriate with demonstrated technical competence and qualified supervision.',
          'rest': 'Approximately 1 minute for beginners; 2–3 minutes for higher-intensity or demanding multi-joint work.'
        },
        'not_reported': ['exercise-specific WAC movement prescriptions','individual biological maturation thresholds','universal age cutoffs for each movement'],
        'applicability_limit': 'General youth resistance-training guidance only. Does not establish wrestling-specific dose or prove an identical dose for every movement.'
      }),
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    const movementKeys = <String>[
      'WAC-EX-001','WAC-EX-002','WAC-EX-003','WAC-EX-004',
      'WAC-EX-005','WAC-EX-006','WAC-EX-007','WAC-EX-008',
      'WAC-EX-009','WAC-EX-010','WAC-EX-011','WAC-EX-012',
      'WAC-EX-013','WAC-EX-014','WAC-EX-015','WAC-EX-016'
    ];
    const names = <String>[
      'قرفصاء الكأس','قرفصاء انقسامية ثابتة','اندفاع خلفي متبادل','اندفاع جانبي مضبوط',
      'صعود صندوق منخفض','مفصل الورك بالدمبل','رفعة رومانية أحادية الرجل','رفع الحوض الأرضي',
      'رفع الحوض برجل واحدة','رفع السمانة واقفًا','ضغط أرضي','ضغط مائل على صندوق',
      'سحب أفقي بالجسم','سحب مطاطي للظهر','سحب الوجه بالمطاط','دوران خارجي للكتف'
    ];
    const suitability = <Map<String, String>>[
      {'key':'WAC-EX-001','age':'براعم','status':'مناسب بشروط','levels':'مبتدئ ومتوسط؛ المتقدم بعد إتقان الحركة','pre':'تعليم نمط القرفصاء دون حمل أولًا؛ حمل خفيف قابل للتحكم وإشراف مباشر.','reg':'قرفصاء وزن الجسم إلى صندوق ثابت ومدى مريح.','prog':'زيادة طفيفة في المقاومة فقط مع ثبات الجذع والركبتين.','why':'حركة متعددة المفاصل؛ ملائمة مبدئيًا مع خفض الحمل وتعليم التقنية.'},
      {'key':'WAC-EX-001','age':'ناشئين','status':'مناسب','levels':'جميع المستويات مع معايرة المقاومة والخبرة','pre':'إتقان القرفصاء والتحكم في الجذع والركبة.','reg':'قرفصاء وزن الجسم أو حمل أخف.','prog':'زيادة المقاومة تدريجيًا بعد تحقق التقنية.','why':'نمط مقاومة أساسي قابل للتدرج وفق الكفاءة والنضج.'},
      {'key':'WAC-EX-002','age':'براعم','status':'مناسب بشروط','levels':'مبتدئ ومتوسط؛ المتقدم عند ثبات الاتزان','pre':'اتزان أساسي ومحاذاة الركبة والحوض؛ دون حمل خارجي أولًا.','reg':'تقليل مدى الحركة أو الاستناد لدعم ثابت.','prog':'زيادة المدى قبل إضافة مقاومة.','why':'تحدي أحادي/متدرج؛ الأولوية للاتزان والمحاذاة.'},
      {'key':'WAC-EX-002','age':'ناشئين','status':'مناسب','levels':'جميع المستويات؛ الحمل الخارجي بعد إتقان وزن الجسم','pre':'تحكم في الركبة والحوض والقدم.','reg':'مدى أقصر أو دعم ثابت.','prog':'مقاومة خفيفة ثم زيادة تدريجية.','why':'نمط قوة للطرف السفلي يمكن تدرجه دون افتراض عمر بيولوجي.'},
      {'key':'WAC-EX-003','age':'براعم','status':'مناسب بشروط','levels':'مبتدئ ومتوسط؛ المتقدم مع اتزان جيد','pre':'خطوة خلفية متحكم بها ومحاذاة سليمة.','reg':'اندفاع قصير المدى أو دعم ثابت.','prog':'زيادة المدى ثم التكرارات قبل المقاومة.','why':'مهمة ديناميكية تتطلب تنسيقًا واتزانًا؛ يبدأ بوزن الجسم.'},
      {'key':'WAC-EX-003','age':'ناشئين','status':'مناسب','levels':'جميع المستويات وفق جودة الأداء','pre':'ثبات الجذع ومحاذاة الركبة.','reg':'تقليل المدى والسرعة.','prog':'زيادة المدى أو مقاومة خفيفة تدريجيًا.','why':'حركة أساسية للطرف السفلي قابلة للتدرج.'},
      {'key':'WAC-EX-004','age':'براعم','status':'مناسب بشروط','levels':'مبتدئ ومتوسط؛ المتقدم مع تحكم جانبي','pre':'مدى جانبي صغير مع ثبات القدم والركبة.','reg':'نقل وزن جانبي محدود دون ثني عميق.','prog':'زيادة المدى تدريجيًا مع ثبات الركبة.','why':'الحركة الجانبية تتطلب تحكمًا؛ لا تفرض مدى عميقًا.'},
      {'key':'WAC-EX-004','age':'ناشئين','status':'مناسب','levels':'جميع المستويات حسب الحركة وجودة المحاذاة','pre':'القدرة على التحكم في نقل الوزن جانبيًا.','reg':'مدى أقصر ووزن الجسم.','prog':'زيادة المدى ثم مقاومة خفيفة.','why':'نمط قوة جانبي يمكن تعديله حسب الكفاءة.'},
      {'key':'WAC-EX-005','age':'براعم','status':'مناسب بشروط','levels':'مبتدئ ومتوسط؛ المتقدم بعد إتقان الصعود والنزول','pre':'منصة منخفضة ثابتة ومساحة آمنة وإشراف.','reg':'درجة أقل أو صعود دون منصة.','prog':'زيادة ارتفاع المنصة بحذر فقط عند ثبات الهبوط والنزول.','why':'الارتفاع والاتزان يحددان الملاءمة أكثر من اسم الفئة العمرية.'},
      {'key':'WAC-EX-005','age':'ناشئين','status':'مناسب','levels':'جميع المستويات مع ارتفاع منخفض أولًا','pre':'تحكم كامل في الصعود والنزول.','reg':'منصة أقل ارتفاعًا.','prog':'زيادة الحمل أو الارتفاع تدريجيًا دون فقد السيطرة.','why':'حركة وظيفية قابلة للتدرج مع ضبط ارتفاع المنصة.'},
      {'key':'WAC-EX-006','age':'براعم','status':'مناسب بشروط','levels':'مبتدئ ومتوسط؛ دون حمل أو حمل تعليمي خفيف','pre':'إتقان مفصل الورك بظهر محايد قبل استخدام الدمبل.','reg':'تعليم مفصل الورك بعصا/دون حمل.','prog':'حمل خفيف فقط بعد ثبات النمط.','why':'مفصل الورك يحتاج تعليمًا فنيًا؛ لا يبدأ بحمل مرتفع.'},
      {'key':'WAC-EX-006','age':'ناشئين','status':'مناسب بشروط','levels':'متوسط ومتقدم بعد الكفاءة الفنية؛ المبتدئ دون حمل','pre':'إتقان مفصل الورك والتحكم في العمود الفقري.','reg':'مفصل الورك دون حمل أو بحمل تعليمي خفيف.','prog':'زيادة المقاومة تدريجيًا بعد ثبات التقنية.','why':'مناسب عند كفاءة الحركة؛ لا يستند الحكم إلى العمر وحده.'},
      {'key':'WAC-EX-007','age':'براعم','status':'مناسب بشروط','levels':'متوسط ومتقدم فقط بعد اتزان أحادي جيد؛ وإلا يستخدم التراجع','pre':'اتزان أحادي الطرف وتحكم بالحوض؛ لا حمل خارجي أولًا.','reg':'مفصل الورك ثنائي الطرف أو لمس دعم ثابت.','prog':'مدى أكبر ثم حمل خفيف جدًا عند الإتقان.','why':'التحدي الأساسي هو الاتزان والتحكم؛ لا يقدم كخيار مبتدئ افتراضي.'},
      {'key':'WAC-EX-007','age':'ناشئين','status':'مناسب بشروط','levels':'متوسط ومتقدم بعد إتقان النمط؛ المبتدئ يستخدم التراجع','pre':'اتزان أحادي وتحكم بالحوض والظهر.','reg':'مفصل الورك ثنائي الطرف.','prog':'زيادة مدى الحركة ثم مقاومة خفيفة.','why':'يتطلب تحكمًا أحاديًا؛ مستوى الخبرة شرط أساسي.'},
      {'key':'WAC-EX-008','age':'براعم','status':'مناسب','levels':'جميع المستويات','pre':'أداء على بساط مع مدى مريح وتنفس طبيعي.','reg':'مدى أقصر.','prog':'زيادة زمن الثبات أو التكرارات دون ألم.','why':'حركة أرضية منخفضة التعقيد نسبيًا.'},
      {'key':'WAC-EX-008','age':'ناشئين','status':'مناسب','levels':'جميع المستويات','pre':'تحكم في الحوض والجذع.','reg':'مدى أقصر.','prog':'تدرج في التكرارات أو مقاومة بسيطة بعد الإتقان.','why':'حركة أساسية قابلة للتدرج.'},
      {'key':'WAC-EX-009','age':'براعم','status':'مناسب بشروط','levels':'متوسط ومتقدم بعد ثبات الحوض؛ المبتدئ يستخدم النسخة الثنائية','pre':'تحكم بالحوض وعدم الدوران؛ دون حمل.','reg':'رفع الحوض بالرجلين.','prog':'زيادة التكرارات بعد ثبات الحوض.','why':'النسخة الأحادية أصعب اتزانيًا من النسخة الثنائية.'},
      {'key':'WAC-EX-009','age':'ناشئين','status':'مناسب بشروط','levels':'متوسط ومتقدم بعد إتقان النسخة الثنائية','pre':'ثبات الحوض والجذع خلال الحركة.','reg':'رفع الحوض بالرجلين.','prog':'زيادة التكرارات أو زمن التحكم تدريجيًا.','why':'يتطلب تحكمًا أحاديًا ولا يناسب المبتدئ تلقائيًا.'},
      {'key':'WAC-EX-010','age':'براعم','status':'مناسب','levels':'جميع المستويات؛ وزن الجسم أولًا','pre':'مدى مريح وتوازن ثابت.','reg':'رفع الكعبين على أرض مستوية مع دعم.','prog':'زيادة التكرارات أو المدى تدريجيًا.','why':'حركة بسيطة نسبيًا ويمكن ضبطها بوزن الجسم.'},
      {'key':'WAC-EX-010','age':'ناشئين','status':'مناسب','levels':'جميع المستويات؛ المقاومة الخارجية عند الحاجة','pre':'تحكم كامل في الصعود والنزول.','reg':'أرض مستوية ودعم ثابت.','prog':'إضافة مقاومة خفيفة بعد الإتقان.','why':'حركة أساسية منخفضة التعقيد نسبيًا.'},
      {'key':'WAC-EX-011','age':'براعم','status':'مناسب بشروط','levels':'حسب القدرة؛ المبتدئ يبدأ بضغط مائل','pre':'ثبات الجذع والكتف دون ألم.','reg':'ضغط مائل على سطح ثابت أو ضغط على الركبتين عند الحاجة.','prog':'خفض ارتفاع السطح ثم الضغط الأرضي الكامل.','why':'القدرة النسبية لوزن الجسم تختلف بين اللاعبين؛ يجب تعديل الرافعة.'},
      {'key':'WAC-EX-011','age':'ناشئين','status':'مناسب','levels':'جميع المستويات وفق القدرة؛ المبتدئ يبدأ بنسخة مائلة','pre':'محاذاة الجذع والكتف دون ألم.','reg':'ضغط مائل.','prog':'الضغط الكامل ثم تدرج محدود عند إتقان التقنية.','why':'يمكن معايرة الصعوبة بتغيير زاوية الجسم.'},
      {'key':'WAC-EX-012','age':'براعم','status':'مناسب','levels':'جميع المستويات؛ ارتفاع السطح يضبط الصعوبة','pre':'سطح ثابت غير قابل للانزلاق.','reg':'رفع السطح لتقليل الحمل النسبي.','prog':'خفض السطح تدريجيًا مع ثبات الجذع.','why':'نسخة قابلة للمعايرة ومناسبة لتعلم الضغط.'},
      {'key':'WAC-EX-012','age':'ناشئين','status':'مناسب','levels':'جميع المستويات؛ خفض الارتفاع تدريجيًا','pre':'التحكم في الجذع والكتف.','reg':'زيادة ارتفاع السطح.','prog':'خفض الارتفاع ثم الانتقال للضغط الأرضي.','why':'تسمح بتدرج الحمل النسبي عبر زاوية الجسم.'},
      {'key':'WAC-EX-013','age':'براعم','status':'مناسب بشروط','levels':'متوسط ومتقدم مع إشراف؛ المبتدئ يبدأ بسحب مطاطي','pre':'عارضة مثبتة وآمنة وقدرة على التحكم في وزن الجسم.','reg':'سحب مطاطي أو وضع جسم أكثر عمودية.','prog':'تغيير زاوية الجسم تدريجيًا.','why':'القدرة على سحب وزن الجسم قد تكون محدِّدًا كبيرًا.'},
      {'key':'WAC-EX-013','age':'ناشئين','status':'مناسب بشروط','levels':'متوسط ومتقدم بعد إتقان السحب؛ المبتدئ يستخدم المطاط','pre':'عارضة ثابتة وفحص سلامة نقطة التثبيت.','reg':'سحب مطاطي أو زاوية أكثر عمودية.','prog':'زيادة الميل تدريجيًا دون فقد السيطرة.','why':'يتطلب قوة نسبية وتجهيزًا آمنًا.'},
      {'key':'WAC-EX-014','age':'براعم','status':'مناسب','levels':'جميع المستويات بمقاومة مطاطية خفيفة','pre':'مطاط سليم ومثبت بإحكام؛ مقاومة خفيفة.','reg':'تقليل شد المطاط أو مدى الحركة.','prog':'زيادة الشد تدريجيًا مع ثبات الكتف.','why':'مقاومة قابلة للضبط ومناسبة للتعلم الحركي.'},
      {'key':'WAC-EX-014','age':'ناشئين','status':'مناسب','levels':'جميع المستويات؛ مقاومة متدرجة','pre':'تحكم في لوحي الكتف دون ألم.','reg':'مطاط أخف.','prog':'زيادة الشد تدريجيًا.','why':'حركة سحب بسيطة نسبيًا مع إمكانية ضبط المقاومة.'},
      {'key':'WAC-EX-015','age':'براعم','status':'مناسب بشروط','levels':'جميع المستويات بمطاط خفيف ومدى غير مؤلم','pre':'تجنب شد المطاط باتجاه العينين؛ تثبيت آمن وإشراف.','reg':'سحب مطاطي منخفض باتجاه أعلى الصدر.','prog':'زيادة الشد قليلًا فقط مع بقاء الكتف مرتاحًا.','why':'قرب مسار المطاط من الوجه يتطلب ضبطًا خاصًا للسلامة.'},
      {'key':'WAC-EX-015','age':'ناشئين','status':'مناسب بشروط','levels':'جميع المستويات بمقاومة خفيفة وإشراف','pre':'تثبيت المطاط بعيدًا عن مسار العينين.','reg':'سحب مطاطي منخفض.','prog':'زيادة المقاومة تدريجيًا دون ألم.','why':'يقبل مع احتياطات تثبيت ومسار المطاط.'},
      {'key':'WAC-EX-016','age':'براعم','status':'مناسب بشروط','levels':'جميع المستويات بمقاومة خفيفة جدًا ومدى مريح','pre':'المرفق بجانب الجسم؛ لا ألم أو تعويض بالجذع.','reg':'مدى أقصر ومقاومة أقل.','prog':'زيادة الشد تدريجيًا مع ثبات المرفق.','why':'تمرين موضعي منخفض الحمل؛ يتوقف عند ألم الكتف.'},
      {'key':'WAC-EX-016','age':'ناشئين','status':'مناسب','levels':'جميع المستويات بمقاومة خفيفة مضبوطة','pre':'التحكم في المرفق والكتف.','reg':'تقليل المقاومة والمدى.','prog':'زيادة الشد تدريجيًا دون تعويض.','why':'مناسب للتقوية الموضعية عند غياب الألم.'}
    ];

    var insertedSuitability = 0;
    var insertedDoses = 0;
    await db.transaction((txn) async {
      for (final item in suitability) {
        final exerciseRows = await txn.query('exercise_library',
          columns: ['id'], where: 'catalog_key = ?', whereArgs: [item['key']], limit: 1);
        if (exerciseRows.isEmpty) continue;
        final exerciseId = exerciseRows.first['id'] as int;
        final key = '${item['key']}:${item['age']}:suitability:v1';
        final existing = await txn.query('exercise_population_suitability',
          columns: ['id'], where: 'suitability_key = ?', whereArgs: [key], limit: 1);
        if (existing.isNotEmpty) continue;
        await txn.insert('exercise_population_suitability', {
          'suitability_key': key,
          'exercise_id': exerciseId,
          'age_group': item['age'],
          'suitability_status': item['status'],
          'training_level_guidance': item['levels'],
          'prerequisites': item['pre'],
          'regression_guidance': item['reg'],
          'progression_guidance': item['prog'],
          'rationale': item['why'],
          'evidence_basis': 'scientific_principles_inference',
          'review_status': 'pending_scientific_review',
          'coach_approval_status': 'pending_coach_review',
          'created_at': now,
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        insertedSuitability++;
      }

      for (var i = 0; i < movementKeys.length; i++) {
        final key = movementKeys[i];
        final exerciseRows = await txn.query('exercise_library',
          columns: ['id','exercise_name','recommended_sets','recommended_reps',
            'recommended_work_seconds','recommended_rest_seconds','recommended_intensity','dose_basis'],
          where: 'catalog_key = ?', whereArgs: [key], limit: 1);
        if (exerciseRows.isEmpty) continue;
        final exercise = exerciseRows.first;
        final alreadyHasDose = exercise['recommended_sets'] != null ||
          exercise['recommended_reps'] != null || exercise['recommended_work_seconds'] != null ||
          exercise['recommended_rest_seconds'] != null || exercise['recommended_intensity'] != null ||
          (exercise['dose_basis'] != null && exercise['dose_basis'] != 'not_reported');
        if (alreadyHasDose) continue;
        final evidenceKey = 'youth_resistance_inferred_v1:$key';
        final existing = await txn.query('exercise_dose_evidence',
          columns: ['id'], where: 'evidence_key = ?', whereArgs: [evidenceKey], limit: 1);
        if (existing.isNotEmpty) continue;
        final singleLeg = key == 'WAC-EX-002' || key == 'WAC-EX-003' ||
          key == 'WAC-EX-004' || key == 'WAC-EX-007';
        await txn.insert('exercise_dose_evidence', {
          'evidence_key': evidenceKey,
          'exercise_id': exercise['id'],
          'candidate_exercise_name': names[i],
          'source_id': sourceId,
          'dose_class': 'scientifically_inferred',
          'age_group': 'براعم وناشئون',
          'sex': 'غير محدد',
          'wrestling_style': 'كلاهما',
          'training_level': 'مبتدئ',
          'goal': 'تنمية القوة العضلية العامة مع أولوية إتقان الأداء',
          'sets': 1,
          'reps': singleLeg ? '8–10 لكل جانب' : '8–12',
          'rest_between_sets_seconds': 60,
          'rest_protocol_text': 'راحة أولية تقارب 60 ثانية؛ ترفع إلى 2–3 دقائق عند الحاجة لاستعادة الأداء الفني أو مع الجهد الأعلى.',
          'sets_protocol_text': 'مجموعة إلى مجموعتين؛ يبدأ المبتدئ بمجموعة واحدة وتضاف الثانية فقط مع جودة الأداء والتعافي.',
          'intensity_method': 'مقاومة منخفضة/دون قصوى؛ يوقف التكرار قبل الفشل مع بقاء التقنية سليمة. نسبة 1RM لا تُفترض للتدريبات التي لا يمكن قياس مقاومتها.',
          'frequency_per_week': 2,
          'progression_description': 'لا تزد المقاومة إلا بعد أداء جميع التكرارات بجودة ثابتة في مناسبتين تدريبيتين على الأقل؛ تكون الزيادة صغيرة وتحت إشراف. يمكن إبقاء الجرعة عند مجموعة واحدة إذا لم تتحقق الكفاءة.',
          'execution_protocol': 'تُطبق الجرعة على التدريب المحدد فقط بعد التأكد من مطابقة هوية الحركة. تُضبط المقاومة والمدى وفق اللاعب، ولا تُنقل أرقام الاختبار إلى الجرعة.',
          'source_page': 'PDF pp. 7–8',
          'source_section': 'Resistance training prescription and progression',
          'reported_fields_json': jsonEncode(['general_youth_resistance_training_principles','novice_sets_reps','approximate_rest_guidance','gradual_progression']),
          'derived_fields_json': jsonEncode(['exercise_specific_sets','exercise_specific_repetitions','initial_frequency','technical_intensity_rule','unilateral_repetition_format']),
          'unreported_fields_json': jsonEncode(['dose_for_this_exact_WAC_exercise','wrestling_specific_effect_size','individual_maturation_based_dose','exact_resistance_for_bodyweight_or_band_variants']),
          'applicability_json': jsonEncode({
            'age_groups': ['براعم','ناشئون'],
            'training_levels': ['مبتدئ'],
            'conditions': 'هذه نقطة بدء تحفظية للمبتدئ فقط؛ المتوسط والمتقدم لا يحصلان تلقائيًا على هذه الجرعة، بل تحتاج الجرعة إلى معايرة منفصلة وفق التقنية والخبرة والنضج والاستجابة.',
            'style': ['حرة','رومانية'],
            'sex': 'جميع الجنسين مع فردنة المقاومة؛ المصدر لا يحدد جرعة خاصة بالمصارعة أو الجنس.',
            'restrictions': 'لا تُطبق إذا كان اللاعب لا يتقن الحركة أو لديه ألم/إصابة أو غياب إشراف مناسب.'
          }),
          'limitations': 'جرعة مستنبطة من تقرير عام لتدريب المقاومة لدى الأطفال والمراهقين؛ ليست جرعة منشورة لهذا التمرين بعينه ولا بروتوكولًا خاصًا بالمصارعة. لا تُستخدم كجرعة موحدة لكل الأعمار أو مستويات الخبرة.',
          'safety_constraints': 'إشراف مؤهل، إحماء مناسب، مقاومة منخفضة، إتقان التقنية، عدم التدريب حتى الفشل، وإيقاف الأداء عند الألم أو الدوار أو فقد السيطرة.',
          'inference_rationale': 'استُخدمت مبادئ AAP العامة للمبتدئين (1–2 مجموعة، 8–12 تكرارًا، مقاومة منخفضة، راحة تقارب دقيقة، وتدرج تدريجي) كأساس. اختير الحد الأدنى كبداية، ثم صيغت التكرارات بما يلائم نمط الحركة؛ هذا استدلال تطبيقي وليس نقلًا حرفيًا لجرعة دراسة على هذا التمرين.',
          'review_status': 'pending_scientific_review',
          'coach_approval_status': 'pending_coach_review',
          'created_at': now,
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        insertedDoses++;
      }
    });
    return insertedSuitability + insertedDoses;
  }


  /// Conservative first-pass prescriptions for trunk-control and carry movements.
  /// These are explicitly inferred starting points, not protocols reported by AAP.
  Future<int> ensureYouthTrunkAndCarryInferenceBatchV1() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    const sourceId = 'doi:10.1542/peds.2020-1011';
    const items = <Map<String, Object?>>[
      {'key':'WAC-EX-017','name':'حمل المزارع','ageStatus':'مناسب بشروط','levels':'براعم: مبتدئ/متوسط بحمل خفيف ومسافة قصيرة؛ ناشئون: جميع المستويات مع ضبط الحمل','pre':'المشي دون حمل أولًا، جذع ثابت وخطوات متزنة؛ مسار خالٍ.','reg':'تقليل الحمل والمسافة أو المشي دون حمل.','prog':'زيادة الحمل أو المسافة تدريجيًا، وليس الاثنين معًا.','why':'حمل خارجي أثناء المشي؛ يتطلب اتزانًا وقبضة وقدرة على تثبيت الجذع.','sets':1,'reps':'10–15 مترًا','work':null,'rest':60,'dose':'مجموعة واحدة لمسافة قصيرة كبداية؛ يكرر مرة ثانية فقط عند ثبات الوضع.','intensity':'حمل خفيف يمكن حمله مع وضعية سليمة ودون حبس النفس؛ لا اختبار أقصى.'},
      {'key':'WAC-EX-018','name':'حمل حقيبة أحادي','ageStatus':'مناسب بشروط','levels':'براعم: متوسط/متقدم بعد إتقان الحمل الثنائي؛ ناشئون: متوسط/متقدم مع منع ميل الجذع','pre':'إتقان حمل المزارع الثنائي وعدم ميل الجذع أو الحوض.','reg':'العودة للحمل الثنائي أو تقليل الحمل والمسافة.','prog':'زيادة المسافة أولًا ثم الحمل تدريجيًا مع ثبات الجذع.','why':'عدم تماثل الحمل يزيد متطلبات مقاومة الميل الجانبي؛ يتطلب قاعدة تحكم قبل التدرج.','sets':1,'reps':'8–12 مترًا لكل جانب','work':null,'rest':60,'dose':'مجموعة واحدة قصيرة لكل جانب؛ لا يزاد الحمل قبل ثبات الجذع.','intensity':'حمل خفيف جدًا يسمح بالمشي دون ميل أو تعويض.'},
      {'key':'WAC-EX-019','name':'ثبات البلانك الأمامي','ageStatus':'مناسب','levels':'جميع المستويات مع تعديل الرافعة وزمن الثبات','pre':'محاذاة الرأس والجذع والحوض مع تنفس مستمر.','reg':'بلانك على الركبتين أو على سطح مرتفع.','prog':'زيادة زمن قصير أو خفض الارتكاز تدريجيًا؛ لا يصل للفشل.','why':'ثبات جذع منخفض التعقيد نسبيًا ويمكن ضبطه بتغيير الرافعة والزمن.','sets':1,'reps':'10–20 ثانية','work':20,'rest':45,'dose':'ثبات قصير مع جودة كاملة؛ تنتهي المجموعة قبل اهتزاز واضح أو فقد المحاذاة.','intensity':'جهد منخفض إلى متوسط مع استمرار التنفس وعدم الوصول للفشل.'},
      {'key':'WAC-EX-020','name':'بلانك جانبي','ageStatus':'مناسب بشروط','levels':'براعم: يبدأ بنسخة الركبتين؛ ناشئون: حسب التحكم الجانبي','pre':'تحمل البلانك الأمامي الأساسي وعدم ألم الكتف أو الجذع.','reg':'بلانك جانبي على الركبتين أو زمن أقصر.','prog':'زيادة زمن الثبات قليلًا أو الانتقال للارتكاز على القدمين بعد الإتقان.','why':'يتطلب تحكمًا جانبيًا وحملًا على الكتف؛ تدرج الرافعة أساسي.','sets':1,'reps':'8–15 ثانية لكل جانب','work':15,'rest':45,'dose':'ثبات قصير لكل جانب، مع إنهاء المجموعة عند فقد محاذاة الحوض.','intensity':'جهد منخفض إلى متوسط؛ لا وصول للفشل أو ألم الكتف.'},
      {'key':'WAC-EX-021','name':'Dead bug متبادل','ageStatus':'مناسب','levels':'جميع المستويات مع تقليل مدى الطرفين عند الحاجة','pre':'القدرة على تثبيت الجذع والتنفس أثناء حركة طرف واحد.','reg':'تحريك الذراعين فقط أو الكعب على الأرض بمدى قصير.','prog':'زيادة مدى الطرفين المتعاكسين مع بقاء أسفل الظهر مستقرًا.','why':'تدريب تحكم حركي للجذع بأحمال خارجية منخفضة؛ التدرج عبر مدى الحركة.','sets':1,'reps':'6–8 لكل جانب','work':null,'rest':45,'dose':'مجموعة واحدة من تكرارات بطيئة متحكم بها لكل جانب.','intensity':'تحكم تقني دون إجهاد أقصى؛ يوقف التكرار عند فقد ثبات الجذع.'},
      {'key':'WAC-EX-022','name':'Bird dog متبادل','ageStatus':'مناسب','levels':'جميع المستويات مع زيادة مدى الحركة تدريجيًا','pre':'ثبات الجذع والحوض في وضع الارتكاز الرباعي.','reg':'مد ذراع واحدة أو رجل واحدة فقط.','prog':'زيادة مدى الطرفين المتعاكسين ثم تثبيت قصير دون دوران.','why':'مهمة تحكم مضاد للدوران؛ صعوبتها تضبط بمدى الحركة والرافعة.','sets':1,'reps':'6–8 لكل جانب','work':null,'rest':45,'dose':'مجموعة واحدة من تكرارات بطيئة لكل جانب؛ لا تضاف مقاومة خارجية في البداية.','intensity':'جهد منخفض؛ الأولوية لمنع دوران الحوض والجذع.'},
      {'key':'WAC-EX-023','name':'ثبات الجسم المجوف','ageStatus':'مناسب بشروط','levels':'براعم: نسخة مثنية الركبتين؛ ناشئون: حسب ثبات أسفل الظهر','pre':'القدرة على تثبيت أسفل الظهر دون ألم أو حبس النفس.','reg':'ثبات مثني الركبتين والذراعين بجانب الجسم.','prog':'إبعاد الذراعين أو مد رجل واحدة تدريجيًا قبل مد الطرفين.','why':'رافعة طويلة نسبيًا تزيد متطلبات الجذع؛ النسخة الكاملة ليست نقطة بداية لكل لاعب.','sets':1,'reps':'8–12 ثانية','work':12,'rest':45,'dose':'ثبات قصير بالنسخة التي تحافظ على وضع الظهر؛ ينتهي قبل فقد السيطرة.','intensity':'جهد منخفض إلى متوسط مع تنفس مستمر ودون ألم أسفل الظهر.'}
    ];
    var insertedSuitability = 0;
    var insertedDoses = 0;
    await db.transaction((txn) async {
      for (final item in items) {
        final rows = await txn.query('exercise_library', columns:['id'],
          where:'catalog_key = ?', whereArgs:[item['key']], limit:1);
        if (rows.isEmpty) continue;
        final exerciseId = rows.first['id'] as int;
        for (final age in const ['براعم','ناشئين']) {
          final key = '${item['key']}:$age:suitability:v1';
          final exists = await txn.query('exercise_population_suitability',
            columns:['id'], where:'suitability_key = ?', whereArgs:[key], limit:1);
          if (exists.isNotEmpty) continue;
          final isYoung = age == 'براعم';
          await txn.insert('exercise_population_suitability', {
            'suitability_key':key,'exercise_id':exerciseId,'age_group':age,
            'suitability_status':item['ageStatus'],
            'training_level_guidance':item['levels'],
            'prerequisites':item['pre'],'regression_guidance':item['reg'],
            'progression_guidance':item['prog'],'rationale':item['why'],
            'evidence_basis':'scientific_principles_inference',
            'review_status':'pending_scientific_review',
            'coach_approval_status':'pending_coach_review',
            'created_at':now,'updated_at':now,
          }, conflictAlgorithm:ConflictAlgorithm.ignore);
          insertedSuitability++;
        }
        final evidenceKey = 'youth_trunk_carry_inferred_v1:${item['key']}';
        final exists = await txn.query('exercise_dose_evidence',
          columns:['id'], where:'evidence_key = ?', whereArgs:[evidenceKey], limit:1);
        if (exists.isNotEmpty) continue;
        final existingDose = await txn.query('exercise_library',
          columns:['recommended_sets','recommended_reps','recommended_work_seconds',
            'recommended_rest_seconds','recommended_intensity','dose_basis'],
          where:'id = ?',whereArgs:[exerciseId],limit:1);
        if(existingDose.isEmpty) continue;
        final original = existingDose.first;
        final hasCoachDose = original['recommended_sets'] != null ||
          original['recommended_reps'] != null || original['recommended_work_seconds'] != null ||
          original['recommended_rest_seconds'] != null || original['recommended_intensity'] != null ||
          (original['dose_basis'] != null && original['dose_basis'] != 'not_reported');
        if(hasCoachDose) continue;
        await txn.insert('exercise_dose_evidence', {
          'evidence_key':evidenceKey,'exercise_id':exerciseId,
          'candidate_exercise_name':item['name'],'source_id':sourceId,
          'dose_class':'scientifically_inferred','age_group':'براعم وناشئون',
          'sex':'غير محدد','wrestling_style':'كلاهما','training_level':'مبتدئ',
          'goal':'تحسين التحكم بالجذع أو القدرة على حمل مقاومة خفيفة مع المحافظة على الوضع',
          'sets':item['sets'],'reps':item['reps'],'work_seconds':item['work'],
          'rest_between_sets_seconds':item['rest'],
          'rest_protocol_text':'راحة أولية 45–60 ثانية؛ تمدد إذا لم يستعد اللاعب التحكم والتنفس.',
          'sets_protocol_text':item['dose'],
          'intensity_method':item['intensity'],
          'frequency_per_week':2,
          'progression_description':item['prog'],
          'execution_protocol':item['pre'],
          'reported_fields_json':jsonEncode(['general_youth_resistance_training_principles','supervision_and_technical_competence','gradual_progression']),
          'derived_fields_json':jsonEncode(['movement_specific_set_count','movement_specific_time_or_repetitions','rest_interval','technical_stop_rule']),
          'unreported_fields_json':jsonEncode(['exact_dose_for_this_catalog_movement','wrestling_specific_protocol','individual_maturation_thresholds','optimal_frequency_for_this_exact_movement']),
          'applicability_json':jsonEncode({
            'age_groups':['براعم','ناشئون'],
            'training_levels':['مبتدئ'],
            'conditions':'جرعة بداية استدلالية للمبتدئ فقط؛ لا تُعمم على المتوسط أو المتقدم. ملاءمة التدريب العمرية مسجلة بشكل مستقل لكل فئة.',
            'style':['حرة','رومانية'],'sex':'غير محدد؛ تضبط المقاومة فرديًا.',
            'restrictions':'لا تطبق مع الألم أو ضعف السيطرة أو غياب الإشراف المناسب.'
          }),
          'limitations':'المرجع يدعم مبادئ تدريب المقاومة للشباب ولا يذكر جرعة هذا التدريب بعينه. أزمنة الثبات/المسافة/التكرارات هنا استدلالات محافظة مبنية على متطلبات الحركة وليست جرعات منشورة.',
          'safety_constraints':'إشراف مناسب، تنفس مستمر، إنهاء المجموعة قبل فقد المحاذاة، وإيقاف الأداء عند الألم أو الدوار.',
          'inference_rationale':'استُخدمت مبادئ AAP العامة في الإشراف والتدرج وإتقان التقنية، ثم اختيرت جرعة أولية قصيرة خاصة بطبيعة الحركة. الأرقام الحركية مستنبطة وليست واردة في التقرير.',
          'review_status':'pending_scientific_review','coach_approval_status':'pending_coach_review',
          'created_at':now,'updated_at':now
        }, conflictAlgorithm:ConflictAlgorithm.ignore);
        insertedDoses++;
      }
    });
    return insertedSuitability + insertedDoses;
  }


  /// Adds age-specific, principle-based suitability guidance for power, speed,
  /// agility, coordination and mobility entries. No exercise dose is inferred here.
  Future<int> ensureYouthPowerSpeedMobilitySuitabilityV1() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    const items = <Map<String, String>>[
      {'key':'WAC-EX-024','status':'مناسب بشروط','levels':'براعم: جميع المستويات بكرات خفيفة جدًا وتقنية صحيحة؛ ناشئون: جميع المستويات وفق التحكم','pre':'كرة خفيفة مناسبة للحجم والقوة، مساحة خالية، استقبال آمن، وعدم ألم الكتف.','reg':'دفع الكرة من مسافة قصيرة أو دون رمي سريع.','prog':'زيادة سرعة الرمي أو المسافة تدريجيًا، لا وزن الكرة وسرعتها معًا.','why':'الرمي السريع يحتاج اختيار كرة خفيفة وضبط مسارها؛ لا تُستخدم كرة ثقيلة لتعويض ضعف الأداء.'},
      {'key':'WAC-EX-025','status':'مناسب بشروط','levels':'براعم: متوسط/متقدم بعد إتقان دوران الجذع؛ ناشئون: جميع المستويات مع حمل خفيف','pre':'تعلم دوران متناسق من القدمين والحوض والجذع دون فرط دوران قطني.','reg':'دوران بطيء دون كرة أو رمية قصيرة بكرة خفيفة.','prog':'زيادة سرعة الحركة أو المسافة تدريجيًا بعد ثبات التحكم.','why':'الدوران السريع يتطلب تنسيقًا بين الحوض والجذع؛ الحمل والسرعة يضبطان بصورة منفصلة.'},
      {'key':'WAC-EX-026','status':'مناسب بشروط','levels':'براعم: متوسط/متقدم مع كرة خفيفة ومساحة آمنة؛ ناشئون: جميع المستويات بعد تعليم الاستقبال','pre':'مساحة علوية خالية، كرة خفيفة، قدرة على استقبال الكرة دون تقوس مفرط أو ألم كتف.','reg':'رفع وخفض الكرة بتحكم دون قذف أو استخدام رمية أمامية.','prog':'زيادة سرعة الرمي تدريجيًا مع الحفاظ على مسار آمن.','why':'مسار الكرة العلوي ومتطلبات الاستقبال يجعلان الإشراف والمساحة والحمولة عوامل حاسمة.'},
      {'key':'WAC-EX-027','status':'مناسب بشروط','levels':'براعم: قفز منخفض السعة بعد إتقان الهبوط؛ ناشئون: جميع المستويات مع تدرج السعة','pre':'إتقان القرفصاء والهبوط الثنائي الهادئ ومحاذاة الركبة والقدم.','reg':'قرفصاء إلى ارتفاع القدمين دون قفز أو قفز منخفض جدًا.','prog':'زيادة جودة وسرعة الدفع قبل زيادة ارتفاع القفز أو تكراراته.','why':'الوثب يتطلب امتصاص قوة الهبوط؛ يبدأ منخفض السعة ولا يكرر عند تدهور الهبوط.'},
      {'key':'WAC-EX-028','status':'مناسب بشروط','levels':'براعم: وثب أفقي قصير بعد إتقان الهبوط؛ ناشئون: جميع المستويات مع زيادة المسافة تدريجيًا','pre':'هبوط ثنائي متزن مع ثني الوركين والركبتين وثبات القدمين.','reg':'قفزة أفقية قصيرة أو تدريب الهبوط من ارتفاع الأرض.','prog':'زيادة المسافة تدريجيًا مع المحافظة على هبوط ثابت.','why':'المسافة الأكبر ترفع متطلبات القوة والهبوط؛ لا يُطلب أقصى مدى قبل الإتقان.'},
      {'key':'WAC-EX-029','status':'مناسب بشروط','levels':'براعم: متقدم فقط بعد اتزان وهبوط أحادي ثابت؛ ناشئون: متوسط/متقدم بعد إتقان الهبوط الأحادي','pre':'قوة وتحكم أحادي الطرف، ثبات الركبة والحوض، سطح غير زلق.','reg':'نقل وزن جانبي دون قفز أو وثب جانبي ثنائي الطرف.','prog':'زيادة مسافة الوثب أو سرعة التكرار تدريجيًا، مع تثبيت الهبوط بين المحاولات.','why':'الوثب الأحادي الجانبي يتطلب امتصاص قوة أحاديًا وتحكمًا عاليًا؛ ليس تدريبًا ابتدائيًا افتراضيًا.'},
      {'key':'WAC-EX-030','status':'مناسب بشروط','levels':'جميع المستويات مع تعديل مدة القفز والإيقاع؛ يبدأ المبتدئ دون سرعة عالية','pre':'حبل بطول مناسب وأرضية غير زلقة وقدرة على القفز والهبوط بخفة.','reg':'قفزات صغيرة دون حبل أو تناوب خطوات منخفضة.','prog':'زيادة مدة العمل أو تعقيد الإيقاع تدريجيًا وليس كليهما معًا.','why':'تكرار القفز يرفع الحمل المتكرر على الطرف السفلي؛ المدة والإيقاع يضبطان حسب الاستجابة.'},
      {'key':'WAC-EX-031','status':'مناسب بشروط','levels':'براعم: جميع المستويات بتسارع متدرج ومسافة قصيرة؛ ناشئون: جميع المستويات مع جودة الانطلاق','pre':'إحماء ديناميكي، سطح آمن، مساحة تباطؤ بعد خط النهاية.','reg':'انطلاقات دون قصوى لمسافة أقصر أو من وضع قائم.','prog':'رفع سرعة الانطلاق تدريجيًا مع راحة كافية تمنع تدهور الأداء.','why':'العدو السريع يتطلب جاهزية وإحماء وتباطؤًا آمنًا؛ لا يستخدم كاختبار أقصى متكرر.'},
      {'key':'WAC-EX-032','status':'مناسب بشروط','levels':'براعم: مبتدئ/متوسط بسرعة متدرجة؛ ناشئون: جميع المستويات وفق جودة التسارع','pre':'إتقان الانطلاق والتسارع والتباطؤ مع مساحة آمنة.','reg':'عدو 5 أمتار أو انطلاق بسرعة دون قصوى.','prog':'زيادة سرعة التسارع أو المسافة تدريجيًا مع راحة كافية.','why':'المسافة الأطول تسمح بتراكم السرعة؛ يجب ضبطها حسب التقنية والعمر البيولوجي والقدرة.'},
      {'key':'WAC-EX-033','status':'مناسب بشروط','levels':'براعم: مسار واسع وسرعة منخفضة؛ ناشئون: جميع المستويات مع زيادة حدة التغيير تدريجيًا','pre':'إتقان الجري والتوقف وتغيير الاتجاه مع خفض مركز الثقل.','reg':'مسار واسع وأقماع متباعدة دون سباق.','prog':'تقليل المسافة بين الأقماع أو زيادة سرعة القرار تدريجيًا.','why':'تغيير الاتجاه عالي السرعة يحتاج تحكمًا في الفرملة والركبة؛ يبدأ مخططًا وبطيئًا.'},
      {'key':'WAC-EX-034','status':'مناسب بشروط','levels':'براعم: مسافة قصيرة ودوران واسع؛ ناشئون: جميع المستويات مع ضبط سرعة الدوران','pre':'إتقان التوقف والدوران دون انزلاق أو انهيار الركبة للداخل.','reg':'مسافة أقصر ودوران بطيء حول علامة عريضة.','prog':'زيادة سرعة الدوران أو عدد التغييرات تدريجيًا.','why':'تكرار الانطلاق والتوقف يرفع الحمل الميكانيكي؛ جودة الفرملة شرط للتدرج.'},
      {'key':'WAC-EX-035','status':'مناسب','levels':'جميع المستويات؛ تعقيد الإشارات يزداد مع الخبرة','pre':'فهم الإشارة البصرية والقدرة على الانطلاق والتوقف الآمن.','reg':'إشارة واحدة واتجاه واحد بسرعة منخفضة.','prog':'زيادة عدم التوقع أو تعدد الخيارات تدريجيًا دون ازدحام أو اصطدام.','why':'يمكن ضبط صعوبة القرار بتغيير عدد الإشارات والاختيارات دون فرض سرعة قصوى.'},
      {'key':'WAC-EX-036','status':'مناسب بشروط','levels':'براعم: مسافات قصيرة مع فترات راحة؛ ناشئون: جميع المستويات حسب تحمل الرسغ والكتف','pre':'تحمل وضع الارتكاز على اليدين، مساحة مبطنة، وعدم ألم الرسغ أو الكتف.','reg':'زحف قصير مع الركبتين أقرب للأرض أو ثبات رباعي الأطراف.','prog':'زيادة المسافة أو تعقيد الاتجاه تدريجيًا.','why':'يحمل وزن الجسم على الأطراف العلوية؛ المدى والمدة يحددان حسب تحمل المفاصل.'},
      {'key':'WAC-EX-037','status':'مناسب بشروط','levels':'براعم: مسافة قصيرة ومدى محدود؛ ناشئون: جميع المستويات مع مراقبة الكتف والرسغ','pre':'تحمل وضع الارتكاز الخلفي على اليدين والقدمين دون ألم.','reg':'رفع الحوض والثبات لثوانٍ أو خطوات قليلة.','prog':'زيادة المسافة تدريجيًا مع المحافظة على ثبات الكتف والحوض.','why':'الارتكاز الخلفي يضع حملًا على الكتف والرسغ؛ يوقف عند الألم أو فقد السيطرة.'},
      {'key':'WAC-EX-038','status':'مناسب','levels':'جميع المستويات؛ صعوبة الوصول للنقاط تتدرج حسب الاتزان','pre':'القدرة على الوقوف الآمن على قدم واحدة قرب دعم ثابت عند الحاجة.','reg':'اتزان ثنائي أو أحادي مع دعم اليد.','prog':'زيادة مدى الوصول أو تغيير اتجاه النقاط تدريجيًا.','why':'مهمة اتزان قابلة للمعايرة بالمدى والدعم دون أحمال خارجية.'},
      {'key':'WAC-EX-039','status':'مناسب','levels':'جميع المستويات ضمن مدى مريح ودون دفع قسري','pre':'حركة صدرية مريحة مع ثبات نسبي للحوض ودون ألم.','reg':'مدى دوران أصغر مع دعم الذراعين.','prog':'زيادة المدى النشط تدريجيًا دون ضغط خارجي أو ألم.','why':'حركة مرونة نشطة منخفضة الحمل؛ لا ينبغي تحويلها إلى دوران قسري.'},
      {'key':'WAC-EX-040','status':'مناسب','levels':'جميع المستويات ضمن مدى الكاحل المتاح ودون رفع الكعب','pre':'القدم ثابتة والكعب على الأرض والركبة تتبع اتجاه أصابع القدم.','reg':'تقليل مدى تقدم الركبة أو الاقتراب من الحائط.','prog':'زيادة المدى تدريجيًا مع ثبات الكعب والمحاذاة.','why':'حركة مفصلية مضبوطة يمكن تكييفها وفق مدى الحركة الفردي.'}
    ];
    var inserted = 0;
    await db.transaction((txn) async {
      for (final item in items) {
        final rows = await txn.query('exercise_library', columns:['id'],
          where:'catalog_key = ?', whereArgs:[item['key']], limit:1);
        if (rows.isEmpty) continue;
        final exerciseId = rows.first['id'] as int;
        for (final age in const ['براعم','ناشئون']) {
          final suitabilityKey = '${item['key']}:$age:suitability:v1';
          final existing = await txn.query('exercise_population_suitability',
            columns:['id'], where:'suitability_key = ?', whereArgs:[suitabilityKey], limit:1);
          if (existing.isNotEmpty) continue;
          await txn.insert('exercise_population_suitability', {
            'suitability_key':suitabilityKey,'exercise_id':exerciseId,'age_group':age,
            'suitability_status':item['status'],
            'training_level_guidance':item['levels'],
            'prerequisites':item['pre'],'regression_guidance':item['reg'],
            'progression_guidance':item['prog'],'rationale':item['why'],
            'evidence_basis':'scientific_principles_inference',
            'review_status':'pending_scientific_review',
            'coach_approval_status':'pending_coach_review',
            'created_at':now,'updated_at':now
          }, conflictAlgorithm:ConflictAlgorithm.ignore);
          inserted++;
        }
      }
    });
    return inserted;
  }


  /// Age suitability for wrestling-specific strength, grip, partner and dummy work.
  /// Partner resistance and technical loads remain unprescribed pending task-specific review.
  Future<int> ensureYouthWrestlingSpecificSuitabilityV1() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    const items = <Map<String, String>>[
      {'key':'WAC-EX-041','status':'مناسب','levels':'جميع المستويات مع مطاط خفيف للمبتدئ','pre':'إتقان الوقفة الأساسية وتثبيت الجذع؛ فحص المطاط ونقطة التثبيت.','reg':'سحب المطاط من الوقوف دون وضع المصارعة.','prog':'زيادة مقاومة المطاط تدريجيًا مع الحفاظ على قاعدة الوقفة.','why':'مقاومة خارجية قابلة للضبط ومهمة تحكم وضعي خاصة بالمصارعة.'},
      {'key':'WAC-EX-042','status':'مناسب بشروط','levels':'براعم: مقاومة متوقعة وخفيفة بين أقران متقاربين؛ ناشئون: جميع المستويات بإشراف','pre':'اتفاق الشريكين على الإشارة والتوقف؛ فرق وزن/قوة غير كبير؛ مقاومة متدرجة لا مفاجئة.','reg':'محاكاة دفع دون شريك أو ضغط ثابت خفيف.','prog':'زيادة المقاومة بعد إتقان قاعدة الوقفة مع منع الدفع العنيف.','why':'الجرعة تتأثر بالشريك وفارق القوة؛ لا يمكن تحديدها من العمر وحده.'},
      {'key':'WAC-EX-043','status':'مناسب بشروط','levels':'براعم: شريك متقارب القوة ومقاومة بسيطة؛ ناشئون: جميع المستويات بإشراف','pre':'مسكة آمنة متفق عليها وسحب دون نفض أو شد مفاجئ.','reg':'سحب مطاطي أو سحب شريك متعاون لمسافة قصيرة جدًا.','prog':'زيادة المقاومة أو المسافة تدريجيًا بعد ثبات وضع الجذع والركبتين.','why':'مقاومة الشريك متغيرة وتتطلب ضبطًا مباشرًا وفروق القوة.'},
      {'key':'WAC-EX-044','status':'مناسب بشروط','levels':'براعم: اختراق دون مقاومة ثم مطاط خفيف؛ ناشئون: جميع المستويات بعد إتقان الاختراق','pre':'إتقان الاختراق الفني دون مقاومة، محاذاة الركبة والقدم، مطاط مثبت بأمان.','reg':'اختراق حر دون مطاط.','prog':'زيادة مقاومة المطاط قليلًا فقط مع عدم تغيير جودة التقنية.','why':'مهارة هجومية من وضع الوقوف؛ يبدأ دون مقاومة وتزاد المقاومة بعد الإتقان.'},
      {'key':'WAC-EX-045','status':'مناسب بشروط','levels':'براعم: يفضل دون مقاومة أو بمساعدة خفيفة؛ ناشئون: متوسط/متقدم مع شريك متعاون','pre':'إتقان الاختراق والنهوض دون مقاومة؛ الشريك يطبق مقاومة متوقعة وخفيفة.','reg':'نهوض من الاختراق دون شريك أو بمطاط خفيف.','prog':'زيادة مقاومة الشريك تدريجيًا مع بقاء المسار الفني سليمًا.','why':'العمل مع شريك يضيف تباينًا ومخاطر؛ لا يناسب مقاومة عالية قبل الإتقان.'},
      {'key':'WAC-EX-046','status':'مناسب بشروط','levels':'براعم: دمية خفيفة ورفع من ارتفاع مناسب؛ ناشئون: جميع المستويات مع ضبط وزن الدمية','pre':'تعليم مفصل الورك والرفع القريب من الجسم؛ دمية مناسبة لوزن اللاعب ومساحة خالية.','reg':'رفع جزء من الدمية أو رفعها من منصة أعلى.','prog':'خفض ارتفاع البداية أو زيادة وزن الدمية تدريجيًا بعد إتقان الرفع.','why':'حمل جسم خارجي؛ وزن الدمية وارتفاع الرفع أهم من تسمية الفئة العمرية.'},
      {'key':'WAC-EX-047','status':'مناسب بشروط','levels':'براعم: دمية خفيفة ورفع جزئي؛ ناشئون: جميع المستويات بعد إتقان الرفع','pre':'التحكم في الجذع والكتف وعدم تدوير الظهر تحت الحمل.','reg':'حمل الدمية من وضع مرتفع أو دمية أخف.','prog':'زيادة وزن الدمية أو مدى الرفع تدريجيًا وليس معًا.','why':'نقل الحمل إلى الوضع الأمامي يزيد متطلبات التثبيت؛ يجب تكييف وزن الدمية.'},
      {'key':'WAC-EX-048','status':'مناسب بشروط','levels':'براعم: مسافة قصيرة ودمية خفيفة؛ ناشئون: جميع المستويات مع ضبط الحمل','pre':'إتقان حمل الدمية دون مشي، مسار خالٍ، القدرة على التنفس والمشي دون تعويض.','reg':'حمل ثابت قصير أو دمية أخف.','prog':'زيادة المسافة تدريجيًا بعد ثبات المشية والجذع.','why':'يجمع حملًا ومشيًا؛ زمن/مسافة العمل يتوقفان على ثبات الوضع.'},
      {'key':'WAC-EX-049','status':'مناسب بشروط','levels':'جميع المستويات بمطاط خفيف؛ براعم يبدأون بمدى صغير','pre':'ثبات الوقفة والتحكم في دوران الحوض والجذع دون ألم.','reg':'مقاومة دوران ثابتة دون حركة أو أداء واقف.','prog':'زيادة مدى الحركة أو مقاومة المطاط تدريجيًا، لا كليهما.','why':'حركة دوران تحت مقاومة؛ ينبغي منع الالتواء القطني غير المتحكم.'},
      {'key':'WAC-EX-050','status':'مناسب بشروط','levels':'براعم: كرة خفيفة وحركة من وضع منخفض مستقر؛ ناشئون: جميع المستويات حسب التقنية','pre':'إتقان وضع الركبتين والوركين، كرة خفيفة ومساحة آمنة للرمي.','reg':'دفع الكرة من وضع أعلى أو دون رمي.','prog':'زيادة سرعة الدفع تدريجيًا مع ثبات الجذع.','why':'قدرة انفجارية باستخدام كرة؛ وزن الكرة يجب ألا يبطئ التقنية أو يغيرها.'},
      {'key':'WAC-EX-051','status':'مناسب بشروط','levels':'براعم: رمية قصيرة وبكرة خفيفة؛ ناشئون: جميع المستويات مع تحكم الدوران','pre':'توازن الوقفة وإتقان نقل الوزن ودوران متناسق دون ألم.','reg':'دوران دون كرة أو دفع جانبي قصير.','prog':'زيادة سرعة الرمية أو المسافة تدريجيًا.','why':'الرمي الدوراني يحتاج تنسيقًا بين الطرفين والحوض والجذع.'},
      {'key':'WAC-EX-052','status':'مناسب بشروط','levels':'براعم: دفعات قصيرة بحبل خفيف؛ ناشئون: جميع المستويات مع مقاومة قابلة للضبط','pre':'تثبيت الحبل وفحصه، مساحة خالية، مقاومة لا تسحب اللاعب خارج الوقفة.','reg':'سحب مطاط خفيف من وضع ثابت.','prog':'زيادة المقاومة أو طول السحب تدريجيًا مع ثبات الوقفة.','why':'مقاومة الحبل تعتمد على الاحتكاك والوزن وطول المسار؛ الجرعة لا تعمم.'},
      {'key':'WAC-EX-053','status':'مناسب بشروط','levels':'براعم: متقدم فقط مع حبل منخفض/مساعدة وإشراف؛ ناشئون: متوسط/متقدم بعد إتقان القبضة والنزول','pre':'حبل مثبت ومعدات آمنة، إتقان استخدام القدمين، خطة نزول مسيطر عليه.','reg':'سحب الحبل من الأرض أو تسلق جزئي مع دعم القدمين.','prog':'زيادة الارتفاع تدريجيًا مع عدم الوصول للإجهاد الذي يضعف القبضة.','why':'السقوط والتعب وفقد القبضة مخاطر رئيسية؛ لا يبدأ بتسلق كامل غير مساعد.'},
      {'key':'WAC-EX-054','status':'مناسب بشروط','levels':'براعم: لا تعليق كامل افتراضيًا؛ يبدأ بدعم القدمين؛ ناشئون: متوسط/متقدم مع فحص البار','pre':'بار مثبت، كتف دون ألم، دعم قدمين متاح، وعدم تأرجح.','reg':'تعليق جزئي مع القدمين على الأرض أو سحب منشفة أفقي.','prog':'تقليل دعم القدمين تدريجيًا فقط عند ثبات الكتف والقبضة.','why':'التعليق الكامل يحمل وزن الجسم على الأصابع والكتف وقد يتجاوز قدرة المبتدئ.'},
      {'key':'WAC-EX-055','status':'مناسب بشروط','levels':'جميع المستويات إذا كان التثبيت آمنًا؛ براعم بمقاومة خفيفة','pre':'تثبيت المنشفة في نقطة لا تنفلت، رسغ محايد ومساحة آمنة.','reg':'مطاط مقاومة خفيف أو وضع جسم أكثر عمودية.','prog':'زيادة ميل الجسم أو شد المنشفة تدريجيًا.','why':'مقاومة قابلة للتدرج؛ سلامة نقطة التثبيت شرط أساسي.'},
      {'key':'WAC-EX-056','status':'مناسب بشروط','levels':'جميع المستويات بضغط خفيف وبدون ألم؛ ليس اختبار قوة قصوى','pre':'كرة مرنة مناسبة لحجم اليد، ضغط دون ألم مفاصل الأصابع أو الرسغ.','reg':'كرة أكثر ليونة أو ضغط أقل.','prog':'زيادة زمن الضغط أو عدد التكرارات قليلًا مع المحافظة على الراحة.','why':'عمل قبضة موضعي؛ الضغط الأقصى المتكرر غير ضروري للناشئين.'},
      {'key':'WAC-EX-057','status':'مناسب بشروط','levels':'براعم: أقراص شديدة الخفة وبإشراف؛ ناشئون: متوسط/متقدم مع حمل قابل للتحكم','pre':'إتقان مسك القرص دون انزلاق، وزن خفيف، رسغ محايد ومساحة سقوط آمنة.','reg':'قرص أخف أو منشفة/كرة قبضة.','prog':'زيادة الوزن بقدر صغير فقط عند ثبات المسك وعدم ألم الأصابع.','why':'قبضة قرصية تعتمد على قوة الأصابع؛ الحمل العالي قد يسبب انزلاقًا أو إجهادًا موضعيًا.'},
      {'key':'WAC-EX-058','status':'مناسب بشروط','levels':'جميع المستويات بمقاومة خفيفة ومدى غير مؤلم','pre':'دعم الساعد، حركة بطيئة، دمبل خفيف جدًا وعدم ألم الرسغ.','reg':'حركة دون حمل وبمدى أقصر.','prog':'زيادة المقاومة تدريجيًا بعد تحمل الحركة دون ألم.','why':'تقوية موضعية صغيرة العضلات؛ تجنب الأحمال القصوى والتكرار حتى الألم.'},
      {'key':'WAC-EX-059','status':'مناسب بشروط','levels':'براعم: نسخة خفيفة وقصيرة أو بديل أبسط؛ ناشئون: متوسط/متقدم مع تحكم','pre':'إتقان لف المعصم بمقاومة خفيفة، وزن خفيف، نزول مسيطر عليه.','reg':'ثني وبسط الرسغ بدمبل خفيف أو مطاط.','prog':'زيادة وزن الأسطوانة أو طول اللف تدريجيًا وليس معًا.','why':'يتراكم العزم مع طول الحبل والوزن؛ الجرعة تتطلب مراقبة التعب الموضعي.'},
      {'key':'WAC-EX-060','status':'مناسب بشروط','levels':'براعم: مطرقة تدريب شديدة الخفة ومدى قصير؛ ناشئون: جميع المستويات مع دعم المرفق','pre':'مطرقة خفيفة آمنة، دعم الساعد/المرفق، حركة بطيئة ومدى صغير.','reg':'مطاط خفيف لدوران الساعد.','prog':'زيادة طول ذراع الرافعة أو المقاومة تدريجيًا، لا كليهما.','why':'طول ذراع الرافعة يغير العزم على الساعد؛ يلزم البدء بمقاومة منخفضة.'},
      {'key':'WAC-EX-061','status':'مناسب بشروط','levels':'جميع المستويات بمطاط خفيف؛ براعم يبدأون دون مقاومة كبيرة','pre':'تعلم وضع الكلينش دون شريك مقاوم، مطاط مثبت بعيدًا عن الوجه.','reg':'سحب مطاطي من وضع الوقوف.','prog':'زيادة المقاومة تدريجيًا بعد ثبات الوقفة ومسار السحب.','why':'محاكاة وضع خاص بالمصارعة؛ المقاومة الخارجية قابلة للضبط.'},
      {'key':'WAC-EX-062','status':'مناسب بشروط','levels':'براعم: شريك متقارب القوة ومقاومة خفيفة؛ ناشئون: جميع المستويات بإشراف','pre':'تفاهم الشريكين، مقاومة متدرجة، ثبات القدمين وعدم دفع مفاجئ.','reg':'دفع مطاطي أو دفع ثابت دون حركة شريك.','prog':'زيادة المقاومة قليلًا مع الحفاظ على مركز الثقل.','why':'مقاومة الشريك متغيرة؛ فارق القوة وطريقة الاستجابة تحددان الملاءمة.'},
      {'key':'WAC-EX-063','status':'مناسب بشروط','levels':'براعم: شريك متعاون ومقاومة بسيطة؛ ناشئون: جميع المستويات بإشراف','pre':'تعلم مفصل الورك وثني الركبتين، سحب متوقع دون نفض أو شد مفاجئ.','reg':'سحب مطاطي أو سحب شريك لمسافة قصيرة جدًا.','prog':'زيادة المقاومة أو المسافة تدريجيًا بعد إتقان الوضع.','why':'حركة شريك مركبة؛ لا يمكن تقنين المقاومة دون معرفة الشريك والوزن والاستجابة.'},
      {'key':'WAC-EX-064','status':'مناسب بشروط','levels':'براعم: مدى قصير وإيقاع منخفض؛ ناشئون: جميع المستويات مع ضبط زمن العمل','pre':'إتقان المشي والطعنات والاتزان منفردة قبل الربط المتتابع.','reg':'أداء كل حركة منفصلة مع راحة بينية.','prog':'ربط الحركات ثم زيادة مدة التسلسل تدريجيًا.','why':'سلسلة متعددة المهام؛ ينبغي اكتساب كل مكون قبل رفع كثافة التسلسل.'},
      {'key':'WAC-EX-065','status':'مناسب بشروط','levels':'براعم: وثب جانبي ثنائي منخفض ثم اختراق دون مقاومة؛ ناشئون: متوسط/متقدم بعد إتقان الهبوط','pre':'إتقان الهبوط الجانبي والتحكم في الركبة ثم الاختراق الفني منفصلًا.','reg':'خطوة جانبية دون قفز يتبعها اختراق بطيء.','prog':'ربط الحركتين بسرعة منخفضة ثم زيادة سرعة الانتقال تدريجيًا.','why':'يجمع مهارة وثب مع انتقال فني؛ يجب عدم التضحية بجودة الهبوط أو الاختراق.'},
      {'key':'WAC-EX-066','status':'مناسب بشروط','levels':'براعم: قفز منخفض بعد إتقان الوقفة والهبوط؛ ناشئون: جميع المستويات مع تدرج السعة','pre':'إتقان وضع الحراسة والهبوط الثنائي الهادئ.','reg':'رفع الكعبين أو قفزة صغيرة دون تغيير الوضع.','prog':'زيادة سرعة الدفع تدريجيًا مع ثبات الهبوط.','why':'الوثب من وضع غير متماثل يتطلب ضبط قاعدة الارتكاز؛ يبدأ منخفض السعة.'},
      {'key':'WAC-EX-067','status':'غير موصى به حاليًا','levels':'براعم وناشئون: لا يدرج كخيار آلي؛ يتطلب تقييمًا متخصصًا وإشرافًا عاليًا إذا أُعيد النظر فيه','pre':'يتطلب إتقانًا متقدمًا لامتصاص الهبوط وتقييمًا فرديًا وإشرافًا مباشرًا.','reg':'تدريب الهبوط من الأرض أو قفز منخفض دون إسقاط من منصة.','prog':'لا يوجد تدرج آلي لهذا التدريب؛ لا يعتمد إلا بعد مراجعة علمية وسلامة مستقلة.','why':'الهبوط من منصة يرفع متطلبات امتصاص القوة؛ النص الأصلي نفسه يحذر من استخدامه للمبتدئ.'},
      {'key':'WAC-EX-068','status':'مناسب بشروط','levels':'براعم: اختراقات منفصلة قصيرة مع راحة؛ ناشئون: جميع المستويات بعد إتقان التقنية','pre':'إتقان الاختراق الفني منفردًا ومحاذاة الركبة والقدم.','reg':'اختراق واحد ثم راحة واستعادة الوقفة.','prog':'زيادة عدد التكرارات تدريجيًا مع توقف السلسلة عند تدهور التقنية.','why':'تحمل مهاري خاص؛ لا تُنقل تكرارات الاختبار إلى جرعة التدريب.'},
      {'key':'WAC-EX-069','status':'مناسب بشروط','levels':'جميع المستويات مع ارتفاع/سرعة منخفضين في البداية','pre':'إتقان النهوض الفني من الأرض دون اندفاع أو ضغط على الرقبة.','reg':'النهوض من وضع مرتفع أو بمساعدة اليدين.','prog':'زيادة سرعة الانتقال أو تكراراته تدريجيًا مع بقاء الحركة الفنية سليمة.','why':'تكرار الانتقال من الأرض إلى الوقفة يتطلب تحكمًا وتنسيقًا؛ الجرعة تتوقف على جودة الأداء.'},
      {'key':'WAC-EX-070','status':'غير موصى به حاليًا','levels':'براعم وناشئون: لا يستخدم ضمن التوليد الآلي؛ يحتاج مراجعة طبية/علمية متخصصة قبل أي إدراج','pre':'لا يوصى بتحميل الجسر على الرقبة لدى الناشئين دون تقييم متخصص.','reg':'رفع الحوض الأرضي أو جسر الورك دون تحميل الرقبة.','prog':'لا يوجد تدرج آلي؛ أي استخدام استثنائي يخضع لتقييم مستقل.','why':'يتضمن تحميلًا محوريًا/انضغاطيًا محتملًا على الرقبة؛ البدائل الأقل خطورة متاحة.'},
      {'key':'WAC-EX-071','status':'غير موصى به حاليًا','levels':'براعم وناشئون: لا يستخدم ضمن التوليد الآلي؛ يحتاج مراجعة متخصصة مستقلة','pre':'يتطلب تحميلًا/حركة حول محور الرقبة؛ لا يدرج دون تقييم متخصص.','reg':'تمارين ثبات الجذع ورفع الحوض دون تحميل الرقبة.','prog':'لا يوجد تدرج آلي لهذا التدريب.','why':'حركة دوران في وضع الجسر قد تزيد متطلبات الرقبة؛ لا يمكن اعتبار وصفها المعدل ضمانًا للسلامة.'},
      {'key':'WAC-EX-072','status':'مناسب بشروط','levels':'براعم: دمية خفيفة وتعلم فني دون مقاومة؛ ناشئون: جميع المستويات مع مدرب مؤهل','pre':'إتقان مسار الرمية دون شريك، دمية مناسبة، منطقة هبوط خالية ومدرب مؤهل.','reg':'رمي الدمية من وضع ثابت وبمدى جزئي.','prog':'زيادة تعقيد الرمية أو سرعة التنفيذ بعد ثبات التحكم، وليس زيادة الوزن والسرعة معًا.','why':'مهارة رمي تتطلب تحكمًا في المسار والهبوط؛ الدمية تقلل مخاطر الشريك لكنها لا تلغيها.'},
      {'key':'WAC-EX-073','status':'مناسب بشروط','levels':'براعم: دمية خفيفة ومدى قصير؛ ناشئون: جميع المستويات بعد تعليم الرفع','pre':'إتقان مفصل الورك وتقريب الدمية للجسم مع ظهر محايد.','reg':'دمية أخف أو بداية من وضع مرتفع.','prog':'زيادة وزن الدمية أو مدى السحب تدريجيًا.','why':'سحب حمل من وضع منخفض؛ ملاءمته تعتمد على وزن الدمية والتحكم.'},
      {'key':'WAC-EX-074','status':'مناسب بشروط','levels':'براعم: شريك متعاون ومقاومة خفيفة؛ ناشئون: جميع المستويات بإشراف','pre':'موافقة الشريكين، ضغط تدريجي دون دفع مفاجئ، كتف ورسغ دون ألم.','reg':'ضغط مطاطي خفيف أو ضغط ثابت دون شريك.','prog':'زيادة مقاومة الشريك تدريجيًا مع ثبات الجذع.','why':'مقاومة الشريك غير ثابتة؛ يلزم مراقبة فارق القوة والاستجابة.'},
      {'key':'WAC-EX-075','status':'مناسب بشروط','levels':'براعم: اتزان ثابت أولًا ثم اضطراب متوقع خفيف؛ ناشئون: متوسط/متقدم مع شريك متعاون','pre':'إتقان الاتزان الأحادي دون مقاومة، الشريك يعطي مقاومة متوقعة وخفيفة، دعم قريب.','reg':'اتزان أحادي دون شريك أو مع لمس دعم ثابت.','prog':'زيادة اضطراب الشريك تدريجيًا دون دفع مفاجئ أو إسقاط.','why':'الاضطراب الخارجي يرفع احتمال فقد الاتزان؛ يبدأ بعد إتقان النسخة الأساسية.'},
      {'key':'WAC-EX-076','status':'مناسب بشروط','levels':'براعم: وضع أرضي ثابت ومطاط خفيف؛ ناشئون: جميع المستويات مع تدرج المقاومة','pre':'إتقان وضع الارتكاز الأرضي، مطاط مثبت بعيدًا عن الوجه، ثبات الجذع.','reg':'سحب مطاط من وضع الوقوف أو جلوس ثابت.','prog':'زيادة المقاومة أو مدى السحب تدريجيًا مع بقاء قاعدة الدعم.','why':'حركة مقاومة من وضع أرضي؛ صعوبة الوضع تتأثر بالارتكاز ومقاومة المطاط.'},
      {'key':'WAC-EX-077','status':'مناسب بشروط','levels':'براعم: مهارة وضعية دون مقاومة؛ ناشئون: متوسط/متقدم فقط مع مدرب روماني مؤهل','pre':'تعليم وضع الكلينش الروماني ومحاذاة الرأس والعمود الفقري، ضغط تدريجي ومتفق عليه.','reg':'تدريب الوضع والاتصال دون ضغط أو مقاومة.','prog':'زيادة ضغط الشريك تدريجيًا فقط بعد إتقان الوضع ودون تحميل الرأس/الرقبة.','why':'مهمة خاصة بالرومانية وتحتاج ضبط تماس الشريك ومحاذاة الرأس والرقبة.'},
      {'key':'WAC-EX-078','status':'مناسب بشروط','levels':'براعم: لا حمل لشريك؛ بديل دمية خفيفة؛ ناشئون: متقدم فقط بعد تقييم القدرة وتحت إشراف مباشر','pre':'لا يجرى إلا بعد تقييم فروق الوزن والقوة، اتفاق الشريكين، مسار حمل خالٍ ومساعدة مدرب.','reg':'حمل دمية تدريب خفيفة بدل الشريك.','prog':'لا يزاد حمل الشريك أو المسافة آليًا؛ يتطلب موافقة منفصلة وتقييمًا مباشرًا.','why':'حمل إنسان يضيف مخاطر السقوط والإصابة للشريكين؛ ليس خيارًا عامًا للبراعم.'},
      {'key':'WAC-EX-079','status':'مناسب بشروط','levels':'براعم: دمية خفيفة وسحب قصير؛ ناشئون: جميع المستويات مع ضبط الاحتكاك والحمل','pre':'حزام سليم، نقطة تثبيت آمنة، مسار خالٍ ودمية مناسبة.','reg':'سحب دمية أخف أو مسافة أقصر أو سحب يدوي دون حزام.','prog':'زيادة مقاومة السحب أو المسافة تدريجيًا لا كليهما.','why':'المقاومة تتغير حسب سطح الأرض والدمية والحزام؛ لا توجد جرعة موحدة.'},
      {'key':'WAC-EX-080','status':'مناسب بشروط','levels':'براعم: لا يبدأ بالزلاجة إلا بحمل خفيف جدًا وتقنية سليمة؛ ناشئون: متوسط/متقدم بعد إتقان وضع الدفع','pre':'تعلم زاوية الجذع وخطوة الدفع دون حمل، زلاجة ومسار آمنان، مقاومة منخفضة.','reg':'دفع زلاجة فارغة أو دفع ثابت دون حركة.','prog':'زيادة المقاومة أو المسافة تدريجيًا مع الحفاظ على طول الخطوة ومحاذاة الركبة.','why':'الدفع يعتمد على الاحتكاك والسطح ومقاومة الزلاجة؛ يجب معايرة الحمل ميدانيًا.'}
    ];
    var inserted = 0;
    await db.transaction((txn) async {
      for (final item in items) {
        final rows = await txn.query('exercise_library', columns:['id'],
          where:'catalog_key = ?', whereArgs:[item['key']], limit:1);
        if (rows.isEmpty) continue;
        final exerciseId = rows.first['id'] as int;
        for (final age in const ['براعم','ناشئون']) {
          final suitabilityKey = '${item['key']}:$age:suitability:v1';
          final existing = await txn.query('exercise_population_suitability',
            columns:['id'], where:'suitability_key = ?', whereArgs:[suitabilityKey], limit:1);
          if (existing.isNotEmpty) continue;
          await txn.insert('exercise_population_suitability', {
            'suitability_key':suitabilityKey,'exercise_id':exerciseId,'age_group':age,
            'suitability_status':item['status'],
            'training_level_guidance':item['levels'],
            'prerequisites':item['pre'],'regression_guidance':item['reg'],
            'progression_guidance':item['prog'],'rationale':item['why'],
            'evidence_basis':'scientific_principles_inference',
            'review_status':'pending_scientific_review',
            'coach_approval_status':'pending_coach_review',
            'created_at':now,'updated_at':now
          }, conflictAlgorithm:ConflictAlgorithm.ignore);
          inserted++;
        }
      }
    });
    return inserted;
  }



  /// Conservative age suitability for the remaining catalog entries (121-232).
  /// This is a screening layer, not scientific approval or a prescribed dose.
  Future<int> ensureYouthRemainingLibrarySuitabilityV1() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final items = (jsonDecode(r'''[{"key":"WAC-EX-121","status":"مناسب بشروط","levels":"براعم: مقاومة منخفضة ومهمة قصيرة متحكم بها؛ ناشئون: تدرج حسب الخبرة وجودة الحركة.","pre":"شريك متعاون ومتقارب القوة والحجم، اتفاق على المقاومة وإشارة توقف.","reg":"تقليل المقاومة والمدى والسرعة، أو أداء الحركة دون شريك/أداة إذا أمكن.","prog":"زيادة متغير واحد فقط تدريجيًا بعد ثبات الأداء ودون ألم أو فقد السيطرة.","why":"التدريب الوظيفي/البدني يتطلب مواءمة الحمل والأداة والشريك مع قدرة اللاعب؛ لا تستنتج جرعة رقمية من سجل الملاءمة."},{"key":"WAC-EX-122","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"إتقان الوضع الأساسي، مساحة خالية، سطح مناسب، وعدم وجود ألم.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-123","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"إتقان الوضع الأساسي، مساحة خالية، سطح مناسب، وعدم وجود ألم.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-124","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-125","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-126","status":"مناسب بشروط","levels":"براعم: تعلم المسار دون إسقاط أو رفع؛ ناشئون: تنفيذ متدرج بعد إتقان المهارة وتحت إشراف مباشر.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء أجزاء الحركة دون إسقاط، أو على دمية عند ملاءمتها؛ تقليل المدى والمقاومة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-127","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-128","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-129","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-130","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-131","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-132","status":"مناسب بشروط","levels":"براعم: تعلم المسار دون إسقاط أو رفع؛ ناشئون: تنفيذ متدرج بعد إتقان المهارة وتحت إشراف مباشر.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء أجزاء الحركة دون إسقاط، أو على دمية عند ملاءمتها؛ تقليل المدى والمقاومة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-133","status":"مناسب بشروط","levels":"براعم: تعلم المسار دون إسقاط أو رفع؛ ناشئون: تنفيذ متدرج بعد إتقان المهارة وتحت إشراف مباشر.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء أجزاء الحركة دون إسقاط، أو على دمية عند ملاءمتها؛ تقليل المدى والمقاومة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-134","status":"مناسب بشروط","levels":"براعم: تعلم المسار دون إسقاط أو رفع؛ ناشئون: تنفيذ متدرج بعد إتقان المهارة وتحت إشراف مباشر.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء أجزاء الحركة دون إسقاط، أو على دمية عند ملاءمتها؛ تقليل المدى والمقاومة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-135","status":"مناسب بشروط","levels":"براعم: تعلم المسار دون إسقاط أو رفع؛ ناشئون: تنفيذ متدرج بعد إتقان المهارة وتحت إشراف مباشر.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء أجزاء الحركة دون إسقاط، أو على دمية عند ملاءمتها؛ تقليل المدى والمقاومة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-136","status":"مناسب بشروط","levels":"براعم: تعلم المسار دون إسقاط أو رفع؛ ناشئون: تنفيذ متدرج بعد إتقان المهارة وتحت إشراف مباشر.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء أجزاء الحركة دون إسقاط، أو على دمية عند ملاءمتها؛ تقليل المدى والمقاومة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-137","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-138","status":"مناسب بشروط","levels":"براعم: تعلم المسار دون إسقاط أو رفع؛ ناشئون: تنفيذ متدرج بعد إتقان المهارة وتحت إشراف مباشر.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء أجزاء الحركة دون إسقاط، أو على دمية عند ملاءمتها؛ تقليل المدى والمقاومة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (رومانية) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-139","status":"مناسب بشروط","levels":"براعم: تعلم المسار دون إسقاط أو رفع؛ ناشئون: تنفيذ متدرج بعد إتقان المهارة وتحت إشراف مباشر.","pre":"إتقان الوضع الأساسي، مساحة خالية، سطح مناسب، وعدم وجود ألم. تستخدم دمية مناسبة الحجم ومثبتة في مساحة خالية.","reg":"أداء أجزاء الحركة دون إسقاط، أو على دمية عند ملاءمتها؛ تقليل المدى والمقاومة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (رومانية) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-140","status":"مناسب بشروط","levels":"براعم: تعلم المسار دون إسقاط أو رفع؛ ناشئون: تنفيذ متدرج بعد إتقان المهارة وتحت إشراف مباشر.","pre":"إتقان الوضع الأساسي، مساحة خالية، سطح مناسب، وعدم وجود ألم. تستخدم دمية مناسبة الحجم ومثبتة في مساحة خالية.","reg":"أداء أجزاء الحركة دون إسقاط، أو على دمية عند ملاءمتها؛ تقليل المدى والمقاومة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (رومانية) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-141","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"إتقان الوضع الأساسي، مساحة خالية، سطح مناسب، وعدم وجود ألم. تستخدم دمية مناسبة الحجم ومثبتة في مساحة خالية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (رومانية) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-142","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-143","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-144","status":"مناسب بشروط","levels":"براعم: تعلم المسار دون إسقاط أو رفع؛ ناشئون: تنفيذ متدرج بعد إتقان المهارة وتحت إشراف مباشر.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء أجزاء الحركة دون إسقاط، أو على دمية عند ملاءمتها؛ تقليل المدى والمقاومة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (رومانية) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-145","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (رومانية) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-146","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"إتقان الوضع الأساسي، مساحة خالية، سطح مناسب، وعدم وجود ألم.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-147","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"إتقان الوضع الأساسي، مساحة خالية، سطح مناسب، وعدم وجود ألم.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-148","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-149","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-150","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-151","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-152","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-153","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"إتقان الوضع الأساسي، مساحة خالية، سطح مناسب، وعدم وجود ألم.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-154","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"إتقان الوضع الأساسي، مساحة خالية، سطح مناسب، وعدم وجود ألم.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-155","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"إتقان الوضع الأساسي، مساحة خالية، سطح مناسب، وعدم وجود ألم.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-156","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-157","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-158","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-159","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-160","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-161","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-162","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-163","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (رومانية) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-164","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-165","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"إتقان الوضع الأساسي، مساحة خالية، سطح مناسب، وعدم وجود ألم. تستخدم دمية مناسبة الحجم ومثبتة في مساحة خالية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-166","status":"مناسب بشروط","levels":"براعم: تعلم المسار دون إسقاط أو رفع؛ ناشئون: تنفيذ متدرج بعد إتقان المهارة وتحت إشراف مباشر.","pre":"إتقان الوضع الأساسي، مساحة خالية، سطح مناسب، وعدم وجود ألم. تستخدم دمية مناسبة الحجم ومثبتة في مساحة خالية.","reg":"أداء أجزاء الحركة دون إسقاط، أو على دمية عند ملاءمتها؛ تقليل المدى والمقاومة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (رومانية) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-167","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-168","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-169","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-170","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-171","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-172","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-173","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-174","status":"مناسب بشروط","levels":"براعم: تعلم المسار دون إسقاط أو رفع؛ ناشئون: تنفيذ متدرج بعد إتقان المهارة وتحت إشراف مباشر.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء أجزاء الحركة دون إسقاط، أو على دمية عند ملاءمتها؛ تقليل المدى والمقاومة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-175","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (رومانية) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-176","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (رومانية) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-177","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (رومانية) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-178","status":"مناسب بشروط","levels":"براعم: تعلم المسار دون إسقاط أو رفع؛ ناشئون: تنفيذ متدرج بعد إتقان المهارة وتحت إشراف مباشر.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء أجزاء الحركة دون إسقاط، أو على دمية عند ملاءمتها؛ تقليل المدى والمقاومة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (رومانية) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-179","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-180","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-181","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-182","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"إتقان الوضع الأساسي، مساحة خالية، سطح مناسب، وعدم وجود ألم.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-183","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-184","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-185","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-186","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-187","status":"مناسب بشروط","levels":"براعم: تعلم بطيء ومدى محدود؛ ناشئون: زيادة سرعة/تعقيد تدريجيًا بعد إتقان الأساس.","pre":"شريك متعاون ومتقارب الحجم، بساط مناسب، إشارة توقف، وإتقان الوضع/المسكة الأساسية.","reg":"أداء الحركة منفردًا أو بإشارة ثابتة وبسرعة منخفضة.","prog":"زيادة متغير واحد تدريجيًا (السرعة أو المقاومة أو عدم التوقع) مع الحفاظ على التقنية والسلامة.","why":"تعلم المهارة الفنية يحتاج تدرجًا في التعقيد والمقاومة؛ الإتاحة مشروطة بجودة الأداء وإشراف المدرب."},{"key":"WAC-EX-188","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-189","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-190","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-191","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-192","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-193","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-194","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-195","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-196","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-197","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-198","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-199","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-200","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-201","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-202","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-203","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-204","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-205","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة. يقتصر الاستخدام الفني على الأسلوب المسجل (رومانية) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-206","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-207","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-208","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-209","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-210","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-211","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-212","status":"مناسب بشروط","levels":"براعم: قواعد مبسطة وقرارات محدودة وشريك متعاون؛ ناشئون: توسيع الخيارات تدريجيًا وفق الخبرة.","pre":"شرح القواعد والهدف وإشارة توقف؛ شريك متقارب الحجم والخبرة ومساحة بساط كافية.","reg":"تقليل الخيارات أو زمن الموقف، وتثبيت استجابة الشريك، وإيقاف المقاومة.","prog":"زيادة خيار أو تغيير سياقي واحد تدريجيًا دون رفع المقاومة والسرعة معًا.","why":"التدريب التكتيكي يعتمد على اتخاذ القرار في موقف مقيد؛ صعوبته تُنظم بقواعد المهمة لا بجرعة بدنية عامة."},{"key":"WAC-EX-213","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-214","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-215","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-216","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-217","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-218","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-219","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-220","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-221","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-222","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-223","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-224","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-225","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-226","status":"غير موصى به حاليًا","levels":"لا يدرج آليًا؛ العينة المرجعية مقيدة بذكور 16–17 سنة والمصارعة الحرة، ولا تكفي المطابقة العمرية وحدها.","pre":"يلزم دليل مباشر مطابق للعمر والجنس والأسلوب، مع تقييم فردي ومراجعة مختص قبل أي استخدام.","reg":"استبداله بمهمة أقل خطورة لا تتضمن تحميل الرقبة أو مقاومة غير مضبوطة.","prog":"لا توجد زيادة آلية؛ لا يفتح إلا بعد مراجعة علمية واعتماد مدرب موثقين.","why":"وصف المصدر نفسه يقصر العينة على ذكور 16–17 سنة والمصارعة الحرة؛ جدول الملاءمة الحالي لا يفلتر الجنس والأسلوب معًا، لذا يمنع التعميم. يقتصر الاستخدام الفني على الأسلوب المسجل (حرة) ولا يعمم على الأسلوب الآخر."},{"key":"WAC-EX-227","status":"مناسب","levels":"براعم وناشئون: مدى مريح وتحكم كامل؛ يضبط الحجم وفق الاستجابة.","pre":"غياب الألم أو الدوار، وإتقان الوضع الأساسي، وتوفير سطح ومساحة آمنين.","reg":"تقليل المدى والسرعة، أو أداء الحركة دون مقاومة وبالاستناد عند الحاجة.","prog":"زيادة عنصر واحد فقط تدريجيًا (المدى أو التنسيق أو السرعة) مع ثبات التحكم.","why":"مهمة تحريك/اتزان/استعادة منخفضة التعقيد نسبيًا ويمكن ضبطها فرديًا؛ لا تعد علاجًا لإصابة."},{"key":"WAC-EX-228","status":"مناسب","levels":"براعم وناشئون: مدى مريح وتحكم كامل؛ يضبط الحجم وفق الاستجابة.","pre":"غياب الألم أو الدوار، وإتقان الوضع الأساسي، وتوفير سطح ومساحة آمنين.","reg":"تقليل المدى والسرعة، أو أداء الحركة دون مقاومة وبالاستناد عند الحاجة.","prog":"زيادة عنصر واحد فقط تدريجيًا (المدى أو التنسيق أو السرعة) مع ثبات التحكم.","why":"مهمة تحريك/اتزان/استعادة منخفضة التعقيد نسبيًا ويمكن ضبطها فرديًا؛ لا تعد علاجًا لإصابة."},{"key":"WAC-EX-229","status":"مناسب","levels":"براعم وناشئون: مدى مريح وتحكم كامل؛ يضبط الحجم وفق الاستجابة.","pre":"غياب الألم أو الدوار، وإتقان الوضع الأساسي، وتوفير سطح ومساحة آمنين.","reg":"تقليل المدى والسرعة، أو أداء الحركة دون مقاومة وبالاستناد عند الحاجة.","prog":"زيادة عنصر واحد فقط تدريجيًا (المدى أو التنسيق أو السرعة) مع ثبات التحكم.","why":"مهمة تحريك/اتزان/استعادة منخفضة التعقيد نسبيًا ويمكن ضبطها فرديًا؛ لا تعد علاجًا لإصابة."},{"key":"WAC-EX-230","status":"مناسب","levels":"براعم وناشئون: مدى مريح وتحكم كامل؛ يضبط الحجم وفق الاستجابة.","pre":"غياب الألم أو الدوار، وإتقان الوضع الأساسي، وتوفير سطح ومساحة آمنين.","reg":"تقليل المدى والسرعة، أو أداء الحركة دون مقاومة وبالاستناد عند الحاجة.","prog":"زيادة عنصر واحد فقط تدريجيًا (المدى أو التنسيق أو السرعة) مع ثبات التحكم.","why":"مهمة تحريك/اتزان/استعادة منخفضة التعقيد نسبيًا ويمكن ضبطها فرديًا؛ لا تعد علاجًا لإصابة."},{"key":"WAC-EX-231","status":"مناسب","levels":"براعم وناشئون: مدى مريح وتحكم كامل؛ يضبط الحجم وفق الاستجابة.","pre":"غياب الألم أو الدوار، وإتقان الوضع الأساسي، وتوفير سطح ومساحة آمنين.","reg":"تقليل المدى والسرعة، أو أداء الحركة دون مقاومة وبالاستناد عند الحاجة.","prog":"زيادة عنصر واحد فقط تدريجيًا (المدى أو التنسيق أو السرعة) مع ثبات التحكم.","why":"مهمة تحريك/اتزان/استعادة منخفضة التعقيد نسبيًا ويمكن ضبطها فرديًا؛ لا تعد علاجًا لإصابة."},{"key":"WAC-EX-232","status":"مناسب","levels":"براعم وناشئون: مدى مريح وتحكم كامل؛ يضبط الحجم وفق الاستجابة.","pre":"غياب الألم أو الدوار، وإتقان الوضع الأساسي، وتوفير سطح ومساحة آمنين.","reg":"تقليل المدى والسرعة، أو أداء الحركة دون مقاومة وبالاستناد عند الحاجة.","prog":"زيادة عنصر واحد فقط تدريجيًا (المدى أو التنسيق أو السرعة) مع ثبات التحكم.","why":"مهمة تحريك/اتزان/استعادة منخفضة التعقيد نسبيًا ويمكن ضبطها فرديًا؛ لا تعد علاجًا لإصابة."}]''') as List).cast<Map<String, dynamic>>();
    var inserted = 0;
    await db.transaction((txn) async {
      for (final item in items) {
        final rows = await txn.query('exercise_library', columns:['id'],
          where:'catalog_key = ?', whereArgs:[item['key']], limit:1);
        if (rows.isEmpty) continue;
        final exerciseId = rows.first['id'] as int;
        for (final age in const ['براعم','ناشئون']) {
          final key = '${item['key']}:$age:suitability:v1';
          final existing = await txn.query('exercise_population_suitability',
            columns:['id'], where:'suitability_key = ?', whereArgs:[key], limit:1);
          if (existing.isNotEmpty) continue;
          await txn.insert('exercise_population_suitability', {
            'suitability_key':key,'exercise_id':exerciseId,'age_group':age,
            'suitability_status':item['status'],
            'training_level_guidance':item['levels'],
            'prerequisites':item['pre'],'regression_guidance':item['reg'],
            'progression_guidance':item['prog'],'rationale':item['why'],
            'evidence_basis':'scientific_principles_inference',
            'review_status':'pending_scientific_review',
            'coach_approval_status':'pending_coach_review',
            'created_at':now,'updated_at':now
          }, conflictAlgorithm:ConflictAlgorithm.ignore);
          inserted++;
        }
      }
    });
    return inserted;
  }

  Future<int> ensureYouthFunctionalWrestlingSuitabilityV1() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final items = (jsonDecode(r'''[{"key":"WAC-EX-081","status":"مناسب","levels":"جميع المستويات؛ يبدأ ببطء ومسافة قصيرة","pre":"إتقان الوقفة الأساسية ومسافة آمنة بين القدمين.","reg":"تقليل المسافة والسرعة مع التوقف بين الاتجاهات.","prog":"زيادة سرعة أو مسافة الحركة تدريجيًا مع ثبات الوقفة.","why":"مهارة حركية أساسية منخفضة التعقيد نسبيًا."},{"key":"WAC-EX-082","status":"مناسب","levels":"جميع المستويات؛ براعم بمدى جانبي محدود","pre":"القدرة على التحرك دون تقاطع القدمين أو فقد قاعدة الارتكاز.","reg":"خطوات جانبية قصيرة وبطيئة.","prog":"زيادة مدى الحركة أو سرعة الاستجابة تدريجيًا.","why":"يتطلب تحكمًا جانبيًا يمكن تدرجه بالمدى والسرعة."},{"key":"WAC-EX-083","status":"مناسب بشروط","levels":"براعم: شريك متعاون ومسار واسع؛ ناشئون: جميع المستويات مع تحكم","pre":"اتفاق الشريكين والحفاظ على مسافة آمنة دون تماس مفاجئ.","reg":"دوران حول علامة أرضية بدل الشريك.","prog":"زيادة سرعة الدوران أو تقليل المسافة تدريجيًا.","why":"التفاعل مع الشريك يضيف عدم توقع؛ يبدأ بمسار متوقع."},{"key":"WAC-EX-084","status":"مناسب بشروط","levels":"براعم: إيقاع بطيء واتجاهات محدودة؛ ناشئون: جميع المستويات مع زيادة عدم التوقع","pre":"شريك متعاون، مسافة كافية، إشارة توقف واضحة.","reg":"مرآة مع مدرب أو علامات ثابتة.","prog":"زيادة سرعة أو تنوع الإشارات تدريجيًا دون اصطدام.","why":"تدريب إدراكي حركي؛ صعوبته تتغير بعدد الخيارات وسرعة الإشارة."},{"key":"WAC-EX-085","status":"مناسب","levels":"جميع المستويات؛ يبدأ بإشارة واحدة ومدى منخفض","pre":"إتقان تغيير المستوى دون سقوط أو فرط انحناء الظهر.","reg":"تغيير مستوى بطيء دون إشارة.","prog":"زيادة سرعة الإشارة أو تنوعها تدريجيًا.","why":"مهمة حركة فردية يمكن التحكم في تعقيدها."},{"key":"WAC-EX-086","status":"مناسب بشروط","levels":"براعم: لمس علامة مرتفعة ومدى قصير؛ ناشئون: جميع المستويات حسب التوازن","pre":"إتقان خفض المستوى والعودة للوقفة دون تحميل مفاجئ على الركبة.","reg":"لمس علامة أعلى أو تقليل سرعة العودة.","prog":"خفض العلامة أو زيادة سرعة الاستجابة تدريجيًا.","why":"تتغير متطلبات الاتزان مع انخفاض الهدف وسرعة العودة."},{"key":"WAC-EX-087","status":"مناسب بشروط","levels":"براعم: حركة متوقعة دون منافسة؛ ناشئون: جميع المستويات مع قراءة الشريك","pre":"شريك متعاون وتحديد مسافة اشتباك آمنة وإشارة توقف.","reg":"اقتراب وابتعاد من علامات أرضية.","prog":"زيادة تغيرات الشريك تدريجيًا بعد فهم المسافة.","why":"مهارة توقيت ومسافة؛ لا تبدأ بمقاومة أو خداع سريع."},{"key":"WAC-EX-088","status":"مناسب بشروط","levels":"براعم: خطوة اختراق بطيئة إلى علامة؛ ناشئون: جميع المستويات بعد إتقان التقنية","pre":"تعلم وضع القدم والركبة واتجاه الجذع دون مقاومة.","reg":"خطوة أمامية إلى علامة دون خفض عميق.","prog":"زيادة سرعة الخطوة أو دقة الهدف تدريجيًا.","why":"مهارة هجومية أساسية ينبغي تعلمها قبل إدخال مقاومة."},{"key":"WAC-EX-089","status":"مناسب بشروط","levels":"براعم: تغيير زاوية بسيط دون مقاومة؛ ناشئون: متوسط/متقدم بعد إتقان الاختراق","pre":"إتقان الاختراق الأساسي والتحكم في القدمين والجذع.","reg":"اختراق ثم توقف قبل تغيير الزاوية.","prog":"زيادة تعقيد الزاوية أو السرعة تدريجيًا.","why":"تجمع بين دخول وتغيير زاوية؛ يفضل فصل مكوناتها أولًا."},{"key":"WAC-EX-090","status":"مناسب بشروط","levels":"براعم: إشارة متوقعة وبطيئة؛ ناشئون: جميع المستويات مع ضبط الاستجابة","pre":"شريك يعطي إشارة واضحة وفتحًا آمنًا دون دفع أو اصطدام.","reg":"اختراق إلى علامة عند إشارة المدرب.","prog":"زيادة عدم توقع توقيت الإشارة تدريجيًا.","why":"التوقيت يتعلم من إشارات آمنة قبل التفاعل المفتوح."},{"key":"WAC-EX-091","status":"مناسب بشروط","levels":"براعم: وضع إنهاء دون مقاومة؛ ناشئون: جميع المستويات مع شريك متعاون","pre":"إتقان الدخول، شريك متعاون، عدم إكمال إسقاط أو حمل غير متحكم.","reg":"الوصول إلى وضع الإنهاء دون شريك.","prog":"زيادة واقعية الوضع تدريجيًا دون إضافة إسقاط غير مأذون.","why":"تدريب وضع نهائي فني مع إبقاء الشريك آمنًا."},{"key":"WAC-EX-092","status":"مناسب بشروط","levels":"براعم: تسلسل بطيء ومجزأ؛ ناشئون: متوسط/متقدم بعد إتقان المكونات","pre":"إتقان الدخول والمتابعة منفصلين، شريك متعاون، حماية الرأس والظهر.","reg":"تدريب تغيير الزاوية دون شريك أو بعد توقف الحركة.","prog":"ربط المراحل تدريجيًا مع الحفاظ على محاذاة آمنة.","why":"سلسلة مهارية متعددة المراحل تحتاج إتقان كل جزء."},{"key":"WAC-EX-093","status":"مناسب بشروط","levels":"جميع المستويات في سرعة تعليمية؛ براعم دون مقاومة","pre":"تعليم وضع الرأس والذراع وفق تقنية المدرب دون ضغط على الرقبة.","reg":"أداء بطيء دون شريك أو على دمية.","prog":"زيادة سرعة التنفيذ فقط بعد ثبات المحاذاة.","why":"وضع الرأس والذراع حساس للسلامة؛ لا يضاف ضغط على الرقبة."},{"key":"WAC-EX-094","status":"مناسب","levels":"جميع المستويات؛ يبدأ بمدى حركة مريح","pre":"القدرة على تغيير مستوى الحوض مع بقاء التوازن.","reg":"مدى تغيير أصغر مع دعم بصري.","prog":"زيادة سرعة الإشارة أو عمق تغيير المستوى تدريجيًا.","why":"مهمة تحكم وضعي فردية منخفضة المخاطر نسبيًا."},{"key":"WAC-EX-095","status":"مناسب بشروط","levels":"براعم: تعليم الاقتراب دون تماس؛ ناشئون: جميع المستويات مع شريك متعاون","pre":"الشريك متعاون، تماس تدريجي، عدم ضغط الرأس أو الرقبة.","reg":"اقتراب إلى مسافة محددة دون تماس.","prog":"زيادة دقة التوقيت والتماس تدريجيًا تحت إشراف.","why":"الكلينش يتضمن تماسًا جسديًا؛ يبدأ بالمسافة قبل الاشتباك."},{"key":"WAC-EX-096","status":"مناسب بشروط","levels":"براعم: مقاومة خفيفة ومتوقعة؛ ناشئون: جميع المستويات مع ضبط الشريك","pre":"موافقة الشريكين، قبضة قانونية، لا ليّ للأصابع أو المفاصل.","reg":"تبادل مواضع الذراع دون مقاومة.","prog":"زيادة مقاومة الشريك تدريجيًا دون شد الأصابع.","why":"منازلة القبضة تتأثر بفارق القوة؛ لا تستخدم مقاومة قصوى."},{"key":"WAC-EX-097","status":"مناسب بشروط","levels":"براعم: تبادل بطيء دون منافسة؛ ناشئون: جميع المستويات مع شريك متقارب","pre":"تعلم وضع الذراع الداخلي والخارجي، شريك متعاون، دون دفع الرأس.","reg":"حركة الذراعين منفردة دون شريك.","prog":"زيادة الإيقاع تدريجيًا مع ثبات التوازن.","why":"مهارة كلينش أساسية؛ يبدأ التبادل بطيئًا ومتوقعًا."},{"key":"WAC-EX-098","status":"مناسب بشروط","levels":"براعم: تحرير قبضة خفيفة دون شد الأصابع؛ ناشئون: جميع المستويات مع شريك متعاون","pre":"قبضة قانونية خفيفة، عدم ثني الأصابع أو سحبها بعنف.","reg":"تدريب تحرير القبضة على منشفة أو دون شريك.","prog":"زيادة المقاومة تدريجيًا مع منع الشد المفصلي.","why":"تفاعل القبضة قد يجهد الأصابع؛ يلزم ضبط المقاومة."},{"key":"WAC-EX-099","status":"مناسب بشروط","levels":"براعم: مدى صغير وقوة منخفضة؛ ناشئون: جميع المستويات مع تحكم","pre":"حركة ضمن مدى مريح للكتف والمرفق دون نفض أو ليّ.","reg":"سحب مطاط خفيف في الاتجاهين.","prog":"زيادة المقاومة أو المدى تدريجيًا مع ثبات المفصل.","why":"سحب الشريك يجب أن يبقى دون شد مفاجئ أو ألم."},{"key":"WAC-EX-100","status":"مناسب بشروط","levels":"براعم: تبادل بطيء ومقاومة خفيفة؛ ناشئون: جميع المستويات","pre":"قبضة آمنة، تبادل متفق عليه، عدم شد الأصابع أو المفاصل.","reg":"سحب مطاطي متبادل أو حركة دون مقاومة.","prog":"زيادة سرعة التبادل تدريجيًا مع الحفاظ على الوقفة.","why":"تغير اتجاه السحب يرفع متطلبات التحكم بالقبضة."},{"key":"WAC-EX-101","status":"مناسب بشروط","levels":"براعم: ضغط خفيف متوقع؛ ناشئون: جميع المستويات مع ضبط الشريك","pre":"موافقة الشريكين، رسغ ومرفق دون ألم، عدم حبس النفس.","reg":"ضغط على مطاط خفيف أو دفع ثابت دون شريك.","prog":"زيادة المقاومة تدريجيًا دون دفع مفاجئ.","why":"الضغط المتبادل يجب ألا يتحول إلى منافسة قصوى."},{"key":"WAC-EX-102","status":"مناسب بشروط","levels":"براعم: شريك متقارب القوة ومقاومة منخفضة؛ ناشئون: جميع المستويات بإشراف","pre":"اتفاق الشريكين، مقاومة متدرجة، مسافة قصيرة ومسار خالٍ.","reg":"دفع مطاطي أو دفع ثابت دون شريك.","prog":"زيادة المقاومة أو المسافة تدريجيًا وليس معًا.","why":"دفع الشريك يتأثر بفرق الوزن والقوة؛ لا جرعة موحدة."},{"key":"WAC-EX-103","status":"مناسب بشروط","levels":"براعم: تحرير وضع الرأس دون ضغط؛ ناشئون: جميع المستويات مع مدرب مؤهل","pre":"منع الضغط على الرقبة أو ليّها، حركة متفق عليها وتوقف فوري عند الألم.","reg":"تدريب تحرير الذراع والعودة للوضع المحايد دون تماس على الرأس.","prog":"زيادة واقعية الوضع تدريجيًا مع بقاء الرقبة محايدة.","why":"الرقبة منطقة حساسة؛ يركز التدريب على تحرير آمن لا مقاومة عنيفة."},{"key":"WAC-EX-104","status":"مناسب بشروط","levels":"جميع المستويات مع قبضة خفيفة؛ براعم دون شد الأصابع","pre":"قبضة قانونية وخفيفة، عدم ليّ الرسغ أو سحب الأصابع.","reg":"تحرير منشفة أو مسكة ثابتة دون شريك.","prog":"زيادة مقاومة الشريك تدريجيًا دون ألم مفصلي.","why":"مهارة قبضة يمكن تعلمها بمقاومة منخفضة."},{"key":"WAC-EX-105","status":"مناسب بشروط","levels":"براعم: تعليم وضع الذراع دون مقاومة؛ ناشئون: متوسط/متقدم مع مدرب روماني","pre":"تقنية رومانية صحيحة، لا ليّ للكوع أو دفع مفصلي، شريك متعاون.","reg":"تعليم زاوية الذراع دون شريك.","prog":"زيادة المقاومة تدريجيًا دون ضغط على المفصل.","why":"زاوية الكوع في الكلينش تخصص فني؛ تتطلب إشرافًا وتجنب التحميل المفصلي."},{"key":"WAC-EX-106","status":"مناسب بشروط","levels":"براعم: استجابة متوقعة وبطيئة؛ ناشئون: جميع المستويات مع شريك متعاون","pre":"سحب خفيف ومتفق عليه، تعلم خطوة التوازن قبل زيادة السرعة.","reg":"خطوة خلفية عند إشارة المدرب دون شريك.","prog":"زيادة تغير توقيت السحب تدريجيًا.","why":"تدريب دفاعي يتطلب رد فعل وتوازن؛ يبدأ بسحب متوقع."},{"key":"WAC-EX-107","status":"مناسب بشروط","levels":"براعم: خفض الورك والعودة دون تماس أو ارتطام؛ ناشئون: جميع المستويات بعد إتقان التقنية","pre":"إتقان حركة الورك والعودة، شريك يعطي دخولًا بطيئًا، تجنب الارتطام العنيف.","reg":"Sprawl فردي إلى وضع منخفض ثم عودة بطيئة.","prog":"زيادة سرعة إشارة الشريك تدريجيًا دون زيادة صدمة الهبوط.","why":"الدفاع يتضمن حركة سريعة نحو الأرض؛ يجب التحكم في الهبوط والعودة."},{"key":"WAC-EX-108","status":"مناسب بشروط","levels":"جميع المستويات في تدريب بطيء؛ براعم دون ضغط أو مقاومة","pre":"تعليم توجيه المهاجم بعيدًا عن خط الساق دون ضغط الرقبة أو دفع الرأس.","reg":"تدريب وضع الذراع والرأس على علامة أو دمية.","prog":"زيادة التفاعل تدريجيًا مع الحفاظ على الرقبة محايدة.","why":"الدفاع الفني حساس لموضع الرأس والذراع؛ يمنع الضغط على الرقبة."},{"key":"WAC-EX-109","status":"مناسب","levels":"جميع المستويات مع سرعة ومسافة متدرجة","pre":"إتقان الخطوة الجانبية والتوازن قبل إدخال الشريك.","reg":"خطوة جانبية حول علامة أرضية.","prog":"زيادة سرعة إشارة الشريك تدريجيًا.","why":"حركة جانبية قابلة للتدرج ولا تتطلب مقاومة عالية."},{"key":"WAC-EX-110","status":"مناسب بشروط","levels":"براعم: تحرير بطيء دون شد؛ ناشئون: جميع المستويات مع شريك متعاون","pre":"قبضة خفيفة وعدم ليّ الرسغ أو شد الأصابع، عودة إلى الوقفة الآمنة.","reg":"تحرير الذراع من مطاط أو دون شريك.","prog":"زيادة مقاومة الشريك تدريجيًا مع منع الحركات المفاجئة.","why":"مهمة تحرير قبضة/ذراع تتطلب تحكمًا مفصليًا."},{"key":"WAC-EX-111","status":"مناسب بشروط","levels":"براعم: قاعدة دفاعية ثابتة دون مقاومة؛ ناشئون: جميع المستويات مع شريك متعاون","pre":"إتقان قاعدة القدمين ومحاذاة الركبتين، شريك يدخل ببطء.","reg":"تثبيت القاعدة على علامات أرضية دون شريك.","prog":"زيادة سرعة/اتجاه الدخول تدريجيًا مع ثبات المحاذاة.","why":"قاعدة الدفاع يجب أن تتعلم قبل مقاومة الاختراق."},{"key":"WAC-EX-112","status":"مناسب بشروط","levels":"براعم: وضعية دفاع دون ضغط؛ ناشئون: متوسط/متقدم مع مدرب مؤهل","pre":"ضغط مضبوط دون تحميل الرقبة أو دفع الرأس، شريك متعاون.","reg":"تدريب وضع الكتف والمسافة دون تماس قوي.","prog":"زيادة مقاومة الشريك تدريجيًا مع مراقبة الرقبة والكتف.","why":"التماس بالكتف قد ينتج أحمالًا غير متوقعة؛ يمنع الضغط العنيف."},{"key":"WAC-EX-113","status":"مناسب بشروط","levels":"براعم: انتقال فني بطيء ومخطط؛ ناشئون: جميع المستويات بعد إتقان الدفاع والهجوم منفصلين","pre":"إتقان عناصر الدفاع والهجوم منفردة، شريك متعاون، لا اندفاع عشوائي.","reg":"إشارة دفاع ثم انتقال إلى هجوم على علامة دون شريك.","prog":"زيادة عدم توقع الإشارة تدريجيًا بعد ثبات التقنية.","why":"الانتقال المركب يحتاج إتقان مرحلتيه قبل ربطهما."},{"key":"WAC-EX-114","status":"مناسب بشروط","levels":"براعم: تسلسل بطيء ومجزأ؛ ناشئون: جميع المستويات بعد إتقان الهجوم والدفاع","pre":"إتقان سحب الأطراف واستعادة الوقفة، شريك متعاون وإشارة توقف.","reg":"إلغاء الهجوم والعودة للوقفة دون شريك.","prog":"زيادة سرعة التحول تدريجيًا دون فقد الوضع الدفاعي.","why":"تغير الموقف يتطلب قرارًا سريعًا؛ يبدأ بتسلسل مخطط."},{"key":"WAC-EX-115","status":"مناسب بشروط","levels":"براعم: إنهاء على دمية أو شريك متعاون دون إسقاط؛ ناشئون: جميع المستويات تحت إشراف مدرب حرة","pre":"إتقان الدخول والسيطرة على الزاوية، شريك متعاون، منطقة هبوط آمنة.","reg":"تغيير الزاوية حول علامة أو دمية.","prog":"زيادة سرعة المتابعة تدريجيًا مع عدم إضافة إسقاط غير متحكم.","why":"مهارة إنهاء حرة مع شريك تتطلب ضبط الهبوط والتواصل."},{"key":"WAC-EX-116","status":"مناسب بشروط","levels":"براعم: تعليم من وضع ثابت دون مقاومة؛ ناشئون: جميع المستويات بعد إتقان الدخول","pre":"إتقان وضع الركبة ومحاذاة الرأس والظهر، شريك متعاون.","reg":"إنهاء الحركة على دمية أو علامة.","prog":"زيادة مقاومة الشريك تدريجيًا بعد ثبات المسار الفني.","why":"وضع الركبة يغير قاعدة الدعم؛ يجب تعلم الإنهاء ببطء."},{"key":"WAC-EX-117","status":"مناسب بشروط","levels":"براعم: دوران حول علامة/دمية؛ ناشئون: جميع المستويات بعد إتقان السيطرة على الساق","pre":"سيطرة فنية آمنة على الساق وعدم ليّ مفصل الشريك أو إسقاطه بعنف.","reg":"دوران حول دمية أو علامة دون شريك.","prog":"زيادة تفاعل الشريك تدريجيًا مع منع الالتواء المفصلي.","why":"تغيير الزاوية بعد السيطرة يتطلب توازنًا وتجنب ليّ الطرف."},{"key":"WAC-EX-118","status":"مناسب بشروط","levels":"براعم: دمية خفيفة ومسار مبسط؛ ناشئون: جميع المستويات مع مدرب روماني","pre":"إتقان مسار الرمي على دمية مناسبة ومنطقة هبوط آمنة.","reg":"أداء أجزاء الرمية دون رفع الدمية أو من وضع ثابت.","prog":"زيادة مدى/سرعة الرمية تدريجيًا بعد إتقان مسارها.","why":"الدمية تقلل مخاطر الشريك لكنها لا تلغي متطلبات الرمي والهبوط."},{"key":"WAC-EX-119","status":"مناسب بشروط","levels":"براعم: تعلم المسكة والمسار دون رفع؛ ناشئون: متوسط/متقدم مع مدرب روماني","pre":"إتقان مسكة الحزام ونقاط الارتكاز، دمية مناسبة، منطقة خالية.","reg":"تدريب المسكة وحركة القدمين دون رمي.","prog":"زيادة تعقيد الرمية تدريجيًا مع بقاء التحكم في الدمية.","why":"رميات الحزام تتطلب تنسيقًا عاليًا وإشرافًا متخصصًا."},{"key":"WAC-EX-120","status":"مناسب بشروط","levels":"براعم: دوران وسحب بطيء دون شد المفصل؛ ناشئون: جميع المستويات مع شريك متعاون","pre":"سحب الذراع ضمن مدى مريح، عدم ليّ الكتف أو المرفق، دوران الجذع بتحكم.","reg":"دوران الجذع دون شريك أو سحب مطاط خفيف.","prog":"زيادة مقاومة الشريك تدريجيًا دون ألم أو شد مفصلي.","why":"التنسيق بين دوران الجذع والذراع فني؛ يمنع استخدام الذراع كرافعة مفصلية."}]''') as List).cast<Map<String, dynamic>>();
    var inserted = 0;
    await db.transaction((txn) async {
      for (final item in items) {
        final rows = await txn.query('exercise_library', columns:['id'],
          where:'catalog_key = ?', whereArgs:[item['key']], limit:1);
        if (rows.isEmpty) continue;
        final exerciseId = rows.first['id'] as int;
        for (final age in const ['براعم','ناشئون']) {
          final key = '${item['key']}:$age:suitability:v1';
          final existing = await txn.query('exercise_population_suitability',
            columns:['id'], where:'suitability_key = ?', whereArgs:[key], limit:1);
          if (existing.isNotEmpty) continue;
          await txn.insert('exercise_population_suitability', {
            'suitability_key':key,'exercise_id':exerciseId,'age_group':age,
            'suitability_status':item['status'],
            'training_level_guidance':item['levels'],
            'prerequisites':item['pre'],'regression_guidance':item['reg'],
            'progression_guidance':item['prog'],'rationale':item['why'],
            'evidence_basis':'scientific_principles_inference',
            'review_status':'pending_scientific_review',
            'coach_approval_status':'pending_coach_review',
            'created_at':now,'updated_at':now
          }, conflictAlgorithm:ConflictAlgorithm.ignore);
          inserted++;
        }
      }
    });
    return inserted;
  }


}
