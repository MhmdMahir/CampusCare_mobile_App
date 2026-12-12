import 'package:flutter/foundation.dart';

import 'package:uuid/uuid.dart';
import '../models/report.dart';
import '../models/task.dart';
import '../../shared/services/supabase_auth_service.dart';
import '../repositories/admin_data_operation.dart';
import '../repositories/admin_data_entity.dart';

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
    final me = await AdminDataEntity.userByEmail(
      SupabaseAuthService.instance.currentUser!.email!,
    );
    await AdminDataOperation.createTask(
      Task(
        id: const Uuid().v4(),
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
