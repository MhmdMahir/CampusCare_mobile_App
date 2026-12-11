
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
    this.createdAt,
  });

  final String userId;
  final String? authId;
  final String name;
  final String email;
  final UserRole role;
  final String? fcmToken;
  final DateTime? createdAt;

  Map<String, Object?> toMap() => {
    'user_id': userId,
    'auth_id': authId,
    'name': name,
    'email': email,
    'role': role.name,
    'fcm_token': fcmToken,
    if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
  };

  factory AppUser.fromMap(Map<String, Object?> m) => AppUser(
    userId: m['user_id'] as String,
    authId: m['auth_id'] as String?,
    name: m['name'] as String,
    email: m['email'] as String,
    role: UserRole.values.byName(m['role'] as String),
    fcmToken: m['fcm_token'] as String?,
    createdAt: DateTime.tryParse('${m['created_at']}')?.toLocal(),
  );

  @override
  String toString() =>
      'AppUser{userId: $userId, name: $name, role: ${role.name}}';
}
