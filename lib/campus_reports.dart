import 'package:flutter/widgets.dart';

enum ReportStatus {
  pending('Pending'),
  inProgress('In progress');

  const ReportStatus(this.label);
  final String label;
}

typedef CampusReport = ({String title, ReportStatus status});

class CampusBlock {
  const CampusBlock(this.name, this.label, this.pin, this.reports);

  final String name;
  final Offset label;
  final Offset pin;
  final List<CampusReport> reports;
}

const _pending = ReportStatus.pending;
const _inProgress = ReportStatus.inProgress;

// Sample data for the illustrative map. Offsets use the Figma map's canvas.
const campusBlocks = [
  CampusBlock('Block A', Offset(31, 89), Offset(75, 124.5), [
    (title: 'Corridor light is out', status: _pending),
    (title: 'Leaking water fountain', status: _inProgress),
    (title: 'Loose stair handrail', status: _pending),
  ]),
  CampusBlock('Block B', Offset(203, 88), Offset(235, 124.5), [
    (title: 'Classroom air conditioning issue', status: _pending),
    (title: 'Damaged door closer', status: _inProgress),
  ]),
  CampusBlock('Block C', Offset(105, 161), Offset(169, 143.5), [
    (title: 'Projector does not turn on', status: _pending),
  ]),
  CampusBlock('Block D', Offset(258, 238), Offset(291, 219.5), [
    (title: 'Broken walkway light', status: _pending),
    (title: 'Blocked drain', status: _inProgress),
    (title: 'Damaged bench', status: _pending),
    (title: 'Loose floor tile', status: _inProgress),
  ]),
  CampusBlock('Block E', Offset(40, 286), Offset(78, 278.5), [
    (title: 'Restroom tap is leaking', status: _inProgress),
    (title: 'Missing room sign', status: _pending),
  ]),
  CampusBlock('Block F', Offset(168, 284), Offset(201, 303.5), [
    (title: 'Door lock needs repair', status: _inProgress),
  ]),
  CampusBlock('Block G', Offset(54, 432), Offset(90, 427.5), [
    (title: 'Damaged bicycle rack', status: _pending),
    (title: 'Overflowing recycling bin', status: _pending),
  ]),
  CampusBlock('Block H', Offset(265, 466), Offset(301, 449.5), [
    (title: 'Uneven pavement at entrance', status: _pending),
  ]),
];
