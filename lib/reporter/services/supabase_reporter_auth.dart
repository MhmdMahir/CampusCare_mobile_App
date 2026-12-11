import '../models/campus_reports.dart';
import 'reporter_errors.dart';
import 'supabase_api.dart';

class SupabaseReporterSession {
  const SupabaseReporterSession(
    this.reporter,
    this.accessToken,
    this.refreshToken,
    this.expiresAt,
  );

  final Reporter reporter;
  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;

  factory SupabaseReporterSession.fromJson(Map<String, dynamic> json) =>
      SupabaseReporterSession(
        (
          id: json['id'] as String,
          email: json['email'] as String,
          role: ReporterRole.values.byName(json['role'] as String),
          name: json['name'] as String?,
        ),
        json['access_token'] as String,
        json['refresh_token'] as String,
        DateTime.parse(json['expires_at'] as String),
      );

  Map<String, Object> toJson() => {
    'id': reporter.id,
    'email': reporter.email,
    'role': reporter.role.name,
    'name': ?reporter.name,
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'expires_at': expiresAt.toUtc().toIso8601String(),
  };
}

class SupabaseReporterAuth {
  SupabaseReporterAuth(
    this._api, {
    required this.normalized,
    this.directTables = false,
  });
  final bool directTables;
  final bool normalized;
  final SupabaseApi _api;

  Future<SupabaseReporterSession> signIn(String email, String password) async {
    final json = await _token('password', {
      'email': email,
      'password': password,
    }, 'Sign-in failed. Check your campus email and password.');
    final user = json['user'] as Map;
    final reporter = await _reporter(
      user['id'] as String,
      user['email'] as String? ?? email,
      json['access_token'] as String,
    );
    return _session(json, reporter);
  }

  Future<SupabaseReporterSession> refresh(
    SupabaseReporterSession current,
  ) async {
    if (current.refreshToken.isEmpty) throw const ReporterSessionExpired();
    try {
      final json = await _token('refresh_token', {
        'refresh_token': current.refreshToken,
      }, 'Could not renew the session. Try again.');
      if ((json['user'] as Map)['id'] != current.reporter.id) {
        throw const ReporterSessionExpired();
      }
      return _session(json, current.reporter);
    } on ReporterApiException catch (error) {
      if ([400, 401, 403].contains(error.status)) {
        throw const ReporterSessionExpired();
      }
      rethrow;
    }
  }

  Future<void> checkProfile(SupabaseReporterSession session) async {
    await _reporter(
      session.reporter.id,
      session.reporter.email,
      session.accessToken,
    );
  }

  Future<Map<String, dynamic>> directProfile(String id, String token) async {
    final rows =
        await _api.request(
              '/rest/v1/users',
              token: token,
              query: {
                'select': 'user_id,role,is_active,name',
                'auth_id': 'eq.$id',
              },
              fallback:
                  'Could not read your CampusCare profile from the users table.',
            )
            as List;
    if (rows.length != 1) throw const ReporterAccessRevoked();
    final row = rows.single as Map<String, dynamic>;
    if (row['is_active'] != true ||
        !['student', 'staff'].contains(row['role']) ||
        row['user_id'] == null) {
      throw const ReporterAccessRevoked();
    }
    return row;
  }

  Future<Reporter> _reporter(String id, String email, String token) async {
    if (directTables) {
      final profile = await directProfile(id, token);
      return (
        id: id,
        email: email,
        role: ReporterRole.values.byName(profile['role'] as String),
        name: profile['name'] as String?,
      );
    }
    final profiles =
        await _api.request(
              normalized
                  ? '/rest/v1/rpc/cc_reporter_profile'
                  : '/rest/v1/reporter_profiles',
              token: token,
              query: normalized ? null : {'select': 'role', 'id': 'eq.$id'},
            )
            as List;
    if (profiles.isEmpty) {
      throw const ReporterAccessRevoked();
    }
    return (
      id: id,
      email: email,
      role: ReporterRole.values.byName(profiles.single['role'] as String),
      name: profiles.single['name'] as String?,
    );
  }

  Future<Map<String, dynamic>> _token(
    String grant,
    Map<String, String> body,
    String fallback,
  ) async =>
      await _api.request(
            '/auth/v1/token',
            query: {'grant_type': grant},
            body: body,
            fallback: fallback,
          )
          as Map<String, dynamic>;

  SupabaseReporterSession _session(
    Map<String, dynamic> json,
    Reporter reporter,
  ) => SupabaseReporterSession(
    reporter,
    json['access_token'] as String,
    json['refresh_token'] as String? ?? '',
    json['expires_at'] is int
        ? DateTime.fromMillisecondsSinceEpoch(
            (json['expires_at'] as int) * 1000,
            isUtc: true,
          )
        : DateTime.now().toUtc().add(
            Duration(seconds: json['expires_in'] as int? ?? 3600),
          ),
  );

  Future<void> register(String email, String password) async {
    await _api.request(
      '/auth/v1/signup',
      body: {'email': email, 'password': password},
      fallback:
          'Could not register. Check your email and password requirements and try again.',
    );
  }

  Future<void> signOut(SupabaseReporterSession session) async {
    await _api.request(
      '/auth/v1/logout',
      method: 'POST',
      token: session.accessToken,
      query: {'scope': 'local'},
    );
  }

  Future<void> requestPasswordReset(String email) async {
    await _api.request('/auth/v1/recover', body: {'email': email});
  }

  Future<void> resetPassword(String email, String code, String password) async {
    final result =
        await _api.request(
              '/auth/v1/verify',
              body: {'email': email, 'token': code, 'type': 'recovery'},
              fallback:
                  'That code was invalid or has expired. Request a new code.',
            )
            as Map;
    await _api.request(
      '/auth/v1/user',
      method: 'PUT',
      token: result['access_token'] as String,
      body: {'password': password},
      fallback:
          'Could not change the password. Check the password requirements and request a new code.',
    );
  }
}
