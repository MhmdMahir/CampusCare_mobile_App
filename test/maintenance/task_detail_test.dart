import 'package:flutter_test/flutter_test.dart';
import 'package:campus_care_app/maintenance/models/maintenance_task.dart';
import 'package:campus_care_app/maintenance/models/task_detail.dart';
import 'package:campus_care_app/maintenance/models/task_submission.dart';

MaintenanceTask _task(String status, {String? assignedTo}) {
  return MaintenanceTask(
    id: 'id',
    reportId: '',
    title: '',
    venueName: '',
    categoryName: '',
    instructions: '',
    priority: 'medium',
    status: status,
    assignedTo: assignedTo,
  );
}

TaskSubmission _submission(String status, {String? reason}) {
  return TaskSubmission(
    id: 's1',
    details: 'Did the work',
    status: status,
    rejectionReason: reason,
  );
}

void main() {
  group('actionFor', () {
    TaskAction action(String status, {String? assignedTo}) =>
        TaskDetail(task: _task(status, assignedTo: assignedTo))
            .actionFor('me');

    test('unassigned open or overdue task can be claimed', () {
      expect(action(TaskStatus.open), TaskAction.claim);
      expect(action(TaskStatus.overdue), TaskAction.claim);
    });

    test('my active tasks can be submitted', () {
      expect(action(TaskStatus.assigned, assignedTo: 'me'), TaskAction.submit);
      expect(action(TaskStatus.rework, assignedTo: 'me'), TaskAction.submit);
      expect(action(TaskStatus.overdue, assignedTo: 'me'), TaskAction.submit);
    });

    test('pending and completed tasks are locked', () {
      expect(action(TaskStatus.pendingReview, assignedTo: 'me'),
          TaskAction.pendingReview);
      expect(action(TaskStatus.completed, assignedTo: 'me'), TaskAction.closed);
    });

    test('someone else\'s task is unavailable', () {
      expect(action(TaskStatus.assigned, assignedTo: 'other'),
          TaskAction.unavailable);
    });
  });

  test('rejection reason only shows for reworked tasks', () {
    final rejected = _submission(SubmissionStatus.rejected, reason: 'Still leaking');
    expect(
      TaskDetail(
        task: _task(TaskStatus.rework, assignedTo: 'me'),
        latestSubmission: rejected,
      ).rejectionReason,
      'Still leaking',
    );
    expect(
      TaskDetail(
        task: _task(TaskStatus.assigned, assignedTo: 'me'),
        latestSubmission: rejected,
      ).rejectionReason,
      isNull,
    );
  });

  test('photo url accepts a single url or a list', () {
    expect(TaskSubmission.parsePhotoUrls('a.jpg'), ['a.jpg']);
    expect(TaskSubmission.parsePhotoUrls(['a.jpg', 'b.jpg']), ['a.jpg', 'b.jpg']);
    expect(TaskSubmission.parsePhotoUrls(null), isEmpty);
  });
}
