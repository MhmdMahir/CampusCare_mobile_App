import 'package:flutter/material.dart';

import '../../repositories/repositories.dart';

import '../../../shared/models/app_user.dart';
import '../../../shared/models/model_utils.dart';
import '../../../shared/models/report.dart';
import '../../../shared/models/task.dart';
import '../../../shared/services/supabase_auth_service.dart';
import '../../../stub/sample_data.dart';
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
  String? _assignee;
  var _priority = TaskPriority.medium;
  DateTime? _dueDate;
  bool _showErrors = false;

  @override
  void dispose() {
    _dueDateText.dispose();
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 1),
      initialDate: _dueDate ?? now,
    );
    if (d == null) return;
    String two(int n) => n.toString().padLeft(2, '0');
    setState(() => _dueDate = d);
    _dueDateText.text = '${two(d.day)}/${two(d.month)}/${d.year}';
  }

  Future<void> _submit() async {
    if (_dueDate == null) {
      return setState(() => _showErrors = true);
    }
    final instructions = _instructions.text.trim();
    final me = await Repos.users.getByEmail(
      SupabaseAuthService.instance.currentUser?.email ?? adminEmail,
    );
    await Repos.tasks.createFromReport(
      Task(
        id: newId(),
        reportId: widget.report.id,
        createdBy: me!.userId,
        assignedTo: _assignee,
        dueDate: _dueDate!,
        priority: _priority,
        description: instructions.isEmpty ? null : instructions,
      ),
    );
    if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.report;
    return Scaffold(
      appBar: AppBar(title: const Text('Create task')),
      bottomNavigationBar: BottomActions(
        primary: 'Approve & create task',
        onPrimary: _submit,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          SummaryCard(r.title, r.subtitle),
          const SizedBox(height: 18),
          DbBuilder(
            load: () => Repos.users.getAll(role: UserRole.maintenance),
            builder: (context, staff) => DropdownMenu<String>(
              expandedInsets: EdgeInsets.zero,
              label: const Text('Assign to'),
              hintText: 'Select maintenance staff',
              helperText:
                  'Optional. Leave empty to let maintenance staff self-assign.',
              onSelected: (s) => setState(() => _assignee = s),
              dropdownMenuEntries: [
                for (final s in staff)
                  DropdownMenuEntry(value: s.userId, label: s.name),
              ],
            ),
          ),
          const SizedBox(height: 18),
          DropdownMenu<TaskPriority>(
            expandedInsets: EdgeInsets.zero,
            label: const Text('Priority'),
            initialSelection: _priority,
            onSelected: (p) => setState(() => _priority = p ?? _priority),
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
              errorText: _showErrors && _dueDate == null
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
