import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/maintenance_task.dart';
import '../models/task_detail.dart';
import '../models/task_submission.dart';
import '../utils/errors.dart';

enum ClaimOutcome { claimed, taken }

class TaskService {
  TaskService({SupabaseClient? client})
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;
  int _uploadCount = 0;

  static const _timeout = Duration(seconds: 15);
  static const _uploadTimeout = Duration(seconds: 60);

  static const reportBucket = 'report-photos';
  static const completionBucket = 'Completion_images';

  static const _taskSelect = '''
    task_id, report_id, assigned_to, description, priority, status,
    due_date, created_at, completed_at,
    report:reports (
      title, description, photo_url,
      venue:venues ( building, floor, room_code, latitude, longitude ),
      category:categories ( name )
    )
  ''';

  static const _submissionSelect = '''
    submission_id, details, photo_url, submitted_at,
    status, rejection_reason, reviewed_at
  ''';

  Stream<List<MaintenanceTask>> watchWorkerTasks(String userId) {
    return _db
        .from('tasks')
        .stream(primaryKey: ['task_id'])
        .asyncMap((_) => fetchWorkerTasks(userId));
  }

  Future<List<MaintenanceTask>> fetchWorkerTasks(String userId) async {
    final rows = await _db
        .from('tasks')
        .select(_taskSelect)
        .or('assigned_to.is.null,assigned_to.eq.$userId')
        .timeout(_timeout);
    return rows.map(MaintenanceTask.fromMap).toList();
  }

  Stream<void> watchTaskChanges() {
    return _db
        .from('tasks')
        .stream(primaryKey: ['task_id'])
        .map((_) {});
  }

  Future<List<Map<String, dynamic>>> fetchWorkerTaskRows(String userId) {
    return _db
        .from('tasks')
        .select(_taskSelect)
        .or('assigned_to.is.null,assigned_to.eq.$userId')
        .timeout(_timeout);
  }

  Future<Map<String, dynamic>?> fetchTaskRow(String taskId) {
    return _db
        .from('tasks')
        .select(_taskSelect)
        .eq('task_id', taskId)
        .maybeSingle()
        .timeout(_timeout);
  }

  Future<Map<String, Map<String, dynamic>>> fetchLatestSubmissionRows(
    String userId,
  ) async {
    final rows = await _db
        .from('task_submissions')
        .select('task_id, $_submissionSelect')
        .eq('submitted_by', userId)
        .order('submitted_at', ascending: false)
        .limit(300)
        .timeout(_timeout);
    final latest = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      latest.putIfAbsent(row['task_id'] as String, () => row);
    }
    return latest;
  }

  Future<String> uploadCompletionPhotoAt({
    required String path,
    required Uint8List bytes,
    String? contentType,
  }) async {
    await _db.storage
        .from(completionBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType ?? 'image/jpeg',
            upsert: true,
          ),
        )
        .timeout(_uploadTimeout);
    return path;
  }

  Future<void> submitCompletionOnce({
    required String submissionId,
    required String taskId,
    required String userId,
    required String details,
    required List<String> photoPaths,
  }) async {
    await _db.rpc('submit_task_completion_once', params: {
      'p_submission_id': submissionId,
      'p_task_id': taskId,
      'p_submitted_by': userId,
      'p_details': details,
      'p_photo_url':
          photoPaths.length == 1 ? photoPaths.first : jsonEncode(photoPaths),
    }).timeout(_timeout);
  }

  Future<List<String>> fetchCategoryNames() async {
    final rows = await _db
        .from('categories')
        .select('name')
        .order('name')
        .timeout(_timeout);
    return rows.map((row) => row['name'] as String).toList();
  }

  Stream<TaskDetail> watchTaskDetail(String taskId) {
    return _db
        .from('tasks')
        .stream(primaryKey: ['task_id'])
        .eq('task_id', taskId)
        .asyncMap((_) => fetchTaskDetail(taskId));
  }

  Future<TaskDetail> fetchTaskDetail(String taskId) async {
    final row = await _db
        .from('tasks')
        .select(_taskSelect)
        .eq('task_id', taskId)
        .single()
        .timeout(_timeout);
    final submissions = await _db
        .from('task_submissions')
        .select(_submissionSelect)
        .eq('task_id', taskId)
        .order('submitted_at', ascending: false)
        .limit(1)
        .timeout(_timeout);

    final task = MaintenanceTask.fromMap(row);
    final submission =
        submissions.isEmpty ? null : TaskSubmission.fromMap(submissions.first);

    final reportPhotoUrl =
        await resolvePhotoUrl(task.photoUrl, bucket: reportBucket);
    final submissionPhotoUrls = <String>[];
    for (final value in submission?.photoUrls ?? const <String>[]) {
      final url = await resolvePhotoUrl(value, bucket: completionBucket);
      if (url != null) submissionPhotoUrls.add(url);
    }

    return TaskDetail(
      task: task,
      latestSubmission: submission,
      reportPhotoUrl: reportPhotoUrl,
      submissionPhotoUrls: submissionPhotoUrls,
    );
  }

  Future<String?> resolvePhotoUrl(String? value, {required String bucket}) async {
    if (value == null || value.isEmpty) return null;
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    final path =
        value.startsWith('$bucket/') ? value.substring(bucket.length + 1) : value;
    try {
      return await _db.storage
          .from(bucket)
          .createSignedUrl(path, 60 * 60)
          .timeout(_timeout);
    } catch (_) {
      return null;
    }
  }

  Future<ClaimOutcome> claimTask({
    required String taskId,
    required String userId,
  }) async {
    final updated = await _db
        .from('tasks')
        .update({'assigned_to': userId, 'status': TaskStatus.assigned})
        .eq('task_id', taskId)
        .isFilter('assigned_to', null)
        .inFilter('status', [TaskStatus.open, TaskStatus.overdue])
        .select('task_id')
        .timeout(_timeout);
    if (updated.isNotEmpty) return ClaimOutcome.claimed;

    final current = await _db
        .from('tasks')
        .select('assigned_to')
        .eq('task_id', taskId)
        .maybeSingle()
        .timeout(_timeout);
    if (current == null) return ClaimOutcome.taken;
    final assignedTo = current['assigned_to'] as String?;
    if (assignedTo == userId) return ClaimOutcome.claimed;
    if (assignedTo == null) {
      throw const AppException(
          'The claim was blocked by a permission rule. Please contact the admin.');
    }
    return ClaimOutcome.taken;
  }

  Future<String> uploadCompletionPhoto({
    required String taskId,
    required Uint8List bytes,
    required String fileName,
    String? contentType,
  }) async {
    final dot = fileName.lastIndexOf('.');
    final extension =
        dot == -1 ? 'jpg' : fileName.substring(dot + 1).toLowerCase();
    _uploadCount++;
    final path = '$taskId/'
        '${DateTime.now().millisecondsSinceEpoch}_$_uploadCount.$extension';
    await _db.storage.from(completionBucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType ?? 'image/jpeg'),
        )
        .timeout(_uploadTimeout);
    return path;
  }

  Future<void> submitCompletion({
    required String taskId,
    required String userId,
    required String details,
    required List<String> photoPaths,
  }) async {
    await _db.rpc('submit_task_completion', params: {
      'p_task_id': taskId,
      'p_submitted_by': userId,
      'p_details': details,
      'p_photo_url':
          photoPaths.length == 1 ? photoPaths.first : jsonEncode(photoPaths),
    }).timeout(_timeout);
  }
}
