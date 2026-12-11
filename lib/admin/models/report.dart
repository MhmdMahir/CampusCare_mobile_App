import '../../shared/models/model_utils.dart';

enum ReportStatus {
  pending('Pending', 'pending'),
  inProgress('In progress', 'in_progress'),
  resolved('Resolved', 'resolved'),
  invalid('Invalid', 'invalid');

  const ReportStatus(this.label, this.value);
  final String label;
  final String value;

  static ReportStatus fromValue(String v) =>
      values.firstWhere((s) => s.value == v);
}

class Report {
  const Report({
    required this.id,
    required this.reporterId,
    required this.categoryId,
    required this.venueId,
    required this.title,
    this.description,
    this.photoUrl,
    this.status = ReportStatus.pending,
    this.rejectionReason,
    this.reviewedBy,
    required this.createdAt,
    this.updatedAt,
    this.reporterName,
    this.categoryName,
    this.venueLabel,
  });

  final String id;
  final String reporterId;
  final String categoryId;
  final String venueId;
  final String title;
  final String? description;
  final String? photoUrl;
  final ReportStatus status;
  final String? rejectionReason;
  final String? reviewedBy;
  final DateTime createdAt;
  final DateTime? updatedAt;

  final String? reporterName;
  final String? categoryName;
  final String? venueLabel;

  String get location => venueLabel ?? '-';

  String get subtitle => '$location · ${categoryName ?? '-'}';

  Map<String, Object?> toMap() => {
    'report_id': id,
    'reporter_id': reporterId,
    'category_id': categoryId,
    'venue_id': venueId,
    'title': title,
    'description': description,
    'photo_url': photoUrl,
    'status': status.value,
    'rejection_reason': rejectionReason,
    'reviewed_by': reviewedBy,
    'created_at': createdAt.toUtc().toIso8601String(),
    if (updatedAt != null) 'updated_at': updatedAt!.toUtc().toIso8601String(),
  };

  factory Report.fromMap(Map<String, Object?> m) => Report(
    id: m['report_id'] as String,
    reporterId: m['reporter_id'] as String,
    categoryId: m['category_id'] as String,
    venueId: m['venue_id'] as String,
    title: m['title'] as String,
    description: m['description'] as String?,
    photoUrl: m['photo_url'] as String?,
    status: ReportStatus.fromValue(m['status'] as String),
    rejectionReason: m['rejection_reason'] as String?,
    reviewedBy: m['reviewed_by'] as String?,
    createdAt: DateTime.parse(m['created_at'] as String),
    updatedAt: dbDate(m['updated_at']),
    reporterName: m['reporter_name'] as String?,
    categoryName: m['category_name'] as String?,
    venueLabel: m['venue_label'] as String?,
  );

  @override
  String toString() => 'Report{id: $id, title: $title, status: ${status.name}}';
}
