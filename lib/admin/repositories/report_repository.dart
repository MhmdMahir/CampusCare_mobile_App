import '../../shared/models/report.dart';
import '../../shared/models/report_feedback.dart';
import '../../shared/services/database_service.dart';

/// Reports and their feedback. Screens use this, never the database directly.
abstract interface class ReportRepository {
  Future<List<Report>> getAll({ReportStatus? status, int? limit});
  Future<Report> getById(String id);
  Future<int> count({ReportStatus? status});
  Future<int> countByReporter(String reporterName);
  Future<String> nextId();

  /// Student/Staff: create & submit report → pending, admin notified.
  Future<void> submit(Report report);

  /// Admin: reject report → invalid, reporter notified.
  Future<void> reject(String reportId, String reason);

  /// Student/Staff: optional feedback after the report is resolved.
  Future<void> giveFeedback(ReportFeedback feedback);
  Future<ReportFeedback?> feedbackFor(String reportId);
}

class SqfliteReportRepository implements ReportRepository {
  const SqfliteReportRepository();

  DatabaseService get _db => DatabaseService.instance;

  @override
  Future<List<Report>> getAll({ReportStatus? status, int? limit}) =>
      _db.reports(status: status, limit: limit);

  @override
  Future<Report> getById(String id) => _db.report(id);

  @override
  Future<int> count({ReportStatus? status}) => _db.countReports(status: status);

  @override
  Future<int> countByReporter(String reporterName) =>
      _db.countReportsBy(reporterName);

  @override
  Future<String> nextId() => _db.nextReportId();

  @override
  Future<void> submit(Report report) => _db.submitReport(report);

  @override
  Future<void> reject(String reportId, String reason) =>
      _db.rejectReport(reportId, reason);

  @override
  Future<void> giveFeedback(ReportFeedback feedback) =>
      _db.insertFeedback(feedback);

  @override
  Future<ReportFeedback?> feedbackFor(String reportId) =>
      _db.feedbackFor(reportId);
}
