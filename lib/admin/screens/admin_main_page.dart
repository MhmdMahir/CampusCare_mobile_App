import 'package:flutter/material.dart';

import '../../shared/services/firebase_push_notification_service.dart';
import '../../shared/services/supabase_auth_service.dart';
import '../repositories/admin_offline.dart';
import '../repositories/repositories.dart';
import '../widgets/widgets.dart';
import 'accounts/user_list_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'manage/manage_screen.dart';
import 'profile_screen.dart';
import 'review/review_screen.dart';

/// Admin home: bottom nav with 5 tabs (order matches Figma).
class AdminMainPage extends StatefulWidget {
  const AdminMainPage({super.key});

  @override
  State<AdminMainPage> createState() => _AdminMainPageState();
}

class _AdminMainPageState extends State<AdminMainPage> {
  int _index = 2; // Dashboard is the middle tab and opens first
  final _pager = PageController(initialPage: 2);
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
    _ready = _start();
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

  Future<void> _start() async {
    final email = SupabaseAuthService.instance.currentUser!.email!;
    final me = await Repos.users.getByEmail(email);
    await AdminOffline.start(me!.userId);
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
      body: PageView(
        controller: _pager,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (final page in _pages) _KeepAlive(page)],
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
  Widget build(BuildContext context) => OnlineOnly(
    builder: (context, online) {
      if (online) return const SizedBox.shrink();
      final scheme = Theme.of(context).colorScheme;
      return Material(
        color: scheme.errorContainer,
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'You’re offline. Showing saved data.',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ),
      );
    },
  );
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
