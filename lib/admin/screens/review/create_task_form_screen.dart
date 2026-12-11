import 'package:flutter/material.dart';

import '../../../shared/models/report.dart';
import '../../../shared/models/task.dart';
import '../../view_models/create_task_view_model.dart';
import '../../widgets/widgets.dart';

/// Approve a report by creating a maintenance task for it.
class CreateTaskFormScreen extends StatefulWidget {
  const CreateTaskFormScreen({super.key, required this.report});
  final Report report;

  @override
  State<CreateTaskFormScreen> createState() => _CreateTaskFormScreenState();
}

class _CreateTaskFormScreenState extends State<CreateTaskFormScreen> {
  final _dueDateText = TextEditingController();
  final _instructions = TextEditingController();
  late final _model = CreateTaskViewModel(widget.report);

  @override
  void dispose() {
    _model.dispose();
    _dueDateText.dispose();
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 1, now.month, now.day),
      initialDate: _model.dueDate ?? now,
    );
    if (d == null) return;
    _model.setDueDate(d);
    _dueDateText.text = _model.dueDateLabel;
  }

  Future<void> _submit() async {
    if (!await _model.submit(_instructions.text) || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.popUntil(context, (r) => r.isFirst);
    messenger.showSnackBar(const SnackBar(content: Text('Task Created.')));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _model,
      builder: (context, _) => _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final r = widget.report;
    return Scaffold(
      appBar: AppBar(title: const Text('Create task')),
      bottomNavigationBar: BottomActions(
        onlineOnly: true,
        primary: 'Approve & create task',
        onPrimary: _submit,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          SummaryCard(r.title, r.subtitle),
          const SizedBox(height: 18),
          DropdownMenu<TaskPriority>(
            expandedInsets: EdgeInsets.zero,
            label: const Text('Priority'),
            initialSelection: _model.priority,
            onSelected: _model.setPriority,
            dropdownMenuEntries: [
              for (final p in TaskPriority.values)
                DropdownMenuEntry(value: p, label: p.label),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _dueDateText,
            readOnly: true,
            onTap: _pickDate,
            decoration: InputDecoration(
              labelText: 'Due date',
              hintText: 'DD/MM/YYYY',
              errorText: _model.showErrors && _model.dueDate == null
                  ? 'Pick a due date'
                  : null,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _instructions,
            minLines: 4,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Instructions',
              hintText: 'Notes for the maintenance staff',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
