import 'package:flutter/material.dart';

class PendingTasksScreen extends StatelessWidget {
  const PendingTasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pending tasks')),
      body: const Center(child: Text('Pending tasks')),
    );
  }
}
