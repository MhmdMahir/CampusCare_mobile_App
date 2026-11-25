import 'package:flutter/material.dart';

import 'widgets.dart';

/// Reject form shared by reports and tasks. Use the named constructors.
class RejectReasonFormScreen extends StatelessWidget {
  const RejectReasonFormScreen({
    super.key,
    required this.title,
    required this.summaryTitle,
    required this.summarySubtitle,
    required this.reasons,
    required this.detailsHint,
    required this.helper,
    required this.submitLabel,
  });

  // Reasons are placeholders: the design only shows "Select a reason".
  const RejectReasonFormScreen.report({super.key})
    : title = 'Reject report',
      summaryTitle = 'R-0142 · Broken ceiling fan',
      summarySubtitle = 'Block D · D201 · Lim Wei Jie',
      reasons = const [
        'Duplicate report',
        'Not a facility issue',
        'Not enough detail',
        'Other',
      ],
      detailsHint = 'Explain why this report is rejected',
      helper = 'The reporter will see this reason.',
      submitLabel = 'Submit rejection';

  const RejectReasonFormScreen.task({super.key})
    : title = 'Reject task',
      summaryTitle = 'T-0086 · Fix pipe leak',
      summarySubtitle = 'Kumar · Library · Level 2',
      reasons = const [
        'Issue not fixed',
        'Work incomplete',
        'Proof photo unclear',
        'Other',
      ],
      detailsHint = 'What still needs to be fixed?',
      helper = 'The task goes back to the maintenance staff.',
      submitLabel = 'Send back';

  final String title,
      summaryTitle,
      summarySubtitle,
      detailsHint,
      helper,
      submitLabel;
  final List<String> reasons;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      bottomNavigationBar: BottomActions(
        primary: submitLabel,
        onPrimary: () => Navigator.pop(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          SummaryCard(summaryTitle, summarySubtitle),
          const SizedBox(height: 18),
          DropdownMenu<String>(
            expandedInsets: EdgeInsets.zero,
            label: const Text('Reason'),
            hintText: 'Select a reason',
            dropdownMenuEntries: [
              for (final r in reasons) DropdownMenuEntry(value: r, label: r),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            minLines: 4,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: 'Details',
              hintText: detailsHint,
              helperText: helper,
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
