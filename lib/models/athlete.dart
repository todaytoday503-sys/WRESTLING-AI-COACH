class Athlete {
  final int? id;
  final String name;
  final String? birthDate;
  final double? heightCm;
  final double? trainingExperienceYears;
  final String? biologicalMaturity;
  final String? notes;
  final String createdAt;
  final int? teamId;
  final String wrestlingStyle;
  final String trainingLevel;
  final String? teamName;
  /// Optional athlete sex; null preserves compatibility with existing profiles.
  final String? sex;

  const Athlete({
    this.id,
    required this.name,
    this.birthDate,
    this.heightCm,
    this.trainingExperienceYears,
    this.biologicalMaturity,
    this.notes,
    required this.createdAt,
    this.teamId,
    this.wrestlingStyle = 'حرة',
    this.trainingLevel = 'متوسط',
    this.teamName,
    this.sex,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'birth_date': birthDate,
    'height_cm': heightCm,
    'training_experience_years': trainingExperienceYears,
    'biological_maturity': biologicalMaturity,
    'notes': notes,
    'created_at': createdAt,
    'team_id': teamId,
    'wrestling_style': wrestlingStyle,
    'training_level': trainingLevel,
    'sex': sex,
  };

  factory Athlete.fromMap(Map<String, Object?> map) => Athlete(
    id: map['id'] as int?,
    name: map['name'] as String,
    birthDate: map['birth_date'] as String?,
    heightCm: (map['height_cm'] as num?)?.toDouble(),
    trainingExperienceYears: (map['training_experience_years'] as num?)?.toDouble(),
    biologicalMaturity: map['biological_maturity'] as String?,
    notes: map['notes'] as String?,
    createdAt: map['created_at'] as String,
    teamId: map['team_id'] as int?,
    wrestlingStyle: (map['wrestling_style'] as String?) ?? 'حرة',
    trainingLevel: (map['training_level'] as String?) ?? 'متوسط',
    teamName: map['team_name'] as String?,
    sex: map['sex'] as String?,
  );
}
