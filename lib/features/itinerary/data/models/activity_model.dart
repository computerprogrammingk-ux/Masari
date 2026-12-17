class ActivityModel {
  final String id;
  final String tripId;

  // Day number inside the trip.
  final int dayNumber;

  // Activity information.
  final String title;
  final String location;
  final String startTime;
  final String description;

  // Activity status.
  final bool isCompleted;

  final DateTime createdAt;

  const ActivityModel({
    required this.id,
    required this.tripId,
    required this.dayNumber,
    required this.title,
    this.location = '',
    required this.startTime,
    this.description = '',
    this.isCompleted = false,
    required this.createdAt,
  });

  // Convert activity to SQLite Map.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tripId': tripId,
      'dayNumber': dayNumber,
      'title': title,
      'location': location,
      'startTime': startTime,
      'description': description,
      'isCompleted': isCompleted ? 1 : 0,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  // Create activity from SQLite Map.
  factory ActivityModel.fromMap(Map<String, dynamic> map) {
    final completedValue = map['isCompleted'];

    return ActivityModel(
      id: map['id'] as String,
      tripId: map['tripId'] as String,
      dayNumber: (map['dayNumber'] as num).toInt(),
      title: map['title'] as String,
      location: (map['location'] as String?) ?? '',
      startTime: map['startTime'] as String,
      description: (map['description'] as String?) ?? '',
      isCompleted: completedValue == 1 || completedValue == true,
      createdAt:
          DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  // Copy activity with updated information.
  ActivityModel copyWith({
    int? dayNumber,
    String? title,
    String? location,
    String? startTime,
    String? description,
    bool? isCompleted,
  }) {
    return ActivityModel(
      id: id,
      tripId: tripId,
      dayNumber: dayNumber ?? this.dayNumber,
      title: title ?? this.title,
      location: location ?? this.location,
      startTime: startTime ?? this.startTime,
      description: description ?? this.description,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt,
    );
  }
}
