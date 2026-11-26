enum TaskStatus {
  assigned('Assigned'),
  inProgress('In progress'),
  pendingReview('Pending review'),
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
    required this.assignee,
    required this.dueDate,
    this.priority = TaskPriority.medium,
    this.status = TaskStatus.assigned,
    this.instructions,
    this.proofNote,
    this.rejectReason,
    this.reportTitle,
    this.location,
  });

  final String id; // e.g. T-0086
  final String title;
  final String reportId;
  final String assignee;
  final DateTime dueDate;
  final TaskPriority priority;
  final TaskStatus status;
  final String? instructions;
  final String? proofNote; // filled in by maintenance staff when done
  final String? rejectReason;

  // Read-only, joined from the linked report when loaded from the database.
  final String? reportTitle;
  final String? location;

  /// "T-0086 · Fix pipe leak"
  String get heading => '$id · $title';

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'report_id': reportId,
    'assignee': assignee,
    'due_date': dueDate.toIso8601String(),
    'priority': priority.name,
    'status': status.name,
    'instructions': instructions,
    'proof_note': proofNote,
    'reject_reason': rejectReason,
  };

  factory Task.fromMap(Map<String, Object?> m) => Task(
    id: m['id'] as String,
    title: m['title'] as String,
    reportId: m['report_id'] as String,
    assignee: m['assignee'] as String,
    dueDate: DateTime.parse(m['due_date'] as String),
    priority: TaskPriority.values.byName(m['priority'] as String),
    status: TaskStatus.values.byName(m['status'] as String),
    instructions: m['instructions'] as String?,
    proofNote: m['proof_note'] as String?,
    rejectReason: m['reject_reason'] as String?,
    reportTitle: m['report_title'] as String?,
    location: m['location'] as String?,
  );

  @override
  String toString() =>
      'Task{id: $id, title: $title, assignee: $assignee, status: ${status.name}}';
}
