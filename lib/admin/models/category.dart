class ReportCategory {
  const ReportCategory({
    required this.id,
    required this.name,
    this.description,
  });

  final String id;
  final String name;
  final String? description;

  Map<String, Object?> toMap() => {
    'category_id': id,
    'name': name,
    'description': description,
  };

  factory ReportCategory.fromMap(Map<String, Object?> m) => ReportCategory(
    id: m['category_id'] as String,
    name: m['name'] as String,
    description: m['description'] as String?,
  );

  @override
  String toString() => 'ReportCategory{id: $id, name: $name}';
}
