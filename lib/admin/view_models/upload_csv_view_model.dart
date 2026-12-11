import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../services/account_service.dart';

class UploadCsvViewModel extends ChangeNotifier {
  String? fileName;
  List<CsvRow> rows = const [];
  String? error;
  bool _disposed = false;

  Future<void> pick() async {
    error = null;
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );
    if (picked.isEmpty) return;
    final file = picked.first;
    try {
      final parsed = parseAccountsCsvBytes(await file.readAsBytes());
      if (_disposed) return;
      fileName = file.name;
      rows = parsed;
    } on FormatException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Couldn’t read that file';
    }
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
