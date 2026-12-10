import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'models/app_notification.dart';
import 'models/maintenance_task.dart';
import 'models/task_filter.dart';
import 'pages/dashboard_page.dart';
import 'pages/notifications_page.dart';
import 'pages/profile_page.dart';
import 'pages/submit_completion_page.dart';
import 'pages/task_detail_page.dart';
import 'pages/task_list_page.dart';
import 'services/draft_store.dart';
import 'services/notification_service.dart';
import 'services/reminder_service.dart';
import 'services/task_service.dart';
import 'services/user_service.dart';

class MaintenanceShell extends StatefulWidget {
  const MaintenanceShell({
    super.key,
    required this.userId,
    required this.userName,
    this.onLogout,
  });

  final String userId;
  final String userName;
  final VoidCallback? onLogout;

  @override
  State<MaintenanceShell> createState() => _MaintenanceShellState();
}

class _MaintenanceShellState extends State<MaintenanceShell> {
  final _taskService = TaskService();
  final _notificationService = NotificationService();
  final _userService = UserService();
  final _draftStore = DraftStore();
  final _reminderService = ReminderService();
  StreamSubscription<List<MaintenanceTask>>? _reminderSubscription;
  final _taskTab = ValueNotifier<TaskTab>(TaskTab.available);
  late final Stream<List<AppNotification>> _notificationStream;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _notificationStream =
        _notificationService.watchNotifications(widget.userId);
    _startReminders();
  }

  @override
  void dispose() {
    _reminderSubscription?.cancel();
    _taskTab.dispose();
    super.dispose();
  }

  Future<void> _startReminders() async {
    if (!ReminderService.isSupported) return;
    try {
      await _reminderService.init();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    _reminderSubscription =
        _taskService.watchWorkerTasks(widget.userId).listen(
      (tasks) async {
        try {
          await _reminderService.sync(tasks, userId: widget.userId);
        } catch (_) {}
      },
      onError: (_) {},
    );
  }

  Future<void> _sendTestReminder() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _reminderService.sendTestReminder();
      messenger.showSnackBar(const SnackBar(
        content: Text('Test reminder scheduled for 10 seconds from now.'),
      ));
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not schedule a reminder. $error')),
      );
    }
  }

  void _goTo(int index) => setState(() => _index = index);

  void _openMyTasks() {
    _taskTab.value = TaskTab.mine;
    _goTo(1);
  }

  Future<void> _openTask(MaintenanceTask task) => _openTaskById(task.id);

  Future<void> _openTaskById(String taskId) async {
    final messenger = ScaffoldMessenger.of(context);
    final outcome = await Navigator.of(context).push<ClaimOutcome>(
      MaterialPageRoute(
        builder: (_) => TaskDetailPage(
          taskId: taskId,
          userId: widget.userId,
          taskService: _taskService,
          onSubmitCompletion: _openSubmitCompletion,
        ),
      ),
    );
    if (!mounted || outcome != ClaimOutcome.claimed) return;
    final snackBar = messenger.showSnackBar(
      SnackBar(
        content: const Text('Task claimed. Moved to My tasks.'),
        action: SnackBarAction(label: 'View', onPressed: _openMyTasks),
      ),
    );
    Future.delayed(const Duration(seconds: 4), snackBar.close);
  }

  Future<void> _openSubmitCompletion(MaintenanceTask task) async {
    final navigator = Navigator.of(context);
    final submitted = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => SubmitCompletionPage(
          task: task,
          userId: widget.userId,
          taskService: _taskService,
          draftStore: _draftStore,
        ),
      ),
    );
    if (!mounted || submitted != true) return;
    navigator.popUntil((route) => route.isFirst);
    _openMyTasks();
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      DashboardPage(
        userId: widget.userId,
        userName: widget.userName,
        taskService: _taskService,
        onViewAll: _openMyTasks,
        onTaskTap: _openTask,
      ),
      TaskListPage(
        userId: widget.userId,
        taskService: _taskService,
        tab: _taskTab,
        onTaskTap: _openTask,
      ),
      NotificationsPage(
        userId: widget.userId,
        notificationService: _notificationService,
        onOpenTask: _openTaskById,
      ),
      ProfilePage(
        userId: widget.userId,
        userService: _userService,
        onLogout: widget.onLogout,
        onTestReminder: kDebugMode && ReminderService.isSupported
            ? _sendTestReminder
            : null,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: StreamBuilder<List<AppNotification>>(
        stream: _notificationStream,
        builder: (context, snapshot) {
          final unread = AppNotification.unreadCount(snapshot.data ?? const []);
          return NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _goTo,
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Dashboard',
              ),
              const NavigationDestination(
                icon: Icon(Icons.list),
                label: 'Task List',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  child: const Icon(Icons.inbox_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  child: const Icon(Icons.inbox),
                ),
                label: 'Notifications',
              ),
              const NavigationDestination(
                icon: Icon(Icons.account_circle_outlined),
                selectedIcon: Icon(Icons.account_circle),
                label: 'Profile',
              ),
            ],
          );
        },
      ),
    );
  }
}
