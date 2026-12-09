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

  factory TarumtCampus.fromGeoJson(String source) =>
      TarumtCampus.fromFeatures(jsonDecode(source) as Map<String, dynamic>);

  factory TarumtCampus.fromFeatures(
    Map<String, dynamic> data, {
    List<CampusVenue>? assignedVenues,
  }) {
    final areas = <CampusShape>[];
    final paths = <CampusShape>[];
    final venues = <CampusVenue>[];
    List<LatLng>? boundary;

    try {
      if (data['type'] != 'FeatureCollection') {
        throw const FormatException('Expected GeoJSON');
      }
      for (final feature in data['features'] as List) {
        final properties = feature['properties'] as Map;
        final geometry = feature['geometry'] as Map;
        final coordinates = geometry['coordinates'] as List;
        final kind = properties['kind'] as String? ?? '';
        switch (geometry['type']) {
          case 'Point':
            if (assignedVenues == null) {
              venues.add((
                id: properties['id'] as String,
                name: properties['name'] as String,
                point: _point(coordinates),
              ));
            }
          case 'LineString':
            paths.add((kind: kind, points: coordinates.map(_point).toList()));
          case 'Polygon':
            final points = (coordinates.first as List).map(_point).toList();
            if (kind == 'boundary') {
              if (boundary != null || points.toSet().length < 3) {
                throw const FormatException(
                  'Expected one campus boundary with at least three points',
                );
              }
              boundary = points.first == points.last
                  ? points
                  : [...points, points.first];
            } else {
              areas.add((kind: kind, points: points));
            }
        }
      }
    } on TypeError {
      throw const FormatException('Invalid campus map feature');
    } on StateError {
      throw const FormatException('Missing campus map geometry');
    } on RangeError {
      throw const FormatException('Incomplete campus map coordinates');
    }
    if (boundary == null) {
      throw const FormatException('Missing campus boundary');
    }
    return TarumtCampus._(boundary, areas, paths, assignedVenues ?? venues);
  }

  final List<LatLng> boundary;
  final List<CampusShape> areas;
  final List<CampusShape> paths;
  final List<CampusVenue> venues;
  final LatLngBounds bounds;

  TarumtCampus withVenues(Iterable<CampusVenue> locations) => TarumtCampus._(
    boundary,
    areas,
    paths,
    locations.where((venue) => contains(venue.point)).toList(),
  );

  CampusVenue? venue(String? id) =>
      venues.where((venue) => venue.id == id).firstOrNull;

  static LatLng _point(dynamic coordinates) {
    final latitude = (coordinates[1] as num).toDouble();
    final longitude = (coordinates[0] as num).toDouble();
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      throw const FormatException('Invalid campus coordinate');
    }
    return LatLng(latitude, longitude);
  }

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
