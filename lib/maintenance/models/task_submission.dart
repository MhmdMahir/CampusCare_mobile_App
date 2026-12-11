import 'dart:convert';

class SubmissionStatus {
  static const pending = 'pending';
  static const approved = 'approved';
  static const rejected = 'rejected';
}

class TaskSubmission {
  const TaskSubmission({
    required this.id,
    required this.details,
    required this.status,
    this.photoUrls = const [],
    this.submittedAt,
    this.rejectionReason,
    this.reviewedAt,
  });

  final String id;
  final String details;
  final String status;
  final List<String> photoUrls;
  final DateTime? submittedAt;
  final String? rejectionReason;
  final DateTime? reviewedAt;

  factory TaskSubmission.fromMap(Map<String, dynamic> row) {
    return TaskSubmission(
      id: row['submission_id'] as String,
      details: row['details'] as String? ?? '',
      status: row['status'] as String? ?? SubmissionStatus.pending,
      photoUrls: parsePhotoUrls(row['photo_url']),
      submittedAt: _toDate(row['submitted_at']),
      rejectionReason: row['rejection_reason'] as String?,
      reviewedAt: _toDate(row['reviewed_at']),
    );
  }

  static List<String> parsePhotoUrls(dynamic value) {
    if (value is List) {
      return value.whereType<String>().where((u) => u.isNotEmpty).toList();
    }
    if (value is String && value.trim().startsWith('[')) {
      try {
        return parsePhotoUrls(jsonDecode(value));
      } on FormatException {
        return const [];
      }
    }
    if (value is String && value.isNotEmpty) return [value];
    return const [];
  }

  static DateTime? _toDate(dynamic value) {
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    return null;
  }
}
