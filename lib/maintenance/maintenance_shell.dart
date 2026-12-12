import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../shared/services/firebase_push_notification_service.dart';
import 'models/maintenance_task.dart';
import 'models/task_filter.dart';
import 'offline/maintenance_offline.dart';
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
import 'utils/errors.dart';
import 'viewmodels/notifications_view_model.dart';
import 'viewmodels/task_feed_view_model.dart';
import 'viewmodels/task_list_view_model.dart';
import 'widgets/message_view.dart';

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

  MaintenanceOffline? _offline;
  late TaskFeedViewModel _feed;
  late TaskListViewModel _taskList;
  late NotificationsViewModel _notifications;
  bool _ready = false;
  String? _openError;

  int _index = 0;
  bool _remindersReady = false;
  List<MaintenanceTask>? _lastRemindedTasks;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    try {
      final offline = await MaintenanceOffline.open(
        userId: widget.userId,
        taskService: _taskService,
        notificationService: _notificationService,
        userService: _userService,
      );
      if (!mounted) {
        await offline.close();
        return;
      }
      _offline = offline;
      _feed = TaskFeedViewModel(
        userId: widget.userId,
        taskService: _taskService,
        offline: offline,
      )..start();
      _taskList = TaskListViewModel(feed: _feed, taskService: _taskService)
        ..loadCategories();
      _notifications = NotificationsViewModel(
        userId: widget.userId,
        notificationService: _notificationService,
        offline: offline,
      )..start();
      _feed.addListener(_onTasksChanged);
      setState(() => _ready = true);
      unawaited(_initReminders());
      final id = pendingTaskId;
      pendingTaskId = null;
      if (id != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => openTask(id));
      }
    } catch (error) {
      logError('OpenOffline', error);
      if (mounted) {
        setState(() {
          _openError = 'Could not open the tasks saved on this device.';
        });
      }
    }
  }

  void _retryOpen() {
    setState(() => _openError = null);
    unawaited(_open());
  }

  @override
  void dispose() {
    if (_ready) {
      _feed.removeListener(_onTasksChanged);
      _notifications.dispose();
      _taskList.dispose();
      _feed.dispose();
    }
    unawaited(_offline?.close());
    super.dispose();
  }

  Future<void> _initReminders() async {
    if (!ReminderService.isSupported) return;
    try {
      await _reminderService.init();
      _remindersReady = true;
      _onTasksChanged();
    } catch (error) {
      logError('Reminders', error);
    }
  }

  void _onTasksChanged() {
    if (!_remindersReady || !_feed.hasLoaded) return;
    final tasks = _feed.tasks;
    if (identical(tasks, _lastRemindedTasks)) return;
    _lastRemindedTasks = tasks;
    unawaited(_syncReminders(tasks));
  }

  Future<void> _syncReminders(List<MaintenanceTask> tasks) async {
    try {
      await _reminderService.sync(tasks, userId: widget.userId);
    } catch (error) {
      logError('Reminders', error);
    }
  }

  Future<void> _sendTestReminder() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _reminderService.sendTestReminder();
      messenger.showSnackBar(const SnackBar(
        content: Text('Test reminder scheduled for 10 seconds from now.'),
      ));
    } catch (error) {
      logError('TestReminder', error);
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not schedule a reminder.')),
      );
    }
  }

  void _goTo(int index) {
    if (_index == index) return;
    setState(() => _index = index);
  }

  void _openMyTasks() {
    _taskList.setTab(TaskTab.mine);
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
    if (!_ready) {
      return Scaffold(
        body: SafeArea(
          child: _openError == null
              ? const Center(child: CircularProgressIndicator())
              : MessageView(
                  icon: Icons.storage_outlined,
                  title: 'Could not open saved data',
                  message: _openError!,
                  actionLabel: 'Try again',
                  onAction: _retryOpen,
                ),
        ),
      );
    }
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          DashboardPage(
            feed: _feed,
            userName: widget.userName,
            onViewAll: _openMyTasks,
            onTaskTap: _openTask,
          ),
          TaskListPage(viewModel: _taskList, onTaskTap: _openTask),
          NotificationsPage(
            viewModel: _notifications,
            onOpenTask: _openTaskById,
          ),
          ProfilePage(
            userId: widget.userId,
            userService: _userService,
            offline: _offline,
            onLogout: widget.onLogout,
            onTestReminder: kDebugMode && ReminderService.isSupported
                ? _sendTestReminder
                : null,
          ),
        ],
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: _notifications,
        builder: (context, _) {
          final unread = _notifications.unreadCount;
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
