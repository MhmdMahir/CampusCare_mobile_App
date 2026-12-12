import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseAuthService {
  SupabaseAuthService._();
  static final instance = SupabaseAuthService._();

  static const url = 'https://gxuddxxqlkqkujnatpqi.supabase.co';
  static const publishableKey = 'sb_publishable_4Y0ysiNXHCqLlHxnEfWZiA_zwm7pWgs';

  static bool _ready = false;

  static bool get isConfigured => _ready;

  static Future<void> init() async {
    if (url.isEmpty || publishableKey.isEmpty) return;
    await Supabase.initialize(url: url, publishableKey: publishableKey);
    _ready = true;
  }

  GoTrueClient get _auth => Supabase.instance.client.auth;

  User? get currentUser => isConfigured ? _auth.currentUser : null;

  bool get isSignedIn => currentUser != null;

  Stream<AuthState> get authStateChanges => _auth.onAuthStateChange;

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

  Future<void> sendPasswordReset(String email) =>
      _auth.resetPasswordForEmail(email.trim());
}
