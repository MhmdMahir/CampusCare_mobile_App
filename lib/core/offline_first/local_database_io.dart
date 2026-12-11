import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

DatabaseFactory get sqliteFactory {
  sqfliteFfiInit();
  return databaseFactoryFfi;
}

Future<String> databasePath(String name, String? directoryPath) async {
  final directory =
      directoryPath ?? (await getApplicationSupportDirectory()).path;
  return p.join(directory, '$name.sqlite');
}
