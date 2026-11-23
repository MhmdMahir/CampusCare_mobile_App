import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';

import 'campus_issue_map.dart';
import 'campus_reports.dart';
import 'reporter_repository.dart';
import 'tarumt_campus.dart';

class ReportForm extends StatefulWidget {
  const ReportForm({
    super.key,
    required this.campus,
    required this.repository,
    this.initialPoint,
    this.initialVenue,
  });

  final TarumtCampus campus;
  final ReporterRepository repository;
  final LatLng? initialPoint;
  final CampusVenue? initialVenue;

  @override
  State<ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<ReportForm> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _details = TextEditingController();
  final _customVenue = TextEditingController();
  final _id = const Uuid().v4();
  String? _category;
  CampusVenue? _venue;
  LatLng? _point;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _venue = widget.initialVenue;
    _point = widget.initialPoint ?? _venue?.point;
  }

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    _customVenue.dispose();
    super.dispose();
  }

  Future<void> _chooseVenue() async {
    final selected = await showModalBottomSheet<CampusVenue>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _VenuePicker(venues: widget.campus.venues),
    );
    if (mounted && selected != null) {
      setState(() {
        _venue = selected;
        _point = selected.point;
      });
    }
  }

  Future<void> _choosePin() async {
    final location = await Navigator.push<CampusSelection>(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Choose campus location')),
          body: SafeArea(
            child: CampusIssueMap(
              campus: widget.campus,
              initialPoint: _point,
              pickOnly: true,
            ),
          ),
        ),
      ),
    );
    if (mounted && location != null) {
      setState(() {
        _point = location.point;
        _venue = location.venue;
      });
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final point = _point;
    if (point == null || !widget.campus.contains(point)) {
      setState(
        () => _error = 'Select a venue or choose a location on the campus map.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });

    final draft = ReportDraft(
      id: _id,
      category: _category!,
      venue: _venue?.name ?? _customVenue.text.trim(),
      point: point,
      title: _title.text.trim(),
      details: _details.text.trim(),
    );
    try {
      await widget.repository.submit(draft);
      if (mounted) Navigator.pop(context, draft);
    } on ReporterException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save the report. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _requiredField(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required' : null;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('New facility report')),
        body: SafeArea(
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final category in reportCategories)
                      DropdownMenuItem(value: category, child: Text(category)),
                  ],
                  onChanged: _saving ? null : (value) => _category = value,
                  validator: _requiredField,
                ),
                const SizedBox(height: 12),
                Text(
                  _venue?.name ??
                      (_point == null
                          ? 'No campus location selected'
                          : 'Map pin selected'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _saving ? null : _chooseVenue,
                      icon: const Icon(Icons.location_city),
                      label: const Text('Choose venue'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _saving ? null : _choosePin,
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Choose on map'),
                    ),
                  ],
                ),
                if (_point != null && _venue == null)
                  TextFormField(
                    controller: _customVenue,
                    enabled: !_saving,
                    decoration: const InputDecoration(
                      labelText: 'Venue or location name',
                    ),
                    maxLength: 120,
                    validator: _requiredField,
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _title,
                  enabled: !_saving,
                  decoration: const InputDecoration(labelText: 'Title'),
                  maxLength: 100,
                  validator: _requiredField,
                ),
                TextFormField(
                  controller: _details,
                  enabled: !_saving,
                  decoration: const InputDecoration(
                    labelText: 'Issue details',
                    hintText:
                        'Describe what happened and include the room or floor if relevant.',
                  ),
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 2000,
                  validator: _requiredField,
                ),
                if (_error case final error?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                FilledButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: const Icon(Icons.send_outlined),
                  label: Text(_saving ? 'Submitting…' : 'Submit report'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VenuePicker extends StatefulWidget {
  const _VenuePicker({required this.venues});
  final List<CampusVenue> venues;

  @override
  State<_VenuePicker> createState() => _VenuePickerState();
}

class _VenuePickerState extends State<_VenuePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final venues = widget.venues
        .where((venue) => venue.name.toLowerCase().contains(_query))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .65,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
                decoration: const InputDecoration(
                  labelText: 'Find a venue',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Expanded(
              child: venues.isEmpty
                  ? const Center(child: Text('No matching venues'))
                  : ListView.builder(
                      itemCount: venues.length,
                      itemBuilder: (context, index) {
                        final venue = venues[index];
                        return ListTile(
                          title: Text(venue.name),
                          onTap: () => Navigator.pop(context, venue),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
