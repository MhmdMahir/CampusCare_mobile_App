import 'package:connectivity_plus/connectivity_plus.dart';

import '../database/reporter_local_store.dart';
import '../repositories/offline_reporter_repository.dart';
import 'reporter_repository.dart';

Future<OfflineReporterRepository> openReporterRepository(
  String project,
  String key,
) async {
  final cloud = SharedReporterRepository(
    project,
    key,
    normalized: true,
    directTables: true,
  );
  final local = await ReporterLocalStore.open(
    cloud.project,
    legacy: false,
    directTables: true,
  );
  final connectivity = Connectivity();
  bool connected(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);

  Stream<bool> networkChanges() async* {
    try {
      yield connected(await connectivity.checkConnectivity());
    } catch (_) {
      yield true;
    }
    yield* connectivity.onConnectivityChanged.map(connected);
  }

  return OfflineReporterRepository(
    cloud,
    local.database,
    local.sessions,
    networkChanges(),
  );
}
