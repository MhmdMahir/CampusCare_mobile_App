class Venue {
  const Venue({
    this.id,
    required this.name,
    required this.description,
    this.latitude = 3.2155,
    this.longitude = 101.7265,
  });

  final int? id; // null until saved
  final String name;
  final String description;
  final double latitude;
  final double longitude;

  /// "3.2155° N, 101.7265° E"
  String get coordinates =>
      '${latitude.abs()}° ${latitude >= 0 ? 'N' : 'S'}, ${longitude.abs()}° ${longitude >= 0 ? 'E' : 'W'}';

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'description': description,
    'latitude': latitude,
    'longitude': longitude,
  };

  factory Venue.fromMap(Map<String, Object?> m) => Venue(
    id: m['id'] as int?,
    name: m['name'] as String,
    description: m['description'] as String,
    latitude: (m['latitude'] as num).toDouble(),
    longitude: (m['longitude'] as num).toDouble(),
  );

  @override
  String toString() =>
      'Venue{id: $id, name: $name, lat: $latitude, lng: $longitude}';
}
