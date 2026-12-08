import 'package:flutter/foundation.dart';

import '../services/reporter_repository.dart';

class RegistrationViewModel extends ChangeNotifier {
  RegistrationViewModel(this._accounts);
  final ReporterAccountActions _accounts;
  bool sending = false;
  String? error;
  bool _disposed = false;

  Future<bool> register(
    String email,
    String password,
    String confirmation,
  ) async {
    if (sending) return false;
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.trim())) {
      error = 'Enter a valid campus email.';
    } else if (password.length < 8) {
      error = 'Use at least eight characters.';
    } else if (password != confirmation) {
      error = 'The passwords must match.';
    } else {
      error = null;
    }
    if (error != null) {
      notifyListeners();
      return false;
    }
    sending = true;
    notifyListeners();
    try {
      await _accounts.register(email.trim(), password);
      return true;
    } catch (failure) {
      error = failure is ReporterException
          ? failure.message
          : 'Could not register. Try again.';
      return false;
    } finally {
      sending = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
