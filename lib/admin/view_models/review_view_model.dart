import '../models/report.dart';
import '../models/task.dart';
import '../repositories/admin_data_entity.dart';
import '../repositories/admin_data_operation.dart';

class ReviewViewModel {
  const ReviewViewModel();

  Future<({List<Report> reports, List<Task> tasks})> pending() async => (
    reports: await AdminDataEntity.reports(status: ReportStatus.pending),
    tasks: await AdminDataEntity.tasks(status: TaskStatus.pendingReview),
  );

  Future<void> approveTask(String id) => AdminDataOperation.approveTask(id);
  Future<void> rejectTask(String id, String reason) =>
      AdminDataOperation.rejectTask(id, reason);
  Future<void> rejectReport(String id, String reason) =>
      AdminDataOperation.rejectReport(id, reason);
}
