import 'assigned_location.dart';
import 'tarumt_campus.dart';

class ReporterCampusMap {
  const ReporterCampusMap(
    this.id,
    this.name,
    this.map,
    this.locations, {
    this.attribution,
  });

  final String id;
  final String name;
  final TarumtCampus? map;
  final List<AssignedLocation> locations;
  final String? attribution;

  factory ReporterCampusMap.fromJson(
    Map<String, dynamic> json,
    List<AssignedLocation> assignments,
  ) {
    final id = json['id'] as String;
    final locations = assignments
        .where((location) => location.campusId == id)
        .toList();
    TarumtCampus? map;
    String? attribution;
    if (json['map_geojson'] case final Map<String, dynamic> geojson) {
      if (geojson['attribution'] case final String text) attribution = text;
      try {
        map = TarumtCampus.fromFeatures(
          geojson,
          assignedVenues: [
            for (final location in locations)
              if (location.point case final point?)
                (
                  id: location.id,
                  name:
                      '${location.block} · ${location.floor} · ${location.room}',
                  point: point,
                ),
          ],
        );
      } on FormatException {
        // The assigned venue list remains usable while an administrator fixes the map.
      }
    }
    return ReporterCampusMap(
      id,
      json['name'] as String,
      map,
      locations,
      attribution: attribution,
    );
  }
}
