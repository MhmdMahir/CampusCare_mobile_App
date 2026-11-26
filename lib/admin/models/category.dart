class ReportCategory {
  const ReportCategory({
    this.id,
    required this.name,
    required this.description,
  });

  final int? id; // null until saved
  final String name;
  final String description;

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'description': description,
  };

  factory ReportCategory.fromMap(Map<String, Object?> m) => ReportCategory(
    id: m['id'] as int?,
    name: m['name'] as String,
    description: m['description'] as String,
  );

  @override
  String toString() => 'ReportCategory{id: $id, name: $name}';
}
