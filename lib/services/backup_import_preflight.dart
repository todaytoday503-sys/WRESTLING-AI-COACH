import 'dart:convert';

/// Read-only preflight validation for WRESTLING_AI_COACH_BACKUP v1.
///
/// This class deliberately does not open or modify a SQLite database. It
/// validates the backup envelope, row shapes, duplicate primary keys, and
/// known foreign-key relationships before any importer is allowed to write.
class BackupImportPreflightReport {
  const BackupImportPreflightReport({
    required this.format,
    required this.version,
    required this.tableCounts,
  });

  final String format;
  final int version;
  final Map<String, int> tableCounts;

  int get totalRecords =>
      tableCounts.values.fold<int>(0, (sum, count) => sum + count);
}

class BackupImportPreflight {
  static const String expectedFormat = 'WRESTLING_AI_COACH_BACKUP';
  static const int supportedVersion = 1;

  static const List<String> requiredTables = [
    'teams',
    'athletes',
    'weight_records',
    'test_records',
  ];

  /// Known relationships represented by the v1 backup schema.
  static const List<_ForeignKey> _foreignKeys = [
    _ForeignKey('athletes', 'team_id', 'teams'),
    _ForeignKey('weight_records', 'athlete_id', 'athletes'),
    _ForeignKey('test_records', 'athlete_id', 'athletes'),
    _ForeignKey('training_program_reviews', 'program_id', 'training_programs'),
    _ForeignKey('training_sessions', 'program_id', 'training_programs'),
    _ForeignKey('training_session_reviews', 'session_id', 'training_sessions'),
    _ForeignKey('training_load_records', 'session_id', 'training_sessions'),
    _ForeignKey('training_load_records', 'athlete_id', 'athletes'),
    _ForeignKey('athlete_response_records', 'session_id', 'training_sessions'),
    _ForeignKey('athlete_response_records', 'athlete_id', 'athletes'),
    _ForeignKey('session_exercises', 'session_id', 'training_sessions'),
    _ForeignKey('session_exercises', 'exercise_id', 'exercise_library'),
    _ForeignKey('scientific_reference_pages', 'reference_id', 'scientific_references'),
    _ForeignKey('knowledge_rule_sources', 'rule_id', 'knowledge_rules'),
    _ForeignKey('knowledge_rule_sources', 'reference_id', 'scientific_references'),
    _ForeignKey('knowledge_rule_reviews', 'rule_id', 'knowledge_rules'),
    _ForeignKey('knowledge_rule_versions', 'rule_id', 'knowledge_rules'),
    _ForeignKey('knowledge_rule_change_log', 'rule_id', 'knowledge_rules'),
    _ForeignKey('exercise_knowledge_links', 'exercise_id', 'exercise_library'),
    _ForeignKey('exercise_knowledge_links', 'rule_id', 'knowledge_rules'),
    _ForeignKey('training_capacity_change_log', 'capacity_id', 'training_capacity_catalog'),
  ];

  static BackupImportPreflightReport validate(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      rethrow;
    }

    if (decoded is! Map) {
      throw const FormatException('جذر ملف النسخة الاحتياطية يجب أن يكون كائن JSON');
    }
    final backup = Map<String, dynamic>.from(decoded);
    if (backup['format'] != expectedFormat ||
        backup['version'] != supportedVersion) {
      throw const FormatException(
        'صيغة النسخة الاحتياطية أو إصدارها غير مدعوم',
      );
    }

    for (final table in requiredTables) {
      if (backup[table] is! List) {
        throw FormatException('القائمة الأساسية $table مفقودة أو غير صالحة');
      }
    }

    final rowsByTable = <String, List<Map<String, dynamic>>>{};
    final counts = <String, int>{};

    for (final entry in backup.entries) {
      final value = entry.value;
      if (value is! List) continue;
      final rows = <Map<String, dynamic>>[];
      for (var index = 0; index < value.length; index++) {
        final row = value[index];
        if (row is! Map) {
          throw FormatException(
            'السجل رقم ${index + 1} داخل ${entry.key} ليس كائنًا صالحًا',
          );
        }
        rows.add(Map<String, dynamic>.from(row));
      }
      rowsByTable[entry.key] = rows;
      counts[entry.key] = rows.length;
    }

    final idsByTable = <String, Set<Object>>{};
    for (final entry in rowsByTable.entries) {
      final ids = <Object>{};
      for (var index = 0; index < entry.value.length; index++) {
        final id = entry.value[index]['id'];
        if (id == null) continue;
        if (id is! int && id is! String) {
          throw FormatException('قيمة id غير صالحة في ${entry.key}');
        }
        if (!ids.add(id)) {
          throw FormatException('يوجد id مكرر ($id) داخل ${entry.key}');
        }
      }
      idsByTable[entry.key] = ids;
    }

    for (final relation in _foreignKeys) {
      final childRows = rowsByTable[relation.childTable];
      final parentIds = idsByTable[relation.parentTable];
      if (childRows == null || parentIds == null) continue;

      for (var index = 0; index < childRows.length; index++) {
        final foreignId = childRows[index][relation.foreignKey];
        if (foreignId == null) continue;
        if (!parentIds.contains(foreignId)) {
          throw FormatException(
            'مرجع غير موجود في ${relation.childTable}.${relation.foreignKey} '
            'للسجل رقم ${index + 1}: $foreignId',
          );
        }
      }
    }

    return BackupImportPreflightReport(
      format: expectedFormat,
      version: supportedVersion,
      tableCounts: Map.unmodifiable(counts),
    );
  }
}

class _ForeignKey {
  const _ForeignKey(this.childTable, this.foreignKey, this.parentTable);

  final String childTable;
  final String foreignKey;
  final String parentTable;
}
