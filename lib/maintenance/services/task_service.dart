import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/maintenance_task.dart';

class TaskService {
  TaskService({SupabaseClient? client})
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  static const _taskSelect = '''
    task_id, report_id, assigned_to, description, priority, status,
    due_date, created_at, completed_at,
    report:reports (
      title, description, photo_url,
      venue:venues ( building, floor, room_code, latitude, longitude ),
      category:categories ( name )
    )
  ''';

  Stream<List<MaintenanceTask>> watchDashboardTasks(String userId) {
    return _db
        .from('tasks')
        .stream(primaryKey: ['task_id'])
        .asyncMap((_) => fetchDashboardTasks(userId));
  }

  Future<List<MaintenanceTask>> fetchDashboardTasks(String userId) async {
    final rows = await _db
        .from('tasks')
        .select(_taskSelect)
        .or('assigned_to.is.null,assigned_to.eq.$userId');
    return rows.map(MaintenanceTask.fromMap).toList();
  }
}
