import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:campus_care_app/admin/services/manage_service.dart';
import 'package:campus_care_app/admin/services/sqlite_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  setUp(() => SqliteService.init(path: inMemoryDatabasePath));

  test('category_add_edit_delete', () async {
    await ManageService.saveCategory(name: ' Landscaping ', description: '  ');
    var all = await ManageService.categories();
    final added = all.firstWhere((c) => c.name == 'Landscaping');
    expect(added.description, isNull);

    await ManageService.saveCategory(
      existing: added,
      name: 'Landscaping',
      description: 'Leaks',
    );
    all = await ManageService.categories();
    expect(all.where((c) => c.id == added.id).single.description, 'Leaks');

    await ManageService.deleteCategory(added.id);
    all = await ManageService.categories();
    expect(all.any((c) => c.id == added.id), isFalse);
  });

  test('venue_add_edit_delete', () async {
    await ManageService.saveVenue(
      building: ' Block Z ',
      floor: '',
      roomCode: ' Z101 ',
      latitude: 3.2,
      longitude: 101.7,
    );
    var all = await ManageService.venues();
    final added = all.firstWhere((v) => v.building == 'Block Z');
    expect(added.floor, isNull);
    expect(added.roomCode, 'Z101');

    await ManageService.saveVenue(
      existing: added,
      building: 'Block Z',
      floor: '1',
      roomCode: 'Z101',
      latitude: 3.2,
      longitude: 101.7,
    );
    all = await ManageService.venues();
    expect(all.where((v) => v.id == added.id).single.floor, '1');

    await ManageService.deleteVenue(added.id);
    all = await ManageService.venues();
    expect(all.any((v) => v.id == added.id), isFalse);
  });
}
