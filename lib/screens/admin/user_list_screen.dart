import 'package:flutter/material.dart';

import 'create_account_screen.dart';
import 'user_detail_screen.dart';
import 'widgets.dart';

class UserListScreen extends StatelessWidget {
  const UserListScreen({super.key});

  // Sample data from the Figma design. Replace with real data later.
  static const _users = [
    ('Lim Wei Jie', 'limwj-wm24@student.tarc.edu.my', 'Student'),
    ('Dr. Nurul Aina', 'nurulaina@tarc.edu.my', 'Staff'),
    ('Kumar Raj', 'kumar.raj@tarc.edu.my', 'Maintenance'),
    ('Siti Hajar', 'siti.hajar@tarc.edu.my', 'Maintenance'),
    ('Tan Mei Ling', 'tanml-wp23@student.tarc.edu.my', 'Student'),
    ('Ahmad Faiz', 'ahmad.faiz@tarc.edu.my', 'Maintenance'),
    ('Admin Office', 'admin@tarc.edu.my', 'Admin'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (_, _) => [
          SliverAppBar(
            pinned: true,
            title: const Text('Accounts'),
            actions: [
              IconButton(
                tooltip: 'Create accounts',
                icon: const Icon(Icons.add),
                onPressed: () => push(context, const CreateAccountScreen()),
              ),
            ],
          ),
        ],
        body: FilteredList(
          hint: 'Search name or email',
          filters: const ['All', 'Student', 'Staff', 'Maintenance', 'Admin'],
          items: _users,
          matches: (u, filter, q) =>
              (filter == 'All' || u.$3 == filter) &&
              '${u.$1} ${u.$2}'.toLowerCase().contains(q),
          itemBuilder: (context, u) => StatusTile(
            title: u.$1,
            subtitle: u.$2,
            status: u.$3,
            onTap: () => push(context, const UserDetailScreen()),
          ),
        ),
      ),
    );
  }
}
