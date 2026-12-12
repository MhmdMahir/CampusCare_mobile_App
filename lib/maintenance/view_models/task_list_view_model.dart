import '../models/maintenance_task.dart';
import '../models/task_filter.dart';
import '../services/task_service.dart';
import '../utils/errors.dart';
import 'base_view_model.dart';
import 'task_feed_view_model.dart';

class TaskListViewModel extends BaseViewModel {
  TaskListViewModel({required this.feed, required TaskService taskService})
      : _taskService = taskService;

  final TaskFeedViewModel feed;
  final TaskService _taskService;

  TaskTab _tab = TaskTab.available;
  String _query = '';
  String? _category;
  MyTaskFilter _myFilter = MyTaskFilter.all;
  List<String>? _categoryNames;
  bool _loadingCategories = false;

  String get userId => feed.userId;
  TaskTab get tab => _tab;
  String get query => _query;
  String? get category => _category;
  MyTaskFilter get myFilter => _myFilter;

  void setTab(TaskTab tab) {
    if (_tab == tab) return;
    _tab = tab;
    notifyListeners();
  }

  void setQuery(String query) {
    if (_query == query) return;
    _query = query;
    notifyListeners();
  }

  void setCategory(String? category) {
    if (_category == category) return;
    _category = category;
    notifyListeners();
  }

  void setMyFilter(MyTaskFilter filter) {
    if (_myFilter == filter) return;
    _myFilter = filter;
    notifyListeners();
  }

  Future<void> loadCategories() async {
    if (_categoryNames != null || _loadingCategories) return;
    _loadingCategories = true;
    try {
      _categoryNames = await _taskService.fetchCategoryNames();
    } catch (error) {
      logError('Categories', error);
    } finally {
      _loadingCategories = false;
      notifyListeners();
    }
  }

  List<String> get categoryNames =>
      _categoryNames ??
      (feed.tasks
          .map((t) => t.categoryName)
          .where((name) => name.isNotEmpty)
          .toSet()
          .toList()
        ..sort());

  int get availableCount => feed.tasks.where((t) => t.isAvailable).length;

  int get activeMineCount => feed.tasks
      .where((t) => t.assignedTo == userId && t.status != TaskStatus.completed)
      .length;

  List<MaintenanceTask> get visibleTasks => _tab == TaskTab.available
      ? TaskFilters.available(feed.tasks, query: _query, category: _category)
      : TaskFilters.mine(
          feed.tasks,
          userId: userId,
          query: _query,
          filter: _myFilter,
        );

  bool get hasFilter =>
      _query.trim().isNotEmpty ||
      (_tab == TaskTab.available
          ? _category != null
          : _myFilter != MyTaskFilter.all);
}
