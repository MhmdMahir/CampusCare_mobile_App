import 'package:sqflite_common/sqlite_api.dart';

import 'local_database_io.dart'
    if (dart.library.js_interop) 'local_database_web.dart' as platform;

const localRecordsTable = 'local_records';

Future<Database> openReporterDatabase(
  String namespace, {
  String? directoryPath,
}) async {
  final path = await platform.databasePath(
    'campuscare-$namespace',
    directoryPath,
  );
  return platform.sqliteFactory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE local_records (
            store_name TEXT NOT NULL,
            record_id TEXT NOT NULL,
            payload TEXT NOT NULL,
            PRIMARY KEY (store_name, record_id)
          ) WITHOUT ROWID
        ''');
      },
    ),
  );
}
