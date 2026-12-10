import 'package:sembast/sembast.dart' as legacy;
import 'package:sembast/utils/sembast_import_export.dart' show exportDatabase;
import 'package:sqflite_common/sqlite_api.dart';

const reporterRecordsTable = 'reporter_records';

Future<Database> openReporterSqliteDatabase(
  DatabaseFactory factory,
  String path, {
  Future<legacy.Database?> Function()? openLegacy,
}) => factory.openDatabase(
  path,
  options: OpenDatabaseOptions(
    version: 1,
    // Sqflite runs onCreate and the initial schema version in one transaction.
    onCreate: (db, _) async {
      await db.execute('''
        CREATE TABLE $reporterRecordsTable (
          store_name TEXT NOT NULL,
          record_id TEXT NOT NULL,
          ciphertext TEXT NOT NULL,
          PRIMARY KEY (store_name, record_id)
        ) WITHOUT ROWID
      ''');
      final previous = await openLegacy?.call();
      if (previous == null) return;

      try {
        final snapshot = await exportDatabase(previous);
        final stores = snapshot['stores'] as List? ?? const [];
        for (final store in stores.cast<Map<String, Object?>>()) {
          final name = store['name'] as String;
          final keys = (store['keys'] as List).cast<String>();
          final values = (store['values'] as List).cast<String>();
          final batch = db.batch();
          for (var index = 0; index < keys.length; index++) {
            // Keep the original store name and record ID used for AES-GCM.
            batch.insert(reporterRecordsTable, {
              'store_name': name,
              'record_id': keys[index],
              'ciphertext': values[index],
            });
          }
          await batch.commit(noResult: true);
        }
      } finally {
        await previous.close();
      }
    },
  ),
);
