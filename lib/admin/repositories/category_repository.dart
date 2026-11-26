import '../../shared/models/category.dart';
import '../../shared/services/database_service.dart';

abstract interface class CategoryRepository {
  Future<List<ReportCategory>> getAll();
  Future<void> insert(ReportCategory category);
  Future<void> update(ReportCategory category);
  Future<void> delete(int id);
}

class SqfliteCategoryRepository implements CategoryRepository {
  const SqfliteCategoryRepository();

  DatabaseService get _db => DatabaseService.instance;

  @override
  Future<List<ReportCategory>> getAll() => _db.categories();

  @override
  Future<void> insert(ReportCategory category) => _db.insertCategory(category);

  @override
  Future<void> update(ReportCategory category) => _db.updateCategory(category);

  @override
  Future<void> delete(int id) => _db.deleteCategory(id);
}
