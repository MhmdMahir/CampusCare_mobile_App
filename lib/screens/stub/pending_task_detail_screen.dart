import 'package:flutter/material.dart';

class PendingTaskDetailScreen extends StatelessWidget {
  const PendingTaskDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Task detail')),
      body: const Center(child: Text('Task detail')),
    );
  }
}
