import 'package:flutter/material.dart';

import 'widgets.dart';

/// Approve a report by creating a maintenance task for it.
class CreateTaskFormScreen extends StatefulWidget {
  const CreateTaskFormScreen({super.key});

  @override
  State<CreateTaskFormScreen> createState() => _CreateTaskFormScreenState();
}

class _CreateTaskFormScreenState extends State<CreateTaskFormScreen> {
  final _dueDate = TextEditingController();

  @override
  void dispose() {
    _dueDate.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 1),
      initialDate: now,
    );
    if (d == null) return;
    String two(int n) => n.toString().padLeft(2, '0');
    _dueDate.text = '${two(d.day)}/${two(d.month)}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    // ponytail: staff list hardcoded from design sample data
    const staff = ['Ahmad', 'Kumar', 'Siti'];
    const priorities = ['Low', 'Medium', 'High'];
    return Scaffold(
      appBar: AppBar(title: const Text('Create task')),
      bottomNavigationBar: BottomActions(
        primary: 'Approve & create task',
        onPrimary: () => Navigator.popUntil(context, (r) => r.isFirst),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          const SummaryCard(
            'R-0142 · Broken ceiling fan',
            'Block D · D201 · Electrical',
          ),
          const SizedBox(height: 18),
          DropdownMenu<String>(
            expandedInsets: EdgeInsets.zero,
            label: const Text('Assign to'),
            hintText: 'Select maintenance staff',
            dropdownMenuEntries: [
              for (final s in staff) DropdownMenuEntry(value: s, label: s),
            ],
          ),
          const SizedBox(height: 18),
          DropdownMenu<String>(
            expandedInsets: EdgeInsets.zero,
            label: const Text('Priority'),
            initialSelection: 'Medium',
            dropdownMenuEntries: [
              for (final p in priorities) DropdownMenuEntry(value: p, label: p),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _dueDate,
            readOnly: true,
            onTap: _pickDate,
            decoration: const InputDecoration(
              labelText: 'Due date',
              hintText: 'DD/MM/YYYY',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          const TextField(
            minLines: 4,
            maxLines: 6,
            decoration: InputDecoration(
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
