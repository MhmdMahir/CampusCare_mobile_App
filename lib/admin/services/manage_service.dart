import '../models/category.dart';
import 'package:uuid/uuid.dart';
import '../models/venue.dart';
import '../repositories/admin_data_operation.dart';
import '../repositories/admin_data_entity.dart';

String? _blankToNull(String? s) {
  final t = s?.trim() ?? '';
  return t.isEmpty ? null : t;
}

abstract final class ManageService {
  static Future<List<ReportCategory>> categories() =>
      AdminDataEntity.categories();

  static Future<List<Venue>> venues() => AdminDataEntity.venues();

  static Future<void> saveCategory({
    ReportCategory? existing,
    required String name,
    String? description,
  }) {
    final category = ReportCategory(
      id: existing?.id ?? const Uuid().v4(),
      name: name.trim(),
      description: _blankToNull(description),
    );
    return AdminDataOperation.saveCategory(category, isNew: existing == null);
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
      id: existing?.id ?? const Uuid().v4(),
      building: building.trim(),
      floor: _blankToNull(floor),
      roomCode: _blankToNull(roomCode),
      latitude: latitude,
      longitude: longitude,
    );
    return AdminDataOperation.saveVenue(venue, isNew: existing == null);
  }

  static Future<void> deleteCategory(String id) =>
      AdminDataOperation.deleteCategory(id);

  static Future<void> deleteVenue(String id) =>
      AdminDataOperation.deleteVenue(id);
}
