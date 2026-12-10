import 'package:latlong2/latlong.dart';

enum ReporterRole { student, staff }

enum ReportStatus {
  pending('Pending'),
  inProgress('In progress'),
  invalid('Rejected'),
  resolved('Resolved');

  const ReportStatus(this.label);
  final String label;
}

const reportCategories = [
  'Electrical and lighting',
  'Plumbing and water',
  'Air conditioning',
  'Furniture and fixtures',
  'Cleanliness and waste',
  'Safety and accessibility',
  'Other facilities issue',
];

typedef Reporter = ({String id, String email, ReporterRole role});
typedef ResolutionFeedback = ({int rating, String comment});
typedef ReportUpdate = ({ReportStatus status, DateTime date, String? note});

class ReportDraft {
  const ReportDraft({
    required this.id,
    required this.category,
    required this.venue,
    required this.point,
    required this.title,
    required this.details,
    this.photos = const [],
    this.locationId,
  });

  final String id;
  final String category;
  final String venue;
  final LatLng point;
  final String title;
  final String details;
  final List<String> photos;
  final String? locationId;

  factory ReportDraft.fromJson(Map<String, dynamic> json) => ReportDraft(
    id: json['id'] as String,
    category: json['category'] as String,
    venue: json['venue'] as String,
    point: LatLng(
      (json['latitude'] as num).toDouble(),
      (json['longitude'] as num).toDouble(),
    ),
    title: json['title'] as String,
    locationId: json['location_id'] as String?,
    details: json['details'] as String,
    photos: (json['photos'] as List?)?.cast<String>() ?? const [],
  );

  Map<String, Object> toJson() => {
    'id': id,
    'location_id': ?locationId,
    'category': category,
    'venue': venue,
    'latitude': point.latitude,
    'longitude': point.longitude,
    'title': title,
    'details': details,
    if (photos.isNotEmpty) 'photos': photos,
  };
}

class CampusReport {
  const CampusReport(this.draft, this.updates, {this.feedback});

  final ReportDraft draft;
  final List<ReportUpdate> updates;
  final ResolutionFeedback? feedback;

  ReportStatus get status => updates.last.status;

  factory CampusReport.fromJson(Map<String, dynamic> json) {
    final entries = (json['report_updates'] as List)
        .map<ReportUpdate>(
          (entry) => (
            status: ReportStatus.values.byName(entry['status'] as String),
            date: DateTime.parse(entry['created_at'] as String),
            note: entry['note'] as String?,
          ),
        )
        .toList();
    entries.sort((a, b) => a.date.compareTo(b.date));
    final feedbackRow = json['report_feedback'];
    final feedback = feedbackRow is List
        ? feedbackRow.firstOrNull
        : feedbackRow;
    return CampusReport(
      ReportDraft.fromJson(json),
      entries,
      feedback: feedback == null
          ? null
          : (
              rating: feedback['rating'] as int,
              comment: feedback['comment'] as String,
            ),
    );
  }

  Map<String, Object> toJson() => {
    ...draft.toJson(),
    'report_updates': [
      for (final update in updates)
        {
          'status': update.status.name,
          'created_at': update.date.toIso8601String(),
          'note': update.note,
        },
    ],
    'report_feedback': [
      if (feedback case final feedback?)
        {'rating': feedback.rating, 'comment': feedback.comment},
    ],
  };
}
