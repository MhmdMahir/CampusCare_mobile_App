class UserProfile {
  const UserProfile({
    required this.userId,
    required this.name,
    required this.email,
    required this.role,
    this.createdAt,
  });

  final String userId;
  final String name;
  final String email;
  final String role;
  final DateTime? createdAt;

  factory UserProfile.fromMap(Map<String, dynamic> row) {
    final created = row['created_at'];
    return UserProfile(
      userId: row['user_id'] as String,
      name: row['name'] as String? ?? '',
      email: row['email'] as String? ?? '',
      role: row['role'] as String? ?? '',
      createdAt:
          created is String ? DateTime.tryParse(created)?.toLocal() : null,
    );
  }

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  String get roleLabel =>
      role.isEmpty ? '' : '${role[0].toUpperCase()}${role.substring(1)}';
}
