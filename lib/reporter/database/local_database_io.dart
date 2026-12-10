import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart' as legacy;
import 'package:sqflite/sqflite.dart' as platform;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'reporter_sqlite_schema.dart';

Future<Database> openReporterDatabase(String namespace) async {
  final folder = await getApplicationSupportDirectory();
  final basePath = '${folder.path}/campuscare-$namespace';
  final DatabaseFactory factory;
  if (Platform.isLinux || Platform.isWindows) {
    sqfliteFfiInit();
    factory = databaseFactoryFfi;
  } else {
    factory = platform.databaseFactory;
  }
  return openReporterSqliteDatabase(
    factory,
    '$basePath.sqlite',
    openLegacy: () async {
      final path = '$basePath.db';
      if (!await legacy.databaseFactoryIo.databaseExists(path)) return null;
      return legacy.databaseFactoryIo.openDatabase(path);
    },
  );
}
