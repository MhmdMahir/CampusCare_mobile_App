import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

DatabaseFactory get sqliteFactory => databaseFactoryFfiWeb;

Future<String> databasePath(String name, String? directoryPath) async =>
    '$name.sqlite';
