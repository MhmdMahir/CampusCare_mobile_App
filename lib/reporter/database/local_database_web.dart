import 'package:sembast_web/sembast_web.dart';

Future<Database> openReporterDatabase(String namespace) =>
    databaseFactoryWeb.openDatabase('campuscare-$namespace', version: 1);
