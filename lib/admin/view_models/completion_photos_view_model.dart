import '../../maintenance/models/task_submission.dart';
import '../../maintenance/services/task_service.dart';

class CompletionPhotosViewModel {
  Future<List<String>> urls(String? raw) async {
    final service = TaskService();
    final urls = <String>[];
    for (final v in TaskSubmission.parsePhotoUrls(raw)) {
      final url = await service.resolvePhotoUrl(
        v,
        bucket: TaskService.completionBucket,
      );
      if (url != null) urls.add(url);
    }
    return urls;
  }
}
