import 'task_submission.dart';

enum TaskStatus {
  open('Open', 'open'),
  assigned('Assigned', 'assigned'),
  pendingReview('Pending review', 'pending_review'),
  rework('Rework', 'rework'),
  overdue('Overdue', 'overdue'),
  completed('Completed', 'completed');

  const TaskStatus(this.label, this.value);
  final String label;
  final String value;

  static TaskStatus fromValue(String v) =>
      values.firstWhere((s) => s.value == v);
}

enum TaskPriority {
  low('Low'),
  medium('Medium'),
  high('High');

  const TaskPriority(this.label);
  final String label;
}

class Task {
  const Task({
    required this.id,
    required this.reportId,
    required this.createdBy,
    this.assignedTo,
    this.description,
    this.priority = TaskPriority.medium,
    required this.dueDate,
    this.status = TaskStatus.open,
    this.createdAt,
    this.completedAt,
    this.reportTitle,
    this.location,
    this.assigneeName,
    this.submission,
  });

  final String id;
  final String reportId;
  final String createdBy;
  final String? assignedTo;
  final String? description;
  final TaskPriority priority;
  final DateTime dueDate;
  final TaskStatus status;
  final DateTime? createdAt;
  final DateTime? completedAt;

  final String? reportTitle;
  final String? location;
  final String? assigneeName;
  final TaskSubmission? submission;

  String get title => reportTitle ?? description ?? 'Task';

  String get heading => title;

  String get assigneeLabel =>
      assignedTo == null ? 'Unassigned' : assigneeName ?? assignedTo!;

  String? get completionNote => submission?.details;

  String? get completionPhoto => submission?.photoUrl;

  DateTime? get submittedAt => submission?.submittedAt;

  String? get rejectReason =>
      status == TaskStatus.rework ? submission?.rejectionReason : null;

  Map<String, Object?> toMap() => {
    'task_id': id,
    'report_id': reportId,
    'created_by': createdBy,
    'assigned_to': assignedTo,
    'description': description,
    'priority': priority.name,
    'due_date': dueDate.toIso8601String(),
    'status': status.value,
    if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
    'completed_at': completedAt?.toUtc().toIso8601String(),
  };

  factory Task.fromMap(
    Map<String, Object?> m, [
    Iterable<TaskSubmission> submissions = const [],
  ]) => Task(
    id: m['task_id'] as String,
    reportId: m['report_id'] as String,
    createdBy: m['created_by'] as String,
    assignedTo: m['assigned_to'] as String?,
    description: m['description'] as String?,
    priority: TaskPriority.values.byName(m['priority'] as String),
    dueDate: DateTime.parse(m['due_date'] as String),
    status: TaskStatus.fromValue(m['status'] as String),
    createdAt: DateTime.tryParse('${m['created_at']}')?.toLocal(),
    completedAt: DateTime.tryParse('${m['completed_at']}')?.toLocal(),
    reportTitle: m['report_title'] as String?,
    location: m['location'] as String?,
    assigneeName: m['assignee_name'] as String?,
    submission: TaskSubmission.latest(submissions),
  );

  @override
  String toString() =>
      'Task{id: $id, title: $title, assignee: $assignedTo, status: ${status.name}}';
}
