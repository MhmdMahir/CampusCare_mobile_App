import 'package:flutter/material.dart';

import '../../repositories/admin_offline.dart';
import '../../services/manage_service.dart';
import 'category_form_screen.dart';
import '../../widgets/widgets.dart';

/// Category list shown inside the Manage tab. Tap edits, long-press deletes.
class CategoryListScreen extends StatelessWidget {
  const CategoryListScreen({super.key});

  @override
  Widget build(BuildContext context) => DbBuilder(
    pullToRefresh: true,
    load: ManageService.categories,
    builder: (context, categories) => ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 88), // clear the FAB
      children: [
        for (final c in categories)
          ListTile(
            title: Text(c.name),
            subtitle: c.description == null ? null : Text(c.description!),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(context, CategoryFormScreen(category: c)),
            onLongPress: () async {
              if (!AdminOffline.online) {
                return showMessage(
                  context,
                  'You’re offline. Connect to delete.',
                );
              }
              final ok = await confirmDelete(
                context,
                c.name,
                'Existing reports keep this category, but new reports can’t use it. This can’t be undone.',
              );
              if (!ok) return;
              try {
                await ManageService.deleteCategory(c.id);
                if (context.mounted) showMessage(context, 'Category deleted');
              } catch (_) {
                if (context.mounted) {
                  showMessage(
                    context,
                    'Couldn’t delete. Check your connection and try again.',
                  );
                }
              }
            },
          ),
      ],
    ),
  );
}
