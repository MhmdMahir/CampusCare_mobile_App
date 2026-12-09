import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/maintenance_task.dart';
import '../models/user_profile.dart';

class UserService {
  UserService({SupabaseClient? client})
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  Future<UserProfile> fetchProfile(String userId) async {
    final row = await _db
        .from('users')
        .select('user_id, name, email, role, created_at')
        .eq('user_id', userId)
        .single();
    return UserProfile.fromMap(row);
  }

  Future<int> countCompletedTasks(String userId) async {
    final rows = await _db
        .from('tasks')
        .select('task_id')
        .eq('assigned_to', userId)
        .eq('status', TaskStatus.completed);
    return rows.length;
  }

  Future<void> signOut() => _db.auth.signOut();
}
