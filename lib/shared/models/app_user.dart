import 'model_utils.dart';

enum UserRole {
  student('Student'),
  staff('Staff'),
  maintenance('Maintenance'),
  admin('Admin');

  const UserRole(this.label);
  final String label;
}

class AppUser {
  const AppUser({
    required this.userId,
    this.authId,
    required this.name,
    required this.email,
    required this.role,
    this.fcmToken,
    this.isActive = true,
    this.createdAt,
  });

  final String userId;
  final String? authId;
  final String name;
  final String email;
  final UserRole role;
  final String? fcmToken;
  final bool isActive;
  final DateTime? createdAt;

  Map<String, Object?> toMap() => {
    'user_id': userId,
    'auth_id': authId,
    'name': name,
    'email': email,
    'role': role.name,
    'fcm_token': fcmToken,
    'is_active': isActive ? 1 : 0,
    if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
  };

  factory AppUser.fromMap(Map<String, Object?> m) => AppUser(
    userId: m['user_id'] as String,
    authId: m['auth_id'] as String?,
    name: m['name'] as String,
    email: m['email'] as String,
    role: UserRole.values.byName(m['role'] as String),
    fcmToken: m['fcm_token'] as String?,
    isActive: dbBool(m['is_active']),
    createdAt: dbDate(m['created_at']),
  );

  @override
  String toString() =>
      'AppUser{userId: $userId, name: $name, role: ${role.name}}';
}
