import 'campus_reports.dart';

enum SyncOperationKind { report, feedback }

class PendingOperation {
  const PendingOperation({
    required this.kind,
    required this.reportId,
    required this.createdAt,
    required this.payload,
    this.error,
  });

  factory PendingOperation.report(ReportDraft draft) => PendingOperation(
    kind: SyncOperationKind.report,
    reportId: draft.id,
    createdAt: DateTime.now().toUtc(),
    payload: draft.toJson(),
  );

  factory PendingOperation.feedback(
    String reportId,
    ResolutionFeedback feedback,
  ) => PendingOperation(
    kind: SyncOperationKind.feedback,
    reportId: reportId,
    createdAt: DateTime.now().toUtc(),
    payload: {'rating': feedback.rating, 'comment': feedback.comment},
  );

  factory PendingOperation.fromJson(Map<String, dynamic> json) =>
      PendingOperation(
        kind: SyncOperationKind.values.byName(json['kind'] as String),
        reportId: json['report_id'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
        payload: json['payload'] as Map<String, dynamic>,
        error: json['error'] as String?,
      );

  final SyncOperationKind kind;
  final String reportId;
  final DateTime createdAt;
  final Map<String, dynamic> payload;
  final String? error;

  String get key => '${kind.name}:$reportId';
  ReportDraft get draft => ReportDraft.fromJson(payload);
  ResolutionFeedback get feedback =>
      (rating: payload['rating'] as int, comment: payload['comment'] as String);

  Map<String, Object> toJson() => {
    'kind': kind.name,
    'report_id': reportId,
    'created_at': createdAt.toIso8601String(),
    'payload': payload,
    'error': ?error,
  };
}
