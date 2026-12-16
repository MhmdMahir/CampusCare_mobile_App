import 'package:flutter/material.dart';

import '../../shared/services/firebase_push_notification_service.dart';
import '../view_models/admin_session_view_model.dart';
import '../view_models/sync_status_view_model.dart';
import 'accounts/user_list_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'manage/manage_screen.dart';
import 'profile_screen.dart';
import 'review/review_screen.dart';

class AdminMainPage extends StatefulWidget {
  const AdminMainPage({super.key});

  @override
  State<AdminMainPage> createState() => _AdminMainPageState();
}

class _AdminMainPageState extends State<AdminMainPage> {
  int _index = 2;
  final _pager = PageController(initialPage: 2);
  final _model = AdminSessionViewModel();
  late final Future<void> _ready;

  static const _pages = [
    ReviewScreen(),
    UserListScreen(),
    DashboardScreen(),
    ManageScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _ready = _model.start();
    final id = pendingTaskId;
    final reportId = pendingReportId;
    pendingTaskId = null;
    pendingReportId = null;
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => openTask(id));
    } else if (reportId != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => openAdminReport(reportId),
      );
    }
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _go(int i) {
    setState(() => _index = i);
    _pager.animateToPage(
      i,
      duration: Durations.medium4,
      curve: Easing.standard,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _ready,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Scaffold(
          body: Center(
            child: Text(
              'Could not open the admin workspace. Check your connection.',
            ),
          ),
        );
      }
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return _shell(context);
    },
  );

  Widget _shell(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          PageView(
            controller: _pager,
            physics: const NeverScrollableScrollPhysics(),
            children: [for (final page in _pages) _KeepAlive(page)],
          ),
          const _SyncSpinner(),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _OfflineBanner(),
          NavigationBarTheme(
            data: NavigationBarTheme.of(context).copyWith(
              iconTheme: WidgetStateProperty.resolveWith(
                (states) => IconThemeData(
                  size: 30,
                  color: states.contains(WidgetState.selected)
                      ? Theme.of(context).colorScheme.onSecondaryContainer
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            child: NavigationBar(
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              selectedIndex: _index,
              onDestinationSelected: _go,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.assignment_turned_in_outlined),
                  label: 'Review',
                ),
                NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  label: 'Account',
                ),
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Dashboard',
                ),
                NavigationDestination(
                  icon: Icon(Icons.grid_view),
                  label: 'Manage',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final status = const SyncStatusViewModel().status;
    if (status == null) return const SizedBox.shrink();
    return ValueListenableBuilder(
      valueListenable: status,
      builder: (context, value, _) {
        final waiting = value.pending.length;
        final failed = value.pending
            .where((op) => op.error != null)
            .firstOrNull;
        final text = failed != null
            ? 'A change couldn’t be saved: ${failed.error}'
            : !value.online
            ? 'You’re repositories. Showing saved data.'
            : null;
        if (text == null) return const SizedBox.shrink();
        final scheme = Theme.of(context).colorScheme;
        final color = TextStyle(color: scheme.onErrorContainer);
        return Material(
          color: scheme.errorContainer,
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              child: Column(
                children: [
                  Text(
                    failed == null && !value.online && waiting > 0
                        ? '$text $waiting change${waiting == 1 ? '' : 's'} will sync when you’re back online.'
                        : text,
                    textAlign: TextAlign.center,
                    style: color,
                  ),
                  if (failed != null)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton(
                          onPressed: () =>
                              const SyncStatusViewModel().retry(failed),
                          child: const Text('Retry'),
                        ),
                        TextButton(
                          onPressed: () =>
                              const SyncStatusViewModel().discard(failed),
                          child: const Text('Discard'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SyncSpinner extends StatelessWidget {
  const _SyncSpinner();

  @override
  Widget build(BuildContext context) {
    final status = const SyncStatusViewModel().status;
    if (status == null) return const SizedBox.shrink();
    return ValueListenableBuilder(
      valueListenable: status,
      builder: (context, value, _) {
        final syncing =
            value.online &&
            value.pending.isNotEmpty &&
            value.pending.every((op) => op.error == null);
        if (!syncing) return const SizedBox.shrink();
        return const IgnorePointer(
          child: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.only(top: 16),
                child: RefreshProgressIndicator(),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive(this.child);
  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
