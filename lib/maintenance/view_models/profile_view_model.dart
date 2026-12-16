import '../models/user_profile.dart';
import '../repositories/maintenance_offline.dart';
import '../services/user_service.dart';
import '../utils/errors.dart';
import 'base_view_model.dart';

class ProfileViewModel extends BaseViewModel {
  ProfileViewModel({
    required this.userId,
    required UserService userService,
    MaintenanceOffline? offline,
  })  : _userService = userService,
        _offline = offline;

  final String userId;
  final UserService _userService;
  final MaintenanceOffline? _offline;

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
      final offline = _offline;
      if (offline == null) {
        await _loadLive();
      } else {
        await _loadCached(offline);
      }
    } catch (error) {
      logError('Profile', error);
      _error = friendlyError(error);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadLive() async {
    final (profile, count) = await (
      _userService.fetchProfile(userId),
      _userService.countCompletedTasks(userId),
    ).wait;
    _profile = profile;
    _completedCount = count;
  }

  Future<void> _loadCached(MaintenanceOffline offline) async {
    await _readCache(offline);
    if (offline.online) {
      await offline.syncNow();
      await _readCache(offline);
    }
    if (_profile == null) {
      _error = offline.online
          ? (offline.status.value.error ?? 'Could not load your profile.')
          : noInternetMessage;
    } else if (!offline.online) {
      _error = 'You\'re repositories. Showing your saved profile.';
    }
  }

  Future<void> _readCache(MaintenanceOffline offline) async {
    final cached = await offline.cachedProfile();
    if (cached == null) return;
    _profile = cached.profile;
    _completedCount = cached.completedCount;
  }

  Future<void> signOut() async {
    try {
      await _userService.signOut();
    } catch (error) {
      logError('SignOut', error);
    }
  }
}
