import 'package:flutter/material.dart';

import '../../../shared/models/app_user.dart';
import '../../../shared/widgets/widgets.dart';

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
          DetailRow('Name', user.name),
          DetailRow('Email', user.email),
          DetailRow('Role', user.role.label),
          if (user.campusId != null)
            DetailRow(
              user.role == UserRole.student ? 'Student ID' : 'Staff ID',
              user.campusId!,
            ),
        ],
      ),
    );
  }
}
