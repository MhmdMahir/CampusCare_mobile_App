import 'package:flutter/foundation.dart';

import '../models/campus_reports.dart';
import '../services/reporter_repository.dart';

class ReporterSessionViewModel extends ChangeNotifier {
  ReporterSessionViewModel(this._repository);

  final ReporterRepository _repository;
  Reporter? reporter;
  String? error;
  bool loading = false;
  bool _disposed = false;

  Future<void> signIn(String email, String password, ReporterRole role) async {
    if (loading) return;
    if (!_repository.isDemo && (email.trim().isEmpty || password.isEmpty)) {
      error = 'Enter your campus email and password.';
      notifyListeners();
      return;
    }
    error = null;
    loading = true;
    notifyListeners();
    try {
      reporter = await _repository.signIn(
        email: email.trim(),
        password: password,
        demoRole: role,
      );
    } catch (failure) {
      error = failure is ReporterException
          ? failure.message
          : 'Could not connect. Check your connection and try again.';
    } finally {
      loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  void signOut() {
    _repository.signOut();
    reporter = null;
    error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
