import 'package:flutter/material.dart';

import '../../repositories/repositories.dart';

import '../../../shared/models/report.dart';
import '../../../shared/models/task.dart';
import 'all_reports_screen.dart';
import 'all_tasks_screen.dart';
import '../report_detail_screen.dart';
import '../task_detail_screen.dart';
import '../../widgets/chat_panel.dart';
import '../../widgets/widgets.dart';
import '../../../maintenance/pages/notifications_page.dart';
import '../../../maintenance/services/notification_service.dart';
import '../../../maintenance/viewmodels/notifications_view_model.dart';
import '../../../shared/services/firebase_push_notification_service.dart';
import '../../../shared/services/supabase_auth_service.dart';
import '../review/pending_report_detail_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  NotificationsViewModel? _notifications;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    final email = SupabaseAuthService.instance.currentUser?.email;
    final user = email == null ? null : await Repos.users.getByEmail(email);
    if (user == null || !mounted) return;
    setState(() {
      _notifications = NotificationsViewModel(
        userId: user.userId,
        notificationService: NotificationService(),
        onReportOnly: (id) async {
          final report = await Repos.reports.getById(id);
          if (mounted) push(context, PendingReportDetailScreen(report: report));
        },
      )..start();
    });
  }

  @override
  void dispose() {
    _notifications?.dispose();
    super.dispose();
  }

  void _openNotifications() => push(
    context,
    NotificationsPage(
      viewModel: _notifications!,
      onOpenTask: openTask,
      showBack: true,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Card.outlined(
                margin: EdgeInsets.zero,
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _openChat(context),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.auto_awesome),
                        SizedBox(width: 8),
                        Text('Ask Campus Care AI'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
              child: Row(
                children: [
                  Expanded(child: Text('Hi, Admin', style: text.headlineMedium)),
                  if (_notifications != null)
                    ListenableBuilder(
                      listenable: _notifications!,
                      builder: (context, _) => IconButton(
                        onPressed: _openNotifications,
                        icon: Badge(
                          isLabelVisible: _notifications!.unreadCount > 0,
                          label: Text('${_notifications!.unreadCount}'),
                          child: const Icon(Icons.notifications_outlined),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: DbBuilder(
                pullToRefresh: true,
                load: () async => (
                  stats: [
                    (
                      await Repos.reports.count(status: ReportStatus.pending),
                      'Pending reports',
                    ),
                    (
                      await Repos.tasks.count(status: TaskStatus.pendingReview),
                      'Tasks to review',
                    ),
                    (await Repos.reports.count(), 'Total reports'),
                    (
                      await Repos.tasks.count(status: TaskStatus.completed),
                      'Completed tasks',
                    ),
                  ],
                  reports: await Repos.reports.getAll(limit: 2),
                  tasks: await Repos.tasks.getAll(limit: 2),
                ),
                builder: (context, data) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Stat tiles: 2 x 2 grid of M3 filled cards
                    GridView(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            mainAxisExtent: 96,
                          ),
                      children: [
                        for (final (value, label) in data.stats)
                          Card.filled(
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('$value', style: text.headlineMedium),
                                  Text(label, style: text.bodySmall),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    Expanded(
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          ListTile(
                            title: Text(
                              'Recent reports',
                              style: text.titleMedium,
                            ),
                            trailing: TextButton(
                              onPressed: () =>
                                  push(context, const AllReportsScreen()),
                              child: const Text('View all'),
                            ),
                          ),
                          for (final r in data.reports)
                            StatusTile(
                              title: r.title,
                              subtitle: r.subtitle,
                              status: r.status.label,
                              onTap: () =>
                                  push(context, ReportDetailScreen(report: r)),
                            ),
                          ListTile(
                            title: Text(
                              'Recent tasks',
                              style: text.titleMedium,
                            ),
                            trailing: TextButton(
                              onPressed: () =>
                                  push(context, const AllTasksScreen()),
                              child: const Text('View all'),
                            ),
                          ),
                          for (final t in data.tasks)
                            StatusTile(
                              title: t.heading,
                              subtitle:
                                  '${t.assigneeLabel} · due ${shortDate(t.dueDate)}',
                              status: t.status.label,
                              onTap: () =>
                                  push(context, TaskDetailScreen(task: t)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openChat(BuildContext context) => showGeneralDialog<void>(
    context: context,
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, _, _) => const ChatPanel(),
    transitionBuilder: (context, animation, _, child) => SlideTransition(
      position: Tween(
        begin: const Offset(0, -1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    ),
  );
}
