import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/services/supabase_auth_service.dart';
import '../models/maintenance_task.dart';
import '../models/user_profile.dart';

class UserService {
  UserService({SupabaseClient? client})
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  static const _timeout = Duration(seconds: 15);

  Future<Map<String, dynamic>> fetchProfileRow(String userId) {
    return _db
        .from('users')
        .select('user_id, name, email, role, created_at')
        .eq('user_id', userId)
        .single()
        .timeout(_timeout);
  }

  Future<UserProfile> fetchProfile(String userId) async {
    final row = await _db
        .from('users')
        .select('user_id, name, email, role, created_at')
        .eq('user_id', userId)
        .single()
        .timeout(_timeout);
    return UserProfile.fromMap(row);
  }

  Future<int> countCompletedTasks(String userId) async {
    final rows = await _db
        .from('tasks')
        .select('task_id')
        .eq('assigned_to', userId)
        .eq('status', TaskStatus.completed)
        .timeout(_timeout);
    return rows.length;
  }

  Future<void> signOut() => SupabaseAuthService.instance.signOut();
}
