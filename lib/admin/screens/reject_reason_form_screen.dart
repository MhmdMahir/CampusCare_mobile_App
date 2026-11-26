import 'package:flutter/material.dart';

import '../../shared/services/database_service.dart';
import '../../stub/sample_data.dart';
import '../models/report.dart';
import '../models/task.dart';
import 'widgets.dart';

/// Reject form shared by reports and tasks. Use the named constructors.
class RejectReasonFormScreen extends StatefulWidget {
  const RejectReasonFormScreen({
    super.key,
    required this.title,
    required this.summary,
    required this.reasons,
    required this.detailsHint,
    required this.helper,
    required this.submitLabel,
    required this.onSubmit,
  });

  RejectReasonFormScreen.report(Report r, {super.key})
    : title = 'Reject report',
      summary = ('${r.id} · ${r.title}', '${r.location} · ${r.reportedBy}'),
      reasons = reportRejectReasons,
      detailsHint = 'Explain why this report is rejected',
      helper = 'The reporter will see this reason.',
      submitLabel = 'Submit rejection',
      onSubmit = ((reason) => DatabaseService.instance.setReportStatus(
        r.id,
        ReportStatus.rejected,
        rejectReason: reason,
      ));

  /// Sends the task back to maintenance staff (status → Assigned).
  RejectReasonFormScreen.task(Task t, {super.key})
    : title = 'Reject task',
      summary = (t.heading, '${t.assignee} · ${t.location ?? ''}'),
      reasons = taskRejectReasons,
      detailsHint = 'What still needs to be fixed?',
      helper = 'The task goes back to the maintenance staff.',
      submitLabel = 'Send back',
      onSubmit = ((reason) => DatabaseService.instance.setTaskStatus(
        t.id,
        TaskStatus.assigned,
        rejectReason: reason,
      ));

  final String title, detailsHint, helper, submitLabel;
  final (String, String) summary; // (title, subtitle)
  final List<String> reasons;

  /// Saves the rejection. Receives "Reason: details" (details may be empty).
  final Future<void> Function(String reason) onSubmit;

  @override
  State<RejectReasonFormScreen> createState() => _RejectReasonFormScreenState();
}

class _RejectReasonFormScreenState extends State<RejectReasonFormScreen> {
  String? _reason;
  final _details = TextEditingController();
  bool _showError = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_reason == null) return setState(() => _showError = true);
    final details = _details.text.trim();
    await widget.onSubmit(details.isEmpty ? _reason! : '$_reason: $details');
    if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      bottomNavigationBar: BottomActions(
        primary: widget.submitLabel,
        onPrimary: _submit,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          SummaryCard(widget.summary.$1, widget.summary.$2),
          const SizedBox(height: 18),
          DropdownMenu<String>(
            expandedInsets: EdgeInsets.zero,
            label: const Text('Reason'),
            hintText: 'Select a reason',
            errorText: _showError && _reason == null ? 'Choose a reason' : null,
            onSelected: (r) => setState(() => _reason = r),
            dropdownMenuEntries: [
              for (final r in widget.reasons)
                DropdownMenuEntry(value: r, label: r),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _details,
            minLines: 4,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: 'Details',
              hintText: widget.detailsHint,
              helperText: widget.helper,
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
