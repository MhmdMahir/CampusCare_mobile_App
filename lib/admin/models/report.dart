/// Report lifecycle (swimlane "System" lane):
///   pending ──admin rejects──> invalid
///   pending ──admin approves + creates task──> inProgress
///   inProgress ──admin approves task completion──> resolved
enum ReportStatus {
  pending('Pending'),
  inProgress('In progress'),
  resolved('Resolved'),
  invalid('Invalid');

  const ReportStatus(this.label);
  final String label;
}

/// A facility issue submitted by a student or staff member.
class Report {
  const Report({
    required this.id,
    required this.title,
    required this.venue,
    this.room,
    required this.category,
    required this.reportedBy,
    required this.submittedAt,
    this.status = ReportStatus.pending,
    required this.description,
    this.photoPath,
    this.rejectReason,
  });

  final String id; // e.g. R-0142
  final String title;
  final String venue; // picked from the managed venue list
  final String? room; // e.g. D201, Level 2
  final String category; // picked from the managed category list
  final String reportedBy; // reporter's name
  final DateTime submittedAt;
  final ReportStatus status;
  final String description;
  final String? photoPath; // optional photo attached by the reporter
  final String? rejectReason; // set when status is invalid

  /// "Block D · D201"
  String get location => room == null ? venue : '$venue · $room';

  /// "Block D · D201 · Electrical"
  String get subtitle => '$location · $category';

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'venue': venue,
    'room': room,
    'category': category,
    'reported_by': reportedBy,
    'submitted_at': submittedAt.toIso8601String(),
    'status': status.name,
    'description': description,
    'photo_path': photoPath,
    'reject_reason': rejectReason,
  };

  factory Report.fromMap(Map<String, Object?> m) => Report(
    id: m['id'] as String,
    title: m['title'] as String,
    venue: m['venue'] as String,
    room: m['room'] as String?,
    category: m['category'] as String,
    reportedBy: m['reported_by'] as String,
    submittedAt: DateTime.parse(m['submitted_at'] as String),
    status: ReportStatus.values.byName(m['status'] as String),
    description: m['description'] as String,
    photoPath: m['photo_path'] as String?,
    rejectReason: m['reject_reason'] as String?,
  );

  @override
  String toString() => 'Report{id: $id, title: $title, status: ${status.name}}';
}
