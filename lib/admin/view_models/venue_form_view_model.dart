import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../shared/models/venue.dart';
import '../services/manage_service.dart';
import '../widgets/widgets.dart' show campusCentre;

class VenueFormViewModel extends ChangeNotifier {
  VenueFormViewModel(this.venue)
    : lat = venue?.latitude ?? campusCentre.latitude,
      lng = venue?.longitude ?? campusCentre.longitude;

  final Venue? venue;
  double lat;
  double lng;
  bool showErrors = false;

  String get coordinates =>
      Venue(id: '', building: '', latitude: lat, longitude: lng).coordinates;

  void dropPin(LatLng point) {
    double round(double v) => (v * 10000).round() / 10000;
    lat = round(point.latitude);
    lng = round(point.longitude);
    notifyListeners();
  }

  Future<bool> save(String building, String floor, String roomCode) async {
    final name = building.trim();
    final floorText = floor.trim();
    final room = roomCode.trim();
    if (name.isEmpty || !RegExp(r'^\d+$').hasMatch(floorText) || room.isEmpty) {
      showErrors = true;
      notifyListeners();
      return false;
    }
    await ManageService.saveVenue(
      existing: venue,
      building: name,
      floor: floorText,
      roomCode: room,
      latitude: lat,
      longitude: lng,
    );
    return true;
  }
}
