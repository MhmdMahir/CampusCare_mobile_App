import 'package:flutter/foundation.dart';

import '../../shared/models/app_user.dart';
import '../repositories/admin_data_operation.dart';

enum ImportPhase { loading, success, failed }

class CsvImportViewModel extends ChangeNotifier {
  CsvImportViewModel(this.users) {
    start();
  }

  final List<AppUser> users;
  ImportPhase phase = ImportPhase.loading;
  ImportResult? result;
  bool _disposed = false;

  String get successBody {
    final skipped = result!.skipped;
    return [
      'Password: first name + last 5 digits of the ID.',
      if (skipped.isNotEmpty)
        'Skipped ${skipped.length}: ${skipped.join(', ')}',
    ].join('\n');
  }

  Future<void> start() async {
    phase = ImportPhase.loading;
    notifyListeners();
    try {
      final imported = await AdminDataOperation.importUsers(users);
      if (_disposed) return;
      result = imported;
      phase = ImportPhase.success;
    } catch (_) {
      if (_disposed) return;
      phase = ImportPhase.failed;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
