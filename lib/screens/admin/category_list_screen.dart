import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'category_form_screen.dart';
import 'widgets.dart';

/// Category list shown inside the Manage tab. Tap edits, long-press deletes.
class CategoryListScreen extends StatefulWidget {
  const CategoryListScreen({super.key});

  @override
  State<CategoryListScreen> createState() => _CategoryListScreenState();
}

class _CategoryListScreenState extends State<CategoryListScreen> {
  final _categories = [...categories];

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: 88), // clear the FAB
    children: [
      for (final c in _categories)
        ListTile(
          title: Text(c.$1),
          subtitle: Text(c.$2),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => push(context, const CategoryFormScreen()),
          onLongPress: () async {
            final ok = await confirmDelete(
              context,
              c.$1,
              'Existing reports keep this category, but new reports can’t use it. This can’t be undone.',
            );
            if (ok) setState(() => _categories.remove(c));
          },
        ),
    ],
  );
}
