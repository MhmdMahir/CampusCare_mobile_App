import 'package:flutter_test/flutter_test.dart';
import 'package:campus_care_app/maintenance/models/completion_draft.dart';
import 'package:campus_care_app/maintenance/models/task_submission.dart';

void main() {
  test('draft survives a save and load round trip', () {
    const draft = CompletionDraft(
      details: 'Replaced both tubes',
      photoPaths: ['/tmp/a.jpg', '/tmp/b.jpg'],
    );
    final restored = CompletionDraft.fromJson(draft.toJson());
    expect(restored.details, draft.details);
    expect(restored.photoPaths, draft.photoPaths);
  });

  test('blank draft counts as empty', () {
    expect(const CompletionDraft(details: '   ').isEmpty, isTrue);
    expect(const CompletionDraft(details: 'x').isEmpty, isFalse);
  });

  test('stored photo value can be one path or a json list', () {
    expect(TaskSubmission.parsePhotoUrls('task/1.jpg'), ['task/1.jpg']);
    expect(
      TaskSubmission.parsePhotoUrls('["task/1.jpg","task/2.jpg"]'),
      ['task/1.jpg', 'task/2.jpg'],
    );
    expect(TaskSubmission.parsePhotoUrls('[broken'), isEmpty);
  });
}
