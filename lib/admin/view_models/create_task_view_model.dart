import 'package:flutter/foundation.dart';

import '../../shared/models/model_utils.dart';
import '../../shared/models/report.dart';
import '../../shared/models/task.dart';
import '../../shared/services/supabase_auth_service.dart';
import '../repositories/repositories.dart';

class CreateTaskViewModel extends ChangeNotifier {
  CreateTaskViewModel(this.report);

  final Report report;
  TaskPriority priority = TaskPriority.medium;
  DateTime? dueDate;
  bool showErrors = false;

  String get dueDateLabel {
    final d = dueDate;
    if (d == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}';
  }

  void setPriority(TaskPriority? value) {
    priority = value ?? priority;
    notifyListeners();
  }

  void setDueDate(DateTime value) {
    dueDate = value;
    notifyListeners();
  }

  Future<bool> submit(String instructions) async {
    final due = dueDate;
    if (due == null) {
      showErrors = true;
      notifyListeners();
      return false;
    }
    final notes = instructions.trim();
    final me = await Repos.users.getByEmail(
      SupabaseAuthService.instance.currentUser!.email!,
    );
    await Repos.tasks.createFromReport(
      Task(
        id: newId(),
        reportId: report.id,
        createdBy: me!.userId,
        dueDate: due,
        priority: priority,
        description: notes.isEmpty ? null : notes,
      ),
    );
    return true;
  }
}
