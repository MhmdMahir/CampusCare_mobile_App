import 'package:flutter/material.dart';

import 'account_screen.dart';
import 'dashboard_screen.dart';
import 'manage_screen.dart';
import 'profile_screen.dart';
import 'review_screen.dart';

/// Admin home: bottom nav with 5 tabs (order matches Figma).
class AdminMainPage extends StatefulWidget {
  const AdminMainPage({super.key});

  @override
  State<AdminMainPage> createState() => _AdminMainPageState();
}

class _AdminMainPageState extends State<AdminMainPage> {
  int _index = 2; // Dashboard is the middle tab and opens first
  late final _pager = PageController(initialPage: _index);

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  static const _pages = [
    ReviewScreen(),
    AccountScreen(),
    DashboardScreen(),
    ManageScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Swipe left/right to change tab; tapping the nav bar jumps straight there.
      body: PageView(
        controller: _pager,
        onPageChanged: (i) => setState(() => _index = i),
        children: [for (final p in _pages) _KeepAlive(child: p)],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _pager.jumpToPage,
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
          NavigationDestination(icon: Icon(Icons.grid_view), label: 'Manage'),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

/// Keeps a tab's state (scroll position, selected segment) when swiped away,
/// like the IndexedStack did before.
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});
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
