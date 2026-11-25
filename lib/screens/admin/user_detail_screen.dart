import 'package:flutter/material.dart';

import 'widgets.dart';

class UserDetailScreen extends StatelessWidget {
  const UserDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('User detail')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        children: const [
          AvatarHeader('Lim Wei Jie', 'limwj-wm24@student.tarc.edu.my'),
          SizedBox(height: 16),
          DetailRow('Role', 'Student'),
          DetailRow('Student ID', '24WMR09876'),
          DetailRow('Faculty', 'FOCS'),
          DetailRow('Joined', '3 Jun 2026'),
          DetailRow('Reports submitted', '4'),
        ],
      ),
    );
  }
}
