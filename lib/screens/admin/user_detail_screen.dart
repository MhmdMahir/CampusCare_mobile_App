import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'widgets.dart';

class UserDetailScreen extends StatelessWidget {
  const UserDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('User detail')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        children: [
          AvatarHeader(sampleUser.name, sampleUser.email),
          const SizedBox(height: 16),
          for (final (label, value) in sampleUser.fields)
            DetailRow(label, value),
        ],
      ),
    );
  }
}
