import '../../shared/models/task.dart';
import '../../shared/services/database_service.dart';

/// Maintenance tasks and their review workflow.
abstract interface class TaskRepository {
  Future<List<Task>> getAll({TaskStatus? status, int? limit});
  Future<int> count({TaskStatus? status});
  Future<String> nextId();

  /// Admin: approve report + create task → task open, report in progress.
  Future<void> createFromReport(Task task);

  /// Maintenance: self-assign an open task → in progress.
  Future<void> selfAssign(String taskId, String staffName);

  /// Maintenance: submit (or resubmit after rework) → pending review.
  Future<void> submitCompletion(
    String taskId, {
    required String note,
    String? photoPath,
  });

  /// Admin: approve completion → task completed, report resolved.
  Future<void> approveCompletion(String taskId);

  /// Admin: reject completion → rework, maintenance notified.
  Future<void> rejectCompletion(String taskId, String reason);
}

class SqfliteTaskRepository implements TaskRepository {
  const SqfliteTaskRepository();

  DatabaseService get _db => DatabaseService.instance;

  @override
  Future<List<Task>> getAll({TaskStatus? status, int? limit}) =>
      _db.tasks(status: status, limit: limit);

  @override
  Future<int> count({TaskStatus? status}) => _db.countTasks(status: status);

  @override
  Future<String> nextId() => _db.nextTaskId();

  @override
  Future<void> createFromReport(Task task) => _db.approveReportWithTask(task);

  @override
  Future<void> selfAssign(String taskId, String staffName) =>
      _db.selfAssignTask(taskId, staffName);

  @override
  Future<void> submitCompletion(
    String taskId, {
    required String note,
    String? photoPath,
  }) => _db.submitTaskCompletion(taskId, note: note, photoPath: photoPath);

  @override
  Future<void> approveCompletion(String taskId) =>
      _db.approveTaskCompletion(taskId);

  @override
  Future<void> rejectCompletion(String taskId, String reason) =>
      _db.rejectTaskCompletion(taskId, reason);
}
