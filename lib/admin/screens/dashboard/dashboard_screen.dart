import 'package:flutter/material.dart';

import '../../../shared/repositories/repositories.dart';

import '../../../shared/models/report.dart';
import '../../../shared/models/task.dart';
import 'all_reports_screen.dart';
import 'all_tasks_screen.dart';
import '../report_detail_screen.dart';
import '../task_detail_screen.dart';
import '../../../shared/widgets/chat_panel.dart';
import '../../../shared/widgets/widgets.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: DbBuilder(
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
        builder: (context, data) => CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              toolbarHeight: 128,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card.outlined(
                    margin: EdgeInsets.zero,
                    shape: const StadiumBorder(),
                    child: ListTile(
                      shape: const StadiumBorder(),
                      leading: const Icon(Icons.auto_awesome),
                      title: const Text('Ask Campus Care AI'),
                      onTap: () => _openChat(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('Dashboard', style: text.headlineMedium),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text('Good morning, Admin', style: text.bodyMedium),
                  ),

                  // Stat tiles: 2 x 2 grid of M3 filled cards
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.8,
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

                  ListTile(
                    title: Text('Recent reports', style: text.titleMedium),
                    trailing: TextButton(
                      onPressed: () => push(context, const AllReportsScreen()),
                      child: const Text('View all'),
                    ),
                  ),
                  for (final r in data.reports)
                    StatusTile(
                      title: r.title,
                      subtitle: r.subtitle,
                      status: r.status.label,
                      onTap: () => push(context, ReportDetailScreen(report: r)),
                    ),

                  ListTile(
                    title: Text('Recent tasks', style: text.titleMedium),
                    trailing: TextButton(
                      onPressed: () => push(context, const AllTasksScreen()),
                      child: const Text('View all'),
                    ),
                  ),
                  for (final t in data.tasks)
                    StatusTile(
                      title: t.heading,
                      subtitle:
                          '${t.assigneeLabel} · due ${shortDate(t.dueDate)}',
                      status: t.status.label,
                      onTap: () => push(context, TaskDetailScreen(task: t)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openChat(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, c) => ChatPanel(scrollController: c),
      ),
    ),
  );
}
