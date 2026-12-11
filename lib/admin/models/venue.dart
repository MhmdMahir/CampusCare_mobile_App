class Venue {
  const Venue({
    required this.id,
    required this.building,
    this.floor,
    this.roomCode,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String building;
  final String? floor;
  final String? roomCode;
  final double? latitude;
  final double? longitude;

  static String labelOf(String building, String? floor, String? roomCode) {
    final detail = roomCode ?? floor;
    return detail == null ? building : '$building · $detail';
  }

  String get label => labelOf(building, floor, roomCode);

  String get coordinates => latitude == null || longitude == null
      ? 'No coordinates'
      : '${latitude!.abs()}° ${latitude! >= 0 ? 'N' : 'S'}, ${longitude!.abs()}° ${longitude! >= 0 ? 'E' : 'W'}';

  Map<String, Object?> toMap() => {
    'venue_id': id,
    'building': building,
    'floor': floor,
    'room_code': roomCode,
    'latitude': latitude,
    'longitude': longitude,
  };

  factory Venue.fromMap(Map<String, Object?> m) => Venue(
    id: m['venue_id'] as String,
    building: m['building'] as String,
    floor: m['floor'] as String?,
    roomCode: m['room_code'] as String?,
    latitude: (m['latitude'] as num?)?.toDouble(),
    longitude: (m['longitude'] as num?)?.toDouble(),
  );

  @override
  String toString() => 'Venue{id: $id, label: $label}';
}
