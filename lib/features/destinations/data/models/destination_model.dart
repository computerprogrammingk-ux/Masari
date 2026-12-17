class DestinationModel {
  final String id;
  final String tripId;
  final String name;
  final String address;
  final String description;
  final double latitude;
  final double longitude;
  final DateTime createdAt;
  const DestinationModel({
    required this.id,
    required this.tripId,
    required this.name,
    required this.address,
    this.description = '',
    required this.latitude,
    required this.longitude,
    required this.createdAt,});
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tripId': tripId,
      'name': name,
      'address': address,
      'description': description,
      'latitude': latitude,
      'longitude': longitude,
      'createdAt': createdAt.toIso8601String(),};  }
  factory DestinationModel.fromMap(Map<String, dynamic> map) {
    return DestinationModel(
      id: map['id'] as String,
      tripId: map['tripId'] as String,
      name: map['name'] as String,
      address: map['address'] as String,
      description: (map['description'] as String?) ?? '',
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      createdAt: DateTime.parse(map['createdAt'] as String),);}
  DestinationModel copyWith({
    String? name,
    String? address,
    String? description,
    double? latitude,
    double? longitude,}) 
    {
    return DestinationModel(
      id: id,
      tripId: tripId,
      name: name ?? this.name,
      address: address ?? this.address,
      description: description ?? this.description,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      createdAt: createdAt,
    );}}
