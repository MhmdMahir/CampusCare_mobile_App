import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'all_reports_screen.dart';
import 'all_tasks_screen.dart';
import 'report_detail_screen.dart';
import 'task_detail_screen.dart';
import 'widgets.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          tabAppBar(context, 'Dashboard'),
          SliverList.list(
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
                  for (final (value, label) in dashboardStats)
                    Card.filled(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(value, style: text.headlineMedium),
                            Text(label, style: text.bodySmall),
                          ],
                        ),
                      ),
                    ),
                ],
              ),

              // Recent reports
              ListTile(
                title: Text('Recent reports', style: text.titleMedium),
                trailing: TextButton(
                  onPressed: () => _open(context, const AllReportsScreen()),
                  child: const Text('View all'),
                ),
              ),
              for (final (title, subtitle, status) in recentReports)
                ListTile(
                  title: Text(title),
                  subtitle: Text(subtitle),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(status, style: text.labelLarge),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => _open(context, const ReportDetailScreen()),
                ),

              // Recent tasks
              ListTile(
                title: Text('Recent tasks', style: text.titleMedium),
                trailing: TextButton(
                  onPressed: () => _open(context, const AllTasksScreen()),
                  child: const Text('View all'),
                ),
              ),
              for (final (title, subtitle, status) in recentTasks)
                ListTile(
                  title: Text(title),
                  subtitle: Text(subtitle),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(status, style: text.labelLarge),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => _open(context, const TaskDetailScreen()),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
