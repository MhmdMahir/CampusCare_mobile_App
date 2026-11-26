import '../../shared/models/app_user.dart';
import '../../shared/services/database_service.dart';

abstract interface class UserRepository {
  Future<List<AppUser>> getAll({UserRole? role});
  Future<AppUser?> getByEmail(String email);

  /// Bulk create (CSV import). Returns how many were added; existing emails are skipped.
  Future<int> insertAll(List<AppUser> users);
}

class SqfliteUserRepository implements UserRepository {
  const SqfliteUserRepository();

  DatabaseService get _db => DatabaseService.instance;

  @override
  Future<List<AppUser>> getAll({UserRole? role}) => _db.users(role: role);

  @override
  Future<AppUser?> getByEmail(String email) => _db.userByEmail(email);

  @override
  Future<int> insertAll(List<AppUser> users) => _db.insertUsers(users);
}
