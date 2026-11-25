import 'package:flutter/material.dart';

class PendingReportsScreen extends StatelessWidget {
  const PendingReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pending reports')),
      body: const Center(child: Text('Pending reports')),
    );
  }
}
