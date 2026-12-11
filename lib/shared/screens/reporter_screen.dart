import 'package:flutter/material.dart';

class ReporterScreen extends StatelessWidget {
  const ReporterScreen({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Campus Care'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Log out',
            onPressed: onLogout,
          ),
        ],
      ),
      body: const Center(child: Text('Reporter screen')),
    );
  }
}
