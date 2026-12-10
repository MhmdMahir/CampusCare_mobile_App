import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';

Future<Database> openReporterDatabase(String namespace) async {
  final folder = await getApplicationSupportDirectory();
  return databaseFactoryIo.openDatabase(
    '${folder.path}/campuscare-$namespace.db',
    version: 1,
  );
}
