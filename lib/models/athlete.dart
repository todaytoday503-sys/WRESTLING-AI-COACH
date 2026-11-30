class Athlete {
  final int? id;
  final String name;
  final String? birthDate;
  final double? heightCm;
  final String? biologicalMaturity;
  final String? notes;
  final String createdAt;

  const Athlete({
    this.id,
    required this.name,
    this.birthDate,
    this.heightCm,
    this.biologicalMaturity,
    this.notes,
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'birth_date': birthDate,
    'height_cm': heightCm,
    'biological_maturity': biologicalMaturity,
    'notes': notes,
    'created_at': createdAt,
  };

  factory Athlete.fromMap(Map<String, Object?> map) => Athlete(
    id: map['id'] as int?,
    name: map['name'] as String,
    birthDate: map['birth_date'] as String?,
    heightCm: (map['height_cm'] as num?)?.toDouble(),
    biologicalMaturity: map['biological_maturity'] as String?,
    notes: map['notes'] as String?,
    createdAt: map['created_at'] as String,
  );
}
