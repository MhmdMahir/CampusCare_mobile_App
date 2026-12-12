import 'package:flutter/material.dart';

import '../../view_models/manage_list_view_model.dart';
import 'category_form_screen.dart';
import '../../widgets/widgets.dart';

class CategoryListScreen extends StatelessWidget {
  const CategoryListScreen({super.key});

  @override
  Widget build(BuildContext context) => DbBuilder(
    pullToRefresh: true,
    load: const ManageListViewModel().categories,
    builder: (context, categories) => ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        for (final c in categories)
          ListTile(
            title: Text(c.name),
            subtitle: c.description == null ? null : Text(c.description!),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(context, CategoryFormScreen(category: c)),
            onLongPress: () async {
              final ok = await confirmDelete(
                context,
                c.name,
                'Existing reports keep this category, but new reports can’t use it. This can’t be undone.',
              );
              if (!ok) return;
              try {
                await const ManageListViewModel().deleteCategory(c.id);
                if (context.mounted) showMessage(context, 'Category deleted');
              } catch (_) {
                if (context.mounted) {
                  showMessage(context, 'Couldn’t delete. Try again.');
                }
              }
            },
          ),
      ],
    ),
  );
}
