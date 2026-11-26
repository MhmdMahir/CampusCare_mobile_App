/// Task lifecycle (swimlane "Maintenance Team" + "System" lanes):
///   open ──maintenance self-assigns──> inProgress
///   inProgress ──submits completion──> pendingReview
///   pendingReview ──admin approves──> completed
///   pendingReview ──admin rejects──> rework ──redo + resubmit──> pendingReview
enum TaskStatus {
  open('Open'),
  inProgress('In progress'),
  pendingReview('Pending review'),
  rework('Rework'),
  completed('Completed');

  const TaskStatus(this.label);
  final String label;
}

enum TaskPriority {
  low('Low'),
  medium('Medium'),
  high('High');

  const TaskPriority(this.label);
  final String label;
}

/// A maintenance task created when an admin approves a report.
class Task {
  const Task({
    required this.id,
    required this.title,
    required this.reportId,
    this.assignee,
    required this.dueDate,
    this.priority = TaskPriority.medium,
    this.status = TaskStatus.open,
    this.instructions,
    this.completionNote,
    this.completionPhotoPath,
    this.submittedAt,
    this.rejectReason,
    this.reportTitle,
    this.location,
  });

  final String id; // e.g. T-0086
  final String title;
  final String reportId;
  final String? assignee; // null while open; maintenance staff self-assign
  final DateTime dueDate;
  final TaskPriority priority;
  final TaskStatus status;
  final String? instructions; // from the admin when creating the task

  // Completion details submitted by maintenance staff.
  final String? completionNote;
  final String? completionPhotoPath;
  final DateTime? submittedAt;

  final String? rejectReason; // why the admin sent it back for rework

  // Read-only, joined from the linked report when loaded from the database.
  final String? reportTitle;
  final String? location;

  /// "T-0086 · Fix pipe leak"
  String get heading => '$id · $title';

  /// "Kumar Raj" or "Unassigned"
  String get assigneeLabel => assignee ?? 'Unassigned';

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'report_id': reportId,
    'assignee': assignee,
    'due_date': dueDate.toIso8601String(),
    'priority': priority.name,
    'status': status.name,
    'instructions': instructions,
    'completion_note': completionNote,
    'completion_photo_path': completionPhotoPath,
    'submitted_at': submittedAt?.toIso8601String(),
    'reject_reason': rejectReason,
  };

  factory Task.fromMap(Map<String, Object?> m) => Task(
    id: m['id'] as String,
    title: m['title'] as String,
    reportId: m['report_id'] as String,
    assignee: m['assignee'] as String?,
    dueDate: DateTime.parse(m['due_date'] as String),
    priority: TaskPriority.values.byName(m['priority'] as String),
    status: TaskStatus.values.byName(m['status'] as String),
    instructions: m['instructions'] as String?,
    completionNote: m['completion_note'] as String?,
    completionPhotoPath: m['completion_photo_path'] as String?,
    submittedAt: m['submitted_at'] == null
        ? null
        : DateTime.parse(m['submitted_at'] as String),
    rejectReason: m['reject_reason'] as String?,
    reportTitle: m['report_title'] as String?,
    location: m['location'] as String?,
  );

  @override
  String toString() =>
      'Task{id: $id, title: $title, assignee: $assignee, status: ${status.name}}';
}
