import 'package:flutter/material.dart';

class ConfirmationListScreen extends StatelessWidget {
  const ConfirmationListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Confirm accounts')),
      body: const Center(child: Text('Confirm accounts')),
    );
  }
}
