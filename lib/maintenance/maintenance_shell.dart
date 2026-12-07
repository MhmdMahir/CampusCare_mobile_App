import 'package:flutter/material.dart';

import 'pages/dashboard_page.dart';
import 'services/task_service.dart';

class MaintenanceShell extends StatefulWidget {
  const MaintenanceShell({
    super.key,
    required this.userId,
    required this.userName,
  });

  final String userId;
  final String userName;

  @override
  State<MaintenanceShell> createState() => _MaintenanceShellState();
}

class _MaintenanceShellState extends State<MaintenanceShell> {
  final _taskService = TaskService();
  int _index = 0;

  void _goTo(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      DashboardPage(
        userId: widget.userId,
        userName: widget.userName,
        taskService: _taskService,
        onViewAll: () => _goTo(1),
        onTaskTap: (task) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Task detail for ${task.shortId} coming soon')),
        ),
      ),
      const _ComingSoon(title: 'Task List'),
      const _ComingSoon(title: 'Notifications'),
      const _ComingSoon(title: 'Profile'),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _goTo,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.list),
            label: 'Task List',
          ),
          NavigationDestination(
            icon: Icon(Icons.inbox_outlined),
            selectedIcon: Icon(Icons.inbox),
            label: 'Notifications',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_circle_outlined),
            selectedIcon: Icon(Icons.account_circle),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Text('$title coming soon',
            style: Theme.of(context).textTheme.titleMedium),
      ),
    );
  }
}
