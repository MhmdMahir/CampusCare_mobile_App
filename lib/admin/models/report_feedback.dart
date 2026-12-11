/// Optional questionnaire a reporter fills in after their report is resolved.
///
/// Named ReportFeedback because Flutter already has a `Feedback` class.
class ReportFeedback {
  const ReportFeedback({
    this.id,
    required this.reportId,
    required this.userEmail,
    required this.rating,
    this.comment,
    required this.submittedAt,
  }) : assert(rating >= 1 && rating <= 5);

  final int? id; // null until saved
  final String reportId;
  final String userEmail;
  final int rating; // 1–5
  final String? comment;
  final DateTime submittedAt;

  Map<String, Object?> toMap() => {
    'id': id,
    'report_id': reportId,
    'user_email': userEmail,
    'rating': rating,
    'comment': comment,
    'submitted_at': submittedAt.toUtc().toIso8601String(),
  };

  factory ReportFeedback.fromMap(Map<String, Object?> m) => ReportFeedback(
    id: m['id'] as int?,
    reportId: m['report_id'] as String,
    userEmail: m['user_email'] as String,
    rating: m['rating'] as int,
    comment: m['comment'] as String?,
    submittedAt: DateTime.parse(m['submitted_at'] as String),
  );

  @override
  String toString() =>
      'ReportFeedback{id: $id, report: $reportId, rating: $rating}';
}
