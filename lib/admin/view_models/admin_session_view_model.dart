import '../../shared/services/supabase_auth_service.dart';
import '../../shared/models/app_user.dart';
import '../repositories/admin_data_entity.dart';
import '../repositories/admin_session.dart';

class AdminSessionViewModel {
  Future<void> start() async {
    final email = SupabaseAuthService.instance.currentUser!.email!;
    final me = await AdminDataEntity.userByEmail(email);
    await AdminSession.start(me!.userId);
  }

  Future<AppUser?> currentUser() {
    final email = SupabaseAuthService.instance.currentUser?.email;
    return email == null ? Future.value() : AdminDataEntity.userByEmail(email);
  }

  Future<void> signOut() => SupabaseAuthService.instance.signOut();

  Future<void> stop() => AdminSession.stop();
}
