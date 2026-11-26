enum ReportStatus {
  pending('Pending'),
  approved('Approved'),
  rejected('Rejected');

  const ReportStatus(this.label);
  final String label;
}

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
    this.rejectReason,
  });

  final String id; // e.g. R-0142
  final String title;
  final String venue;
  final String? room; // e.g. D201, Level 2
  final String category;
  final String reportedBy;
  final DateTime submittedAt;
  final ReportStatus status;
  final String description;
  final String? rejectReason;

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
    rejectReason: m['reject_reason'] as String?,
  );

  @override
  String toString() => 'Report{id: $id, title: $title, status: ${status.name}}';
}
