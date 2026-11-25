import 'package:flutter/material.dart';

import 'widgets.dart';

class CategoryFormScreen extends StatelessWidget {
  const CategoryFormScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add category')),
      bottomNavigationBar: BottomActions(
        primary: 'Save category',
        onPrimary: () => Navigator.pop(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        children: const [
          TextField(
            decoration: InputDecoration(
              labelText: 'Category name',
              hintText: 'e.g. Electrical',
              border: OutlineInputBorder(),
            ),
          ),
          SizedBox(height: 18),
          TextField(
            minLines: 4,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: 'Description',
              hintText: 'What kind of issues belong here?',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
