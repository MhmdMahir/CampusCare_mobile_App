enum UserRole {
  student('Student'),
  staff('Staff'),
  maintenance('Maintenance'),
  admin('Admin');

  const UserRole(this.label);
  final String label;
}

/// Named AppUser to avoid clashing with auth packages' `User` later.
class AppUser {
  const AppUser({
    this.id,
    required this.name,
    required this.email,
    required this.role,
    this.campusId,
    this.faculty,
    this.department,
    this.joinedAt,
  });

  final int? id; // null until saved
  final String name;
  final String email;
  final UserRole role;
  final String? campusId; // student ID or staff ID
  final String? faculty; // students
  final String? department; // staff, maintenance, admin
  final DateTime? joinedAt;

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'email': email,
    'role': role.name,
    'campus_id': campusId,
    'faculty': faculty,
    'department': department,
    'joined_at': joinedAt?.toIso8601String(),
  };

  factory AppUser.fromMap(Map<String, Object?> m) => AppUser(
    id: m['id'] as int?,
    name: m['name'] as String,
    email: m['email'] as String,
    role: UserRole.values.byName(m['role'] as String),
    campusId: m['campus_id'] as String?,
    faculty: m['faculty'] as String?,
    department: m['department'] as String?,
    joinedAt: m['joined_at'] == null
        ? null
        : DateTime.parse(m['joined_at'] as String),
  );

  @override
  String toString() => 'AppUser{id: $id, name: $name, role: ${role.name}}';
}
