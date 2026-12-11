import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_user.dart';
import 'supabase_auth_service.dart';

Future<void> setupFcm() async {
  final messaging = FirebaseMessaging.instance;
  await messaging.requestPermission();
  messaging.onTokenRefresh.listen(_saveToken);
  SupabaseAuthService.instance.authStateChanges.listen((state) async {
    if (state.session == null) return;
    final token = await messaging.getToken();
    if (token != null) await _saveToken(token);
  });
}

Future<void> pushNotification({
  UserRole? role,
  List<String>? recipientIds,
  required String title,
  required String body,
}) async {
  try {
    final db = Supabase.instance.client;
    final authIds = <Object>{};
    if (role != null) {
      final rows = await db
          .from('users')
          .select('auth_id')
          .eq('role', role.name);
      authIds.addAll(_authIds(rows));
    }
    if (recipientIds != null && recipientIds.isNotEmpty) {
      final rows = await db
          .from('users')
          .select('auth_id')
          .inFilter('user_id', recipientIds);
      authIds.addAll(_authIds(rows));
    }
    if (authIds.isEmpty) return;
    await db.from('push_notifications').insert([
      for (final id in authIds) {'user_id': id, 'title': title, 'body': body},
    ]);
  } catch (_) {}
}

Iterable<Object> _authIds(List<Map<String, dynamic>> rows) => [
  for (final r in rows)
    if (r['auth_id'] != null) r['auth_id'],
];

Future<void> _saveToken(String token) async {
  final uid = SupabaseAuthService.instance.currentUser?.id;
  if (uid == null) return;
  await Supabase.instance.client
      .from('users')
      .update({'fcm_token': token})
      .eq('auth_id', uid);
}
