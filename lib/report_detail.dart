import 'package:flutter/material.dart';

import 'campus_reports.dart';
import 'reporter_repository.dart';

IconData statusIcon(ReportStatus status) => switch (status) {
  ReportStatus.pending => Icons.schedule,
  ReportStatus.inProgress => Icons.build_outlined,
  ReportStatus.invalid => Icons.cancel_outlined,
  ReportStatus.resolved => Icons.check_circle_outline,
};

String reportDate(BuildContext context, DateTime date) {
  final localizations = MaterialLocalizations.of(context);
  final local = date.toLocal();
  return '${localizations.formatMediumDate(local)} · '
      '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}

class ReportDetail extends StatefulWidget {
  const ReportDetail({
    super.key,
    required this.report,
    required this.repository,
  });
  final CampusReport report;
  final ReporterRepository repository;

  @override
  State<ReportDetail> createState() => _ReportDetailState();
}

class _ReportDetailState extends State<ReportDetail> {
  late CampusReport _report = widget.report;

  Future<void> _refresh() async {
    try {
      final reports = await widget.repository.reports();
      final updated = reports
          .where((item) => item.draft.id == _report.draft.id)
          .firstOrNull;
      if (mounted && updated != null) setState(() => _report = updated);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ReporterException
                ? error.message
                : 'Could not refresh this report.',
          ),
        ),
      );
    }
  }

  Future<void> _feedback() async {
    final feedback = await showDialog<ResolutionFeedback>(
      context: context,
      builder: (context) => _FeedbackDialog(
        onSave: (value) =>
            widget.repository.giveFeedback(_report.draft.id, value),
      ),
    );
    if (!mounted || feedback == null) return;
    setState(
      () => _report = CampusReport(
        _report.draft,
        _report.updates,
        feedback: feedback,
      ),
    );
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final draft = _report.draft;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Report details'),
        actions: [
          IconButton(
            tooltip: 'Refresh report',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.all(20),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Text(draft.title, style: theme.textTheme.headlineSmall),
              Align(
                alignment: Alignment.centerLeft,
                child: Chip(
                  avatar: Icon(statusIcon(_report.status), size: 18),
                  label: Text(_report.status.label),
                ),
              ),
              Text(
                '${draft.category} · ${draft.venue}',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              Text(draft.details),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => Navigator.pop(context, draft.point),
                  icon: const Icon(Icons.place_outlined),
                  label: const Text('Show on campus map'),
                ),
              ),
              const Divider(),
              Text('Status history', style: theme.textTheme.titleLarge),
              for (final update in _report.updates.reversed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(statusIcon(update.status)),
                  title: Text(
                    update.status == ReportStatus.invalid
                        ? 'Rejection reason'
                        : update.status.label,
                  ),
                  subtitle: Text(
                    [?update.note, reportDate(context, update.date)].join('\n'),
                  ),
                ),
              if (_report.feedback case final feedback?) ...[
                const Divider(),
                Text('Your feedback', style: theme.textTheme.titleLarge),
                Text('${feedback.rating} of 5'),
                if (feedback.comment.isNotEmpty) Text(feedback.comment),
              ] else if (_report.status == ReportStatus.resolved)
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    onPressed: _feedback,
                    child: const Text('Give feedback'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedbackDialog extends StatefulWidget {
  const _FeedbackDialog({required this.onSave});
  final Future<void> Function(ResolutionFeedback) onSave;

  @override
  State<_FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<_FeedbackDialog> {
  final _comment = TextEditingController();
  int? _rating;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = (rating: _rating!, comment: _comment.text.trim());
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(value);
      if (mounted) Navigator.pop(context, value);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is ReporterException
            ? error.message
            : 'Could not save feedback. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: const Text('Resolution feedback'),
      scrollable: true,
      content: Column(
        children: [
          DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: _rating,
            decoration: const InputDecoration(
              labelText: 'How satisfied are you?',
            ),
            items: const [
              DropdownMenuItem(value: 1, child: Text('1 · Very dissatisfied')),
              DropdownMenuItem(value: 2, child: Text('2 · Dissatisfied')),
              DropdownMenuItem(value: 3, child: Text('3 · Neutral')),
              DropdownMenuItem(value: 4, child: Text('4 · Satisfied')),
              DropdownMenuItem(value: 5, child: Text('5 · Very satisfied')),
            ],
            onChanged: _saving
                ? null
                : (value) => setState(() => _rating = value),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _comment,
            enabled: !_saving,
            decoration: const InputDecoration(labelText: 'Comment (optional)'),
            minLines: 2,
            maxLines: 4,
            maxLength: 1000,
          ),
          if (_error case final error?) Text(error),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _rating == null || _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Send feedback'),
        ),
      ],
    ),
  );
}
