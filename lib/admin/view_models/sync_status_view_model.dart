import 'package:flutter/foundation.dart';

import '../../shared/data_management/offline_first.dart';
import '../repositories/admin_data_operation.dart';
import '../repositories/admin_session.dart';

class SyncStatusViewModel {
  const SyncStatusViewModel();

  ValueListenable<SyncStatus>? get status => AdminSession.status;
  Listenable get changes => AdminSession.changes;
  bool get hasPending => AdminSession.hasPending;

  Future<void> syncNow() => AdminSession.syncNow();
  Future<void> retry(QueuedWrite op) => AdminDataOperation.retry(op);
  Future<void> discard(QueuedWrite op) => AdminDataOperation.discard(op);
}
