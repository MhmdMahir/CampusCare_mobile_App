import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';

import '../models/assigned_location.dart';
import '../models/campus_reports.dart';
import '../services/reporter_repository.dart';

enum ReportStep { issue, location, details, review, submitted }

class ReportFormViewModel extends ChangeNotifier {
  ReportFormViewModel(this._repository);

  final ReporterRepository _repository;
  final id = const Uuid().v4();
  final _photos = <String>[];
  List<String> get photos => List.unmodifiable(_photos);
  ReportStep step = ReportStep.issue;
  String? category;
  String? error;
  bool saving = false;
  bool pickingPhotos = false;
  CampusReport? submitted;

  bool loadingLocations = false;
  String? locationError;
  List<AssignedLocation> locations = const [];
  String? campusId;
  String? block;
  String? floor;
  String? room;
  bool _disposed = false;

  Iterable<AssignedLocation> get _campusLocations =>
      locations.where((location) => location.campusId == campusId);

  Iterable<AssignedLocation> get _blockLocations =>
      _campusLocations.where((location) => location.block == block);

  Iterable<AssignedLocation> get _floorLocations =>
      _blockLocations.where((location) => location.floor == floor);

  Map<String, String> get campuses => {
    for (final location in locations) location.campusId: location.campus,
  };

  Set<String> get blocks =>
      _campusLocations.map((location) => location.block).toSet();
  Set<String> get floors =>
      _blockLocations.map((location) => location.floor).toSet();
  Set<String> get rooms =>
      _floorLocations.map((location) => location.room).toSet();

  AssignedLocation? get location =>
      _floorLocations.where((location) => location.room == room).firstOrNull;

  void go(ReportStep value) {
    step = value;
    error = null;
    notifyListeners();
  }

  void selectCategory(String? value) {
    category = value;
    notifyListeners();
  }

  void showError(String message) {
    error = message;
    notifyListeners();
  }

  Future<void> loadLocations() async {
    if (loadingLocations) return;
    loadingLocations = true;
    locationError = null;
    notifyListeners();
    try {
      locations = List.unmodifiable(await _repository.assignedLocations());
      _selectDefaults();
    } catch (failure) {
      locations = const [];
      _selectDefaults();
      locationError = failure is ReporterException
          ? failure.message
          : 'Could not load assigned locations. Try again.';
    } finally {
      loadingLocations = false;
      if (!_disposed) notifyListeners();
    }
  }

  String? _validChoice(String? value, Iterable<String> options) =>
      options.contains(value)
      ? value
      : (options.length == 1 ? options.single : null);

  void _selectDefaults() {
    campusId = _validChoice(campusId, campuses.keys);
    block = _validChoice(block, blocks);
    floor = _validChoice(floor, floors);
    room = _validChoice(room, rooms);
  }

  void selectCampus(String? value) {
    campusId = value;
    block = floor = room = null;
    _locationChanged();
  }

  void selectBlock(String? value) {
    block = value;
    floor = room = null;
    _locationChanged();
  }

  void selectFloor(String? value) {
    floor = value;
    room = null;
    _locationChanged();
  }

  void selectRoom(String? value) {
    room = value;
    _locationChanged();
  }

  void _locationChanged() {
    _selectDefaults();
    error = null;
    notifyListeners();
  }

  void removePhoto(int index) {
    _photos.removeAt(index);
    notifyListeners();
  }

  Future<void> addPhotos() async {
    if (pickingPhotos || _photos.length >= 3) return;
    pickingPhotos = true;
    error = null;
    notifyListeners();
    final limit = 3 - _photos.length;
    try {
      final selected = await ImagePicker().pickMultiImage(
        limit: limit,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      for (final file in selected.take(limit)) {
        if (await file.length() <= 1048576) {
          final bytes = await file.readAsBytes();
          final encoded = base64Encode(bytes);
          if (bytes.length >= 12 &&
              (encoded.startsWith('/9j/') ||
                  encoded.startsWith('iVBORw0KGgo'))) {
            _photos.add(encoded);
            continue;
          }
        }
        error = 'Choose JPG or PNG photos up to 1 MB each.';
      }
    } catch (_) {
      error = 'Could not open photos. Try again.';
    } finally {
      pickingPhotos = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> submit({
    required String title,
    required String details,
    required String venue,
    required LatLng? point,
  }) async {
    if (saving) return;
    final assigned = location;
    if (!_repository.isDemo && assigned == null) {
      go(ReportStep.location);
      showError('Select a location assigned by your campus administrator.');
      return;
    }
    final reportPoint = assigned?.point ?? point;
    if (reportPoint == null) {
      go(ReportStep.location);
      showError('Choose where the issue occurred.');
      return;
    }
    final draft = ReportDraft(
      id: id,
      category: category!,
      venue: assigned?.label ?? venue,
      point: reportPoint,
      title: title.trim(),
      details: details.trim(),
      photos: photos,
      locationId: assigned?.id,
    );
    saving = true;
    error = null;
    notifyListeners();
    try {
      await _repository.submit(draft);
      submitted = CampusReport(draft, [
        (status: ReportStatus.pending, date: DateTime.now(), note: null),
      ]);
      step = ReportStep.submitted;
    } on LocationAssignmentException catch (failure) {
      if (_disposed) return;
      step = ReportStep.location;
      error = failure.message;
      room = null;
      await loadLocations();
    } catch (failure) {
      error = failure is ReporterException
          ? failure.message
          : 'Could not save the report. Try again.';
    } finally {
      saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
