import 'package:flutter/material.dart';

import '../view_models/report_form_view_model.dart';
import '../widgets/reporter_design.dart';

class AssignedLocationFields extends StatelessWidget {
  const AssignedLocationFields({super.key, required this.model});
  final ReportFormViewModel model;

  @override
  Widget build(BuildContext context) {
    if (model.loadingLocations) {
      return const LinearProgressIndicator(
        semanticsLabel: 'Loading assigned locations',
      );
    }
    if (model.locationError case final error?) {
      return ReporterCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(error),
            TextButton(
              onPressed: model.loadLocations,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    if (model.locations.isEmpty) {
      return ReporterCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ask your campus administrator to assign a reporting location.',
            ),
            TextButton(
              onPressed: model.loadLocations,
              child: const Text('Refresh locations'),
            ),
          ],
        ),
      );
    }
    final location = model.location;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(
          'Campus',
          'Choose campus',
          model.campusId,
          model.campuses,
          model.selectCampus,
        ),
        const SizedBox(height: 12),
        _field(
          'Block',
          'Choose block',
          model.block,
          _labels(model.blocks),
          model.selectBlock,
        ),
        const SizedBox(height: 12),
        _field(
          'Floor',
          'Choose floor',
          model.floor,
          _labels(model.floors),
          model.selectFloor,
        ),
        const SizedBox(height: 12),
        _field(
          'Room / area',
          'Choose room or area',
          model.room,
          _labels(model.rooms),
          model.selectRoom,
        ),
        const SizedBox(height: 30),
        const Text('Check selected location', style: reporterTitle),
        const SizedBox(height: 12),
        ReporterCard(
          color: reporterTint,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 18,
              children: [
                const Icon(Icons.my_location, color: reporterPrimary),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      if (location == null)
                        const Text(
                          'Choose where the issue occurred',
                          style: reporterCaption,
                        )
                      else ...[
                        Text(
                          '${location.block} · ${location.floor}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${location.room} · ${location.campus}',
                          style: reporterCaption,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Map<String, String> _labels(Iterable<String> values) => {
    for (final value in values) value: value,
  };

  Widget _field(
    String label,
    String hint,
    String? value,
    Map<String, String> choices,
    ValueChanged<String?> select,
  ) {
    if (choices.length <= 1) {
      final labelValue = choices[value];
      return ReporterField(
        label,
        InputDecorator(
          decoration: const InputDecoration(),
          child: Text(
            labelValue ?? hint,
            style: TextStyle(
              color: labelValue == null ? reporterMuted : reporterInk,
            ),
          ),
        ),
      );
    }
    return ReporterField(
      label,
      DropdownButtonFormField<String>(
        key: ValueKey((label, value)),
        initialValue: value,
        hint: Text(hint),
        isExpanded: true,
        items: [
          for (final entry in choices.entries)
            DropdownMenuItem(
              value: entry.key,
              child: Text(
                entry.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: select,
      ),
    );
  }
}
