import '../models/user_profile.dart';
import '../services/user_service.dart';
import '../utils/errors.dart';
import 'base_view_model.dart';

class ProfileViewModel extends BaseViewModel {
  ProfileViewModel({required this.userId, required UserService userService})
      : _userService = userService;

  final String userId;
  final UserService _userService;

  UserProfile? _profile;
  int? _completedCount;
  bool _isLoading = false;
  String? _error;

  UserProfile? get profile => _profile;
  int? get completedCount => _completedCount;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> load() async {
    if (_isLoading) return;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final (profile, count) = await (
        _userService.fetchProfile(userId),
        _userService.countCompletedTasks(userId),
      ).wait;
      _profile = profile;
      _completedCount = count;
    } catch (error) {
      logError('Profile', error);
      _error = friendlyError(error);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    try {
      await _userService.signOut();
    } catch (error) {
      logError('SignOut', error);
    }
  }
}
