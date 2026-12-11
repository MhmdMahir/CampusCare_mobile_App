import '../../shared/models/model_utils.dart';

enum SubmissionStatus {
  pending,
  approved,
  rejected;

  static SubmissionStatus fromValue(String v) => values.byName(v);
}

class TaskSubmission {
  const TaskSubmission({
    required this.id,
    required this.taskId,
    required this.submittedBy,
    required this.details,
    this.photoUrl,
    required this.submittedAt,
    this.status = SubmissionStatus.pending,
    this.rejectionReason,
    this.reviewedBy,
    this.reviewedAt,
  });

  final String id;
  final String taskId;
  final String submittedBy;
  final String details;
  final String? photoUrl;
  final DateTime submittedAt;
  final SubmissionStatus status;
  final String? rejectionReason;
  final String? reviewedBy;
  final DateTime? reviewedAt;

  Map<String, Object?> toMap() => {
    'submission_id': id,
    'task_id': taskId,
    'submitted_by': submittedBy,
    'details': details,
    'photo_url': photoUrl,
    'submitted_at': submittedAt.toUtc().toIso8601String(),
    'status': status.name,
    'rejection_reason': rejectionReason,
    'reviewed_by': reviewedBy,
    'reviewed_at': reviewedAt?.toUtc().toIso8601String(),
  };

  factory TaskSubmission.fromMap(Map<String, Object?> m) => TaskSubmission(
    id: m['submission_id'] as String,
    taskId: m['task_id'] as String,
    submittedBy: m['submitted_by'] as String,
    details: m['details'] as String,
    photoUrl: m['photo_url'] as String?,
    submittedAt: DateTime.parse(m['submitted_at'] as String),
    status: SubmissionStatus.fromValue(m['status'] as String),
    rejectionReason: m['rejection_reason'] as String?,
    reviewedBy: m['reviewed_by'] as String?,
    reviewedAt: dbDate(m['reviewed_at']),
  );

  static TaskSubmission? latest(Iterable<TaskSubmission> all) => all.isEmpty
      ? null
      : all.reduce((a, b) => b.submittedAt.isAfter(a.submittedAt) ? b : a);

  @override
  String toString() =>
      'TaskSubmission{id: $id, task: $taskId, status: ${status.name}}';
}
