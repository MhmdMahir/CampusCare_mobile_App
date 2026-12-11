import 'package:supabase_flutter/supabase_flutter.dart';

/// Email + password sign-in through Supabase Auth.
class SupabaseAuthService {
  SupabaseAuthService._();
  static final instance = SupabaseAuthService._();

  // Paste from Supabase dashboard → Project Settings → API keys.
  // Publishable key only: it ships inside the app anyway, and RLS protects
  // the data. NEVER put the secret (sb_secret_ / service_role) key here.
  static const url = 'https://gxuddxxqlkqkujnatpqi.supabase.co';
  static const publishableKey = 'sb_publishable_4Y0ysiNXHCqLlHxnEfWZiA_zwm7pWgs';

  static bool _ready = false;

  /// True once init() connected. False in tests (main() never runs there)
  /// or while the keys above are empty.
  static bool get isConfigured => _ready;

  /// Call once in main() before runApp. Restores a saved session if there is one.
  static Future<void> init() async {
    if (url.isEmpty || publishableKey.isEmpty) return;
    await Supabase.initialize(url: url, publishableKey: publishableKey);
    _ready = true;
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

  Future<void> signOut() async {
    final uid = currentUser?.id;
    if (uid != null) {
      try {
        await Supabase.instance.client
            .from('users')
            .update({'fcm_token': null})
            .eq('auth_id', uid);
      } catch (_) {}
    }
    await _auth.signOut();
  }

  /// Emails a reset link ("Forgot password?").
  Future<void> sendPasswordReset(String email) =>
      _auth.resetPasswordForEmail(email.trim());
}
