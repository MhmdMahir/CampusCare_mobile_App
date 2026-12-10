import 'package:sembast_web/sembast_web.dart' as legacy;
import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'reporter_sqlite_schema.dart';

Future<Database> openReporterDatabase(String namespace) {
  final name = 'campuscare-$namespace';
  return openReporterSqliteDatabase(
    databaseFactoryFfiWeb,
    '$name.sqlite',
    openLegacy: () async {
      if (!await legacy.databaseFactoryWeb.databaseExists(name)) return null;
      return legacy.databaseFactoryWeb.openDatabase(name);
    },
  );
}
