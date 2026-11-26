import 'package:flutter/material.dart';

import '../../shared/repositories/repositories.dart';

import '../../shared/models/app_user.dart';
import 'widgets.dart';

class UserDetailScreen extends StatelessWidget {
  const UserDetailScreen({super.key, required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('User detail')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        children: [
          AvatarHeader(user.name, user.email),
          const SizedBox(height: 16),
          ...userDetailRows(user),
          if (user.role == UserRole.student || user.role == UserRole.staff)
            DbBuilder(
              load: () => Repos.reports.countByReporter(user.name),
              builder: (context, n) => DetailRow('Reports submitted', '$n'),
            ),
        ],
      ),
    );
  }
}

/// Role-specific rows shared by User detail and Profile.
List<Widget> userDetailRows(AppUser u) => [
  DetailRow('Role', u.role.label),
  if (u.campusId != null)
    DetailRow(
      u.role == UserRole.student ? 'Student ID' : 'Staff ID',
      u.campusId!,
    ),
  if (u.faculty != null) DetailRow('Faculty', u.faculty!),
  if (u.department != null) DetailRow('Department', u.department!),
  if (u.joinedAt != null) DetailRow('Joined', longDate(u.joinedAt!)),
];
