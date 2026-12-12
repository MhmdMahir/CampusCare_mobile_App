import '../../shared/models/app_user.dart';
import '../models/report.dart';
import '../models/task.dart';
import '../repositories/admin_data_entity.dart';

class RecordListViewModel {
  const RecordListViewModel();

  Future<List<Report>> reports() => AdminDataEntity.reports();
  Future<List<Task>> tasks() => AdminDataEntity.tasks();
  Future<List<AppUser>> users() => AdminDataEntity.users();
}
