import 'package:flutter/foundation.dart';

class RejectReasonViewModel extends ChangeNotifier {
  RejectReasonViewModel(this._onSubmit);

  final Future<void> Function(String reason) _onSubmit;
  String? reason;
  bool showError = false;

  void setReason(String? value) {
    reason = value;
    notifyListeners();
  }

  Future<bool> submit(String details) async {
    final chosen = reason;
    if (chosen == null) {
      showError = true;
      notifyListeners();
      return false;
    }
    final text = details.trim();
    await _onSubmit(text.isEmpty ? chosen : '$chosen: $text');
    return true;
  }
}
