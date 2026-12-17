enum ParticipantRole { leader, member }

enum InvitationStatus { pending, accepted, rejected }

class Participant {
  final String id;
  final String name;
  final String email;
  final ParticipantRole role;
  final InvitationStatus status;
  final DateTime joinedAt;

  const Participant({
    required this.id,
    required this.name,
    required this.email,
    this.role = ParticipantRole.member,
    this.status = InvitationStatus.pending,
    required this.joinedAt,
  });

  // Check whether this participant is the trip leader.
  bool get isLeader => role == ParticipantRole.leader;

  // Convert participant data to Map.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'role': role.name,
      'status': status.name,
      'joinedAt': joinedAt.toIso8601String(),
    };
  }

  // Create participant from Map.
  factory Participant.fromMap(Map<String, dynamic> map) {
    return Participant(
      id: map['id'] as String,
      name: map['name'] as String,
      email: map['email'] as String,
      role: ParticipantRole.values.firstWhere(
        (item) => item.name == map['role'],
        orElse: () => ParticipantRole.member,
      ),
      status: InvitationStatus.values.firstWhere(
        (item) => item.name == map['status'],
        orElse: () => InvitationStatus.pending,
      ),
      joinedAt: DateTime.parse(map['joinedAt'] as String),
    );
  }

  // Copy participant with updated information.
  Participant copyWith({
    String? name,
    String? email,
    ParticipantRole? role,
    InvitationStatus? status,
  }) {
    return Participant(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      status: status ?? this.status,
      joinedAt: joinedAt,
    );
  }
}
