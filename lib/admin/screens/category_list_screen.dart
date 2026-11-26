import 'package:flutter/material.dart';

import '../../shared/services/database_service.dart';
import 'category_form_screen.dart';
import 'widgets.dart';

/// Category list shown inside the Manage tab. Tap edits, long-press deletes.
class CategoryListScreen extends StatelessWidget {
  const CategoryListScreen({super.key});

  @override
  Widget build(BuildContext context) => DbBuilder(
    load: (db) => db.categories(),
    builder: (context, categories) => ListView(
      padding: const EdgeInsets.only(bottom: 88), // clear the FAB
      children: [
        for (final c in categories)
          ListTile(
            title: Text(c.name),
            subtitle: Text(c.description),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(context, CategoryFormScreen(category: c)),
            onLongPress: () async {
              final ok = await confirmDelete(
                context,
                c.name,
                'Existing reports keep this category, but new reports can’t use it. This can’t be undone.',
              );
              if (ok) await DatabaseService.instance.deleteCategory(c.id!);
            },
          ),
      ],
    ),
  );
}
