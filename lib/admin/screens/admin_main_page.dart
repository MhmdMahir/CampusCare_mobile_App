import 'package:flutter/material.dart';

import 'accounts/user_list_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'manage/manage_screen.dart';
import '../../shared/screens/profile_screen.dart';
import '../../shared/widgets/chat_panel.dart';
import 'review/review_screen.dart';

/// Admin home: bottom nav with 5 tabs (order matches Figma).
class AdminMainPage extends StatefulWidget {
  const AdminMainPage({super.key});

  @override
  State<AdminMainPage> createState() => _AdminMainPageState();
}

class _AdminMainPageState extends State<AdminMainPage> {
  int _index = 2; // Dashboard is the middle tab and opens first

  static const _pages = [
    ReviewScreen(),
    UserListScreen(),
    DashboardScreen(),
    ManageScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(index: _index, children: _pages),
          if (_index == 2)
            DraggableScrollableSheet(
              initialChildSize: 0.09,
              minChildSize: 0.09,
              maxChildSize: 0.9,
              snap: true,
              builder: (context, c) => ChatPanel(scrollController: c),
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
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
