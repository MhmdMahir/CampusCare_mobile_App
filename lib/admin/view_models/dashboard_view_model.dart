import '../../maintenance/services/notification_service.dart';
import '../../maintenance/view_models/notifications_view_model.dart';
import '../../shared/services/supabase_auth_service.dart';
import '../models/report.dart';
import '../models/task.dart';
import '../repositories/admin_data_entity.dart';

class DashboardViewModel {
  Future<NotificationsViewModel?> notifications({
    required Future<void> Function(String reportId) onReportOnly,
  }) async {
    final email = SupabaseAuthService.instance.currentUser?.email;
    final user = email == null
        ? null
        : await AdminDataEntity.userByEmail(email);
    if (user == null) return null;
    return NotificationsViewModel(
      userId: user.userId,
      notificationService: NotificationService(),
      onReportOnly: onReportOnly,
    )..start();
  }

  Future<Report> report(String id) => AdminDataEntity.report(id);

  Future<({List<(int, String)> stats, List<Report> reports, List<Task> tasks})>
  summary() async => (
    stats: [
      (
        await AdminDataEntity.reportCount(status: ReportStatus.pending),
        'Pending reports',
      ),
      (
        await AdminDataEntity.taskCount(status: TaskStatus.pendingReview),
        'Tasks to review',
      ),
      (await AdminDataEntity.reportCount(), 'Total reports'),
      (
        await AdminDataEntity.taskCount(status: TaskStatus.completed),
        'Completed tasks',
      ),
    ],
    reports: await AdminDataEntity.reports(limit: 2),
    tasks: await AdminDataEntity.tasks(limit: 2),
  );
}
