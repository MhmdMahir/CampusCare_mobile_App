import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'create_account_screen.dart';
import 'user_detail_screen.dart';
import 'widgets.dart';

class UserListScreen extends StatelessWidget {
  const UserListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (_, _) => [
          tabAppBar(
            context,
            'Accounts',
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
          items: users,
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
