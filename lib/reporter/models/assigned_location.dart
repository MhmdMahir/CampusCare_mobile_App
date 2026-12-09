import 'package:latlong2/latlong.dart';

import 'campus_reports.dart';

class AssignedLocation {
  const AssignedLocation({
    required this.id,
    required this.campusId,
    required this.campus,
    required this.block,
    required this.floor,
    required this.room,
    required this.point,
  });

  final String id;
  final String campusId;
  final String campus;
  final String block;
  final String floor;
  final String room;
  final LatLng? point;

  Map<String, Object> toJson() => {
    'id': id,
    'campus_id': campusId,
    'campus': campus,
    'block': block,
    'floor': floor,
    'room': room,
    'latitude': ?point?.latitude,
    'longitude': ?point?.longitude,
  };

  String get label => [block, floor, room, campus].join(' · ');

  factory AssignedLocation.fromJson(Map<String, dynamic> json) =>
      AssignedLocation(
        id: json['id'] as String,
        campusId: json['campus_id'] as String,
        campus: json['campus'] as String,
        block: json['block'] as String,
        floor: json['floor'] as String,
        room: json['room'] as String,
        point: reportCoordinates(json),
      );
}
