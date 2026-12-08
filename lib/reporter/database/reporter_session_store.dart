import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../services/supabase_reporter_auth.dart';

abstract interface class ReporterSessionStore {
  Future<SupabaseReporterSession?> read();
  Future<void> write(SupabaseReporterSession session);
  Future<void> clear();
}

class SecureReporterSessionStore implements ReporterSessionStore {
  SecureReporterSessionStore(String namespace, this._storage)
    : _key = 'campuscare-$namespace-session';

  final String _key;
  final FlutterSecureStorage _storage;

  @override
  Future<SupabaseReporterSession?> read() async {
    final value = await _storage.read(key: _key);
    if (value == null) return null;
    try {
      return SupabaseReporterSession.fromJson(
        jsonDecode(value) as Map<String, dynamic>,
      );
    } on FormatException {
      await clear();
      return null;
    } on TypeError {
      await clear();
      return null;
    } on ArgumentError {
      await clear();
      return null;
    }
  }

  @override
  Future<void> write(SupabaseReporterSession session) =>
      _storage.write(key: _key, value: jsonEncode(session.toJson()));

  @override
  Future<void> clear() => _storage.delete(key: _key);
}
