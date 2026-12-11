import 'package:flutter/foundation.dart';

import '../../shared/models/category.dart';
import '../services/manage_service.dart';

class CategoryFormViewModel extends ChangeNotifier {
  CategoryFormViewModel(this.category);

  final ReportCategory? category;
  bool showErrors = false;

  Future<bool> save(String name, String description) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      showErrors = true;
      notifyListeners();
      return false;
    }
    await ManageService.saveCategory(
      existing: category,
      name: trimmed,
      description: description,
    );
    return true;
  }

  Future<void> delete() => ManageService.deleteCategory(category!.id);
}
