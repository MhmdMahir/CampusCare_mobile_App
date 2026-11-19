import 'package:flutter/material.dart';

class CreateTaskFormScreen extends StatelessWidget {
  const CreateTaskFormScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create task')),
      body: const Center(child: Text('Create task')),
    );
  }
}
