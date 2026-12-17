class Trip {
  // Persistent identifier.
  final String? persistentId;

  final String name;
  final String destination;

  final DateTime startDate;
  final DateTime endDate;

  final double? budget;
  final int participants;

  final String notes;

  const Trip({
    this.persistentId,
    required this.name,
    required this.destination,
    required this.startDate,
    required this.endDate,
    this.budget,
    required this.participants,
    this.notes = '',
  });

  // Unique identifier.
  String get id =>
      persistentId ??
      '${startDate.millisecondsSinceEpoch}_${name.trim().toLowerCase()}';

  // Copy trip while preserving its original ID.
  Trip copyWith({
    String? name,
    String? destination,
    DateTime? startDate,
    DateTime? endDate,
    double? budget,
    int? participants,
    String? notes,
  }) {
    return Trip(
      // Important: keep the same ID when the name changes.
      persistentId: id,
      name: name ?? this.name,
      destination: destination ?? this.destination,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      budget: budget ?? this.budget,
      participants: participants ?? this.participants,
      notes: notes ?? this.notes,
    );
  }

  // Convert trip data to database Map.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'destination': destination,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'budget': budget,
      'participants': participants,
      'notes': notes,
    };
  }

  // Create trip from database Map.
  factory Trip.fromMap(Map<String, dynamic> map) {
    return Trip(
      persistentId: map['id'] as String?,
      name: map['name'] as String,
      destination: map['destination'] as String,
      startDate: DateTime.parse(map['startDate'] as String),
      endDate: DateTime.parse(map['endDate'] as String),
      budget: (map['budget'] as num?)?.toDouble(),
      participants: (map['participants'] as num).toInt(),
      notes: (map['notes'] as String?) ?? '',
    );
  }
}
