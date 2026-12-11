import '../../shared/models/category.dart';
import '../../shared/models/model_utils.dart';
import '../../shared/models/venue.dart';
import '../repositories/repositories.dart';

String? _blankToNull(String? s) {
  final t = s?.trim() ?? '';
  return t.isEmpty ? null : t;
}

abstract final class ManageService {
  static Future<List<ReportCategory>> categories() => Repos.categories.getAll();

  static Future<List<Venue>> venues() => Repos.venues.getAll();

  static Future<void> saveCategory({
    ReportCategory? existing,
    required String name,
    String? description,
  }) {
    final category = ReportCategory(
      id: existing?.id ?? newId(),
      name: name.trim(),
      description: _blankToNull(description),
    );
    return existing == null
        ? Repos.categories.insert(category)
        : Repos.categories.update(category);
  }

  static Future<void> saveVenue({
    Venue? existing,
    required String building,
    String? floor,
    String? roomCode,
    required double latitude,
    required double longitude,
  }) {
    final venue = Venue(
      id: existing?.id ?? newId(),
      building: building.trim(),
      floor: _blankToNull(floor),
      roomCode: _blankToNull(roomCode),
      latitude: latitude,
      longitude: longitude,
    );
    return existing == null
        ? Repos.venues.insert(venue)
        : Repos.venues.update(venue);
  }

  static Future<void> deleteCategory(String id) => Repos.categories.delete(id);

  static Future<void> deleteVenue(String id) => Repos.venues.delete(id);
}
