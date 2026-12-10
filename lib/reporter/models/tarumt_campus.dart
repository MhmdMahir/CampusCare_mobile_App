import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

const campusAsset = 'assets/tarumt/campus.geojson';
const campusBlue = Color(0xff0b86d4);

typedef CampusVenue = ({String id, String name, LatLng point});
typedef CampusSelection = ({LatLng point, CampusVenue? venue});
typedef CampusShape = ({String kind, List<LatLng> points});

class TarumtCampus {
  TarumtCampus._(this.boundary, this.areas, this.paths, this.venues)
    : bounds = LatLngBounds.fromPoints(boundary);

  static Future<TarumtCampus> load() async =>
      TarumtCampus.fromGeoJson(await rootBundle.loadString(campusAsset));

  factory TarumtCampus.fromGeoJson(String source) {
    final data = jsonDecode(source) as Map<String, dynamic>;
    final areas = <CampusShape>[];
    final paths = <CampusShape>[];
    final venues = <CampusVenue>[];
    late List<LatLng> boundary;

    for (final feature in data['features'] as List<dynamic>) {
      final properties = feature['properties'];
      final geometry = feature['geometry'];
      final coordinates = geometry['coordinates'] as List<dynamic>;
      final kind = properties['kind'] as String;
      switch (geometry['type']) {
        case 'Point':
          venues.add((
            id: properties['id'] as String,
            name: properties['name'] as String,
            point: _point(coordinates),
          ));
        case 'LineString':
          paths.add((kind: kind, points: coordinates.map(_point).toList()));
        case 'Polygon':
          final points = (coordinates.first as List).map(_point).toList();
          if (kind == 'boundary') {
            boundary = points;
          } else {
            areas.add((kind: kind, points: points));
          }
      }
    }

    return TarumtCampus._(boundary, areas, paths, venues);
  }

  final List<LatLng> boundary;
  final List<CampusShape> areas;
  final List<CampusShape> paths;
  final List<CampusVenue> venues;
  final LatLngBounds bounds;

  CampusVenue? venue(String? id) =>
      venues.where((venue) => venue.id == id).firstOrNull;

  static LatLng _point(dynamic coordinates) => LatLng(
    (coordinates[1] as num).toDouble(),
    (coordinates[0] as num).toDouble(),
  );

  bool contains(LatLng point) {
    if (!point.latitude.isFinite || !point.longitude.isFinite) return false;
    var inside = false;
    for (var i = 1; i < boundary.length; i++) {
      final a = boundary[i - 1];
      final b = boundary[i];
      if (_project(point, a, b).distanceSquared < 1e-20) return true;
      if ((a.latitude > point.latitude) != (b.latitude > point.latitude) &&
          point.longitude <
              (b.longitude - a.longitude) *
                      (point.latitude - a.latitude) /
                      (b.latitude - a.latitude) +
                  a.longitude) {
        inside = !inside;
      }
    }
    return inside;
  }

  LatLng clamp(LatLng point) {
    if (contains(point)) return point;
    var closestDistance = double.infinity;
    var closest = boundary.first;
    for (var i = 1; i < boundary.length; i++) {
      final a = boundary[i - 1];
      final shift = _project(point, a, boundary[i]);
      if (shift.distanceSquared < closestDistance) {
        closestDistance = shift.distanceSquared;
        closest = LatLng(point.latitude + shift.dy, point.longitude + shift.dx);
      }
    }
    return closest;
  }

  static Offset _project(LatLng point, LatLng a, LatLng b) {
    final edge = Offset(b.longitude - a.longitude, b.latitude - a.latitude);
    final start = Offset(
      a.longitude - point.longitude,
      a.latitude - point.latitude,
    );
    if (edge.distanceSquared == 0) return start;
    final t =
        (-(start.dx * edge.dx + start.dy * edge.dy) / edge.distanceSquared)
            .clamp(0.0, 1.0);
    return start + edge * t;
  }
}

class CampusCameraConstraint extends CameraConstraint {
  const CampusCameraConstraint(this.campus);
  final TarumtCampus campus;

  @override
  MapCamera constrain(MapCamera camera) {
    final center = campus.clamp(camera.center);
    return center == camera.center
        ? camera
        : camera.withPosition(center: center);
  }
}
