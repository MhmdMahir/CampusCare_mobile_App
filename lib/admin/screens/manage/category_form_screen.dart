import 'package:flutter/material.dart';

import '../../repositories/repositories.dart';

import '../../../shared/models/category.dart';
import '../../../shared/models/model_utils.dart';
import '../../widgets/widgets.dart';

/// Add a category, or edit [category] when given.
class CategoryFormScreen extends StatefulWidget {
  const CategoryFormScreen({super.key, this.category});
  final ReportCategory? category;

  @override
  State<CategoryFormScreen> createState() => _CategoryFormScreenState();
}

class _CategoryFormScreenState extends State<CategoryFormScreen> {
  late final _name = TextEditingController(text: widget.category?.name);
  late final _description = TextEditingController(
    text: widget.category?.description,
  );
  bool _showErrors = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _showErrors = true);
    final save = widget.category == null
        ? Repos.categories.insert
        : Repos.categories.update;
    final description = _description.text.trim();
    await save(
      ReportCategory(
        id: widget.category?.id ?? newId(),
        name: name,
        description: description.isEmpty ? null : description,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final category = widget.category!;
    final ok = await confirmDelete(
      context,
      category.name,
      'Existing reports keep this category, but new reports can’t use it. This can’t be undone.',
    );
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    await Repos.categories.delete(category.id);
    if (!mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(const SnackBar(content: Text('Category deleted')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.category == null ? 'Add category' : 'Edit category'),
        actions: [
          if (widget.category != null)
            IconButton(
              tooltip: 'Delete category',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      bottomNavigationBar: BottomActions(
        primary: 'Save category',
        onPrimary: _save,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: InputDecoration(
              labelText: 'Category name',
              hintText: 'e.g. Electrical',
              errorText: _showErrors && _name.text.trim().isEmpty
                  ? 'Enter a name'
                  : null,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _description,
            minLines: 4,
            maxLines: 6,
            decoration: const InputDecoration(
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
