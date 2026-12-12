import 'package:sqflite_common/sqlite_api.dart';

import '../../shared/data_management/local_database.dart';

const localRecordsTable = legacyRecordsTable;

Future<Database> openReporterDatabase(
  String namespace, {
  String? directoryPath,
}) => openOfflineSqlite(namespace, directoryPath: directoryPath);
