import 'package:flutter/material.dart';

import '../../../shared/repositories/repositories.dart';

import '../../../shared/models/app_user.dart';
import 'create_account_screen.dart';
import 'user_detail_screen.dart';
import '../../../shared/widgets/widgets.dart';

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
        body: DbBuilder(
          pullToRefresh: true,
          load: () => Repos.users.getAll(),
          builder: (context, users) => FilteredList<AppUser>(
            hint: 'Search name or email',
            scrollChips: true,
            filters: ['All', for (final r in UserRole.values) r.label],
            items: users,
            matches: (u, filter, q) =>
                (filter == 'All' || u.role.label == filter) &&
                '${u.name} ${u.email}'.toLowerCase().contains(q),
            itemBuilder: (context, u) => StatusTile(
              title: u.name,
              subtitle: u.email,
              status: u.role.label,
              onTap: () => push(context, UserDetailScreen(user: u)),
            ),
          ),
        ),
      ),
    );
  }
}
