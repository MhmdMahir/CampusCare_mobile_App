import 'maintenance_task.dart';
import 'task_submission.dart';

enum TaskAction {
  claim,
  submit,
  pendingReview,
  waitingToSync,
  notSent,
  closed,
  unavailable,
}

class TaskDetail {
  const TaskDetail({
    required this.task,
    this.latestSubmission,
    this.reportPhotoUrl,
    this.submissionPhotoUrls = const [],
  });

  final MaintenanceTask task;
  final TaskSubmission? latestSubmission;
  final String? reportPhotoUrl;
  final List<String> submissionPhotoUrls;

  TaskAction actionFor(String userId) {
    if (task.syncState == TaskSyncState.waiting) return TaskAction.waitingToSync;
    if (task.syncState == TaskSyncState.failed) return TaskAction.notSent;
    if (task.isAvailable) return TaskAction.claim;
    if (task.assignedTo != userId) return TaskAction.unavailable;
    switch (task.status) {
      case TaskStatus.assigned:
      case TaskStatus.rework:
      case TaskStatus.overdue:
        return TaskAction.submit;
      case TaskStatus.pendingReview:
        return TaskAction.pendingReview;
      case TaskStatus.completed:
        return TaskAction.closed;
      default:
        return TaskAction.unavailable;
    }
  }

  String? get rejectionReason {
    final submission = latestSubmission;
    if (task.status != TaskStatus.rework || submission == null) return null;
    if (submission.status != SubmissionStatus.rejected) return null;
    return submission.rejectionReason;
  }
}
