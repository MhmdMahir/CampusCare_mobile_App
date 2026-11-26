import 'package:supabase_flutter/supabase_flutter.dart';

/// Email + password sign-in through Supabase Auth.
///
/// Keys come from --dart-define so they stay out of git:
///   flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///               --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
class SupabaseAuthService {
  SupabaseAuthService._();
  static final instance = SupabaseAuthService._();

  static const _url = String.fromEnvironment('SUPABASE_URL');
  static const _key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// False when the app was started without the keys (e.g. tests, offline dev).
  static bool get isConfigured => _url.isNotEmpty && _key.isNotEmpty;

  /// Call once in main() before runApp. Restores a saved session if there is one.
  static Future<void> init() async {
    if (!isConfigured) return;
    await Supabase.initialize(url: _url, publishableKey: _key);
  }

  GoTrueClient get _auth => Supabase.instance.client.auth;

  /// The signed-in user, or null.
  User? get currentUser => isConfigured ? _auth.currentUser : null;

  bool get isSignedIn => currentUser != null;

  /// Fires on sign in, sign out, token refresh, password recovery.
  Stream<AuthState> get authStateChanges => _auth.onAuthStateChange;

  /// Throws [AuthException] with a readable message on wrong credentials.
  Future<User> signIn({required String email, required String password}) async {
    final res = await _auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    return res.user!;
  }

  Future<void> signOut() => _auth.signOut();

  /// Emails a reset link ("Forgot password?").
  Future<void> sendPasswordReset(String email) =>
      _auth.resetPasswordForEmail(email.trim());
}
