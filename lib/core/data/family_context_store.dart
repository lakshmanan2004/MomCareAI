import 'care_sync.dart';
import '../../features/mom/health/appointment_repository.dart';
import '../../features/mom/health/health_tracking_store.dart';

import 'package:flutter/foundation.dart';

import '../security/account_session_cleanup.dart';

import '../network/authenticated_api_client.dart';
import 'backend_models.dart';
import 'backend_repositories.dart';

/// Shared state layer for authenticated user profile, family, pregnancy, and
/// sharing permissions. Deduplicates concurrent loads and handles Dad 403
/// sharing restrictions and missing family_id gracefully.
class FamilyContextStore extends ChangeNotifier {
  FamilyContextStore({
    UserProfileDataRepository? userRepository,
    FamilyDataRepository? familyRepository,
    PregnancyDataRepository? pregnancyRepository,
    SharingDataRepository? sharingRepository,
    this.dashboardApi,
  }) : _userRepository = userRepository ?? BackendUserProfileDataRepository(),
       _familyRepository = familyRepository ?? BackendFamilyDataRepository(),
       _pregnancyRepository =
           pregnancyRepository ?? BackendPregnancyDataRepository(),
       _sharingRepository = sharingRepository ?? BackendSharingDataRepository();

  static final FamilyContextStore shared = _createShared();

  static FamilyContextStore _createShared() {
    final store = FamilyContextStore(dashboardApi: AuthenticatedApiClient());
    AccountSessionCleanup.register(store, store.reset);
    return store;
  }

  final UserProfileDataRepository _userRepository;
  final FamilyDataRepository _familyRepository;
  final PregnancyDataRepository _pregnancyRepository;
  final SharingDataRepository _sharingRepository;

  final AuthenticatedApiClient? dashboardApi;
  List<Map<String, dynamic>> _tasks = const [];
  List<Map<String, dynamic>> get tasks => _tasks;

  static String todayKey([DateTime? now]) {
    final d = now ?? DateTime.now();
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }

  static bool isTaskDaily(Map<String, dynamic> task) => task['type'] == 'daily';

  static bool isTaskCancelled(Map<String, dynamic> task) =>
      task['status']?.toString().toUpperCase() == 'CANCELLED';

  List<Map<String, dynamic>> get activeTasks =>
      _tasks.where((t) => !isTaskCancelled(t)).toList(growable: false);

  static bool isTaskCompletedForDay(
    Map<String, dynamic> task, [
    DateTime? now,
  ]) {
    if (isTaskCancelled(task)) return false;
    if (isTaskDaily(task)) {
      final raw = task['completed_dates'];
      if (raw is List) {
        return raw.contains(todayKey(now));
      }
      return task['completed'] == true;
    }
    return task['status']?.toString().toUpperCase() == 'COMPLETED' ||
        task['completed'] == true;
  }

  static bool isTaskOverdue(Map<String, dynamic> task, [DateTime? now]) {
    if (isTaskDaily(task) ||
        isTaskCancelled(task) ||
        isTaskCompletedForDay(task, now)) {
      return false;
    }
    final due = task['due_date'];
    if (due is! String || due.trim().isEmpty) return false;
    return due.trim().compareTo(todayKey(now)) < 0;
  }
  List<Map<String, dynamic>> _notifications = const [];
  List<Map<String, dynamic>> get notifications => _notifications;
  List<Map<String, dynamic>> _reminders = const [];
  List<Map<String, dynamic>> get reminders => _reminders;
  Map<String, dynamic> _preferences = const {};
  Map<String, dynamic> get notificationPreferences => _preferences;
  AppointmentItem? _sharedVisit;
  AppointmentItem? get sharedVisit => _sharedVisit;
  List<AppointmentItem> _sharedVisits = const [];
  List<AppointmentItem> get sharedVisits => _sharedVisits;
  List<Map<String, dynamic>> _recentVitals = const [];
  List<Map<String, dynamic>> get recentVitals => _recentVitals;

  Future<void> _loadSummary(UserProfileModel profile, int generation) async {
    final appointments = AppointmentRepository.shared;
    final health = LocalHealthTrackingStore.instance;
    final revision = appointments.startRead();
    final healthGeneration = health.accountGeneration;
    final data = await dashboardApi!.getJson(
      '/users/${profile.role}/dashboard',
      queryParameters: {
        'utc_offset': DateTime.now().timeZoneOffset.inMinutes.toString(),
      },
    );
    _checkAccount(generation);
    if (data['uid'] != profile.uid || data['role'] != profile.role) {
      throw StateError('Account changed');
    }
    _tasks = (data['tasks'] as List).cast<Map<String, dynamic>>();
    _notifications = (data['notifications'] as List)
        .cast<Map<String, dynamic>>();
    _reminders = (data['reminders'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    _preferences = data['preferences'] as Map<String, dynamic>;
    final mom = profile.role == 'mom';
    final pregnancy = data['pregnancy'];
    _isPregnancySharedWithDad =
        mom || _sharingPermissions?.pregnancyProfile == true;
    _pregnancyProfile = !_isPregnancySharedWithDad || pregnancy == null
        ? null
        : PregnancyProfileModel.fromJson(pregnancy as Map<String, dynamic>);
    _recentVitals = mom
        ? (data['latest_vitals'] as List).cast<Map<String, dynamic>>()
        : const [];
    if (mom) {
      await CareSync.instance.load(
        profile.uid,
        profile.actualDeliveryDate,
        _pregnancyProfile?.expectedDueDate,
      );
      _checkAccount(generation);
      appointments.apply(
        revision,
        healthGeneration,
        data['appointments'] as List,
      );
    } else if (_sharingPermissions?.appointments == true) {
      final now = DateTime.now();
      final rawList = (data['appointments'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AppointmentItem.fromJson)
          .where(
            (a) =>
                a.status == AppointmentStatus.upcoming &&
                !a.dateTime.isBefore(now),
          )
          .toList()
        ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
      _sharedVisits = rawList;
      _sharedVisit = data['next_appointment'] != null
          ? AppointmentItem.fromJson(
              data['next_appointment'] as Map<String, dynamic>,
            )
          : (rawList.isNotEmpty ? rawList.first : null);
    }
  }

  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _errorMessage;
  UserProfileModel? _userProfile;
  FamilyModel? _family;
  PregnancyProfileModel? _pregnancyProfile;
  SharingPermissionsModel? _sharingPermissions;
  bool _isPregnancySharedWithDad = true;
  Future<void>? _inFlightLoad;
  int _accountGeneration = 0;

  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;
  UserProfileModel? get userProfile => _userProfile;
  FamilyModel? get family => _family;
  PregnancyProfileModel? get pregnancyProfile => _pregnancyProfile;
  SharingPermissionsModel? get sharingPermissions => _sharingPermissions;
  bool get isPregnancySharedWithDad => _isPregnancySharedWithDad;
  bool get hasFamily =>
      _userProfile?.familyId != null && _userProfile!.familyId!.isNotEmpty;

  Future<void> confirmDelivery(DateTime day) async {
    final generation = _accountGeneration;
    final profile = _userProfile;
    if (profile?.role != 'mom') throw StateError('Mom account required');
    await AuthenticatedApiClient().postJson(
      '/users/delivery?utc_offset=${DateTime.now().timeZoneOffset.inMinutes}',
      body: {
        'actual_delivery_date': day.toIso8601String().split('T').first,
        'confirmed': true,
      },
    );
    _checkAccount(generation);
    reset();
    await loadAll(forceRefresh: true);
    if (_userProfile?.uid != profile!.uid ||
        _userProfile?.actualDeliveryDate == null) {
      throw StateError('Please refresh your profile.');
    }
  }

  Future<void> clearDelivery() async {
    final generation = _accountGeneration;
    final profile = _userProfile;
    if (profile?.role != 'mom') throw StateError('Mom account required');
    await AuthenticatedApiClient().deleteJson('/users/delivery');
    _checkAccount(generation);
    reset();
    await loadAll(forceRefresh: true);
    if (_userProfile?.uid != profile!.uid) {
      throw StateError('Please refresh your profile.');
    }
  }

  Future<void> loadAll({bool forceRefresh = false}) {
    if (_inFlightLoad != null) {
      return _inFlightLoad!;
    }
    if (_hasLoaded && !forceRefresh) {
      return Future<void>.value();
    }
    final requestGeneration = _accountGeneration;
    _inFlightLoad = _performLoad(requestGeneration).whenComplete(() {
      if (requestGeneration == _accountGeneration) _inFlightLoad = null;
    });
    return _inFlightLoad!;
  }

  Future<void> _performLoad(int requestGeneration) async {
    _sharedVisit = null;
    _sharedVisits = const [];
    _tasks = const [];
    _notifications = const [];
    _reminders = const [];
    _preferences = const {};
    _recentVitals = const [];
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final profile = await _userRepository.fetchProfile();
      if (requestGeneration != _accountGeneration) return;
      _userProfile = profile;

      final familyId = profile?.familyId;
      if (familyId == null || familyId.trim().isEmpty) {
        _family = null;
        _pregnancyProfile = null;
        _sharingPermissions = null;
        _isPregnancySharedWithDad = profile?.role != 'dad';
        if (dashboardApi != null && profile != null) {
          await _loadSummary(profile, requestGeneration);
          if (requestGeneration != _accountGeneration) return;
        }
        _hasLoaded = true;
        return;
      }

      final family = await _familyRepository.fetchFamily(familyId);
      if (requestGeneration != _accountGeneration) return;
      _family = family;
      final permissions = await _sharingRepository.fetchSharing(familyId);
      if (requestGeneration != _accountGeneration) return;
      _sharingPermissions = permissions;
      if (dashboardApi != null && profile != null) {
        if (profile.role == 'dad' && !permissions.healthRecords) {
          notifyListeners();
        }
        await _loadSummary(profile, requestGeneration);
        if (requestGeneration != _accountGeneration) return;
        _hasLoaded = true;
        return;
      }

      try {
        final pregnancy = await _pregnancyRepository.fetchPregnancy(familyId);
        if (requestGeneration != _accountGeneration) return;
        _pregnancyProfile = pregnancy?.actualDeliveryDate == null
            ? pregnancy
            : null;
        _isPregnancySharedWithDad = true;
      } on BackendApiException catch (e) {
        if (requestGeneration != _accountGeneration) return;
        if (e.kind == BackendApiErrorKind.forbidden) {
          _pregnancyProfile = null;
          _isPregnancySharedWithDad = false;
        } else {
          rethrow;
        }
      }

      _hasLoaded = true;
    } on BackendApiException catch (e) {
      if (requestGeneration != _accountGeneration) return;
      if (_userProfile?.role == 'dad') {
        _pregnancyProfile = null;
        _sharingPermissions = null;
        _family = null;
        _isPregnancySharedWithDad = false;
      }
      _errorMessage = e.message;
    } catch (_) {
      if (requestGeneration != _accountGeneration) return;
      if (_userProfile?.role == 'dad') {
        _pregnancyProfile = null;
        _sharingPermissions = null;
        _family = null;
        _isPregnancySharedWithDad = false;
      }
      _errorMessage = 'Unable to load profile data right now.';
    } finally {
      if (requestGeneration == _accountGeneration) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<UserProfileModel> updateUserProfile(
    UserProfileUpdateRequest request,
  ) async {
    final generation = _accountGeneration;
    final updated = await _userRepository.updateProfile(request);
    _checkAccount(generation);
    _userProfile = updated;
    notifyListeners();
    return updated;
  }

  Future<PregnancyProfileModel> updatePregnancy(
    String familyId,
    PregnancyUpdateRequest request,
  ) async {
    final generation = _accountGeneration;
    final updated = await _pregnancyRepository.updatePregnancy(
      familyId,
      request,
    );
    _checkAccount(generation);
    _pregnancyProfile = updated;
    notifyListeners();
    return updated;
  }

  void _checkAccount(int generation) {
    if (generation != _accountGeneration) {
      throw const BackendApiException(
        kind: BackendApiErrorKind.unauthorized,
        message: 'Please sign in again.',
      );
    }
  }

  Future<PregnancyProfileModel> savePregnancyFromSetup(
    PregnancyCreateRequest request, {
    String? partnerEmail,
  }) async {
    final generation = _accountGeneration;
    var profile = _userProfile ?? await _userRepository.fetchProfile();
    _checkAccount(generation);
    _userProfile = profile;

    var familyId = profile?.familyId;
    if (familyId == null || familyId.trim().isEmpty) {
      final email = partnerEmail?.trim() ?? '';
      final createdFamily = await _familyRepository.createFamily(
        partnerEmail: email,
      );
      _checkAccount(generation);
      _family = createdFamily;
      familyId = createdFamily.familyId;
      profile =
          await _userRepository.fetchProfile() ??
          profile?.copyWith(familyId: familyId);
      _checkAccount(generation);
      _userProfile = profile;
    }

    final existing = await _pregnancyRepository.fetchPregnancy(familyId);
    _checkAccount(generation);
    final saved = existing == null
        ? await _pregnancyRepository.createPregnancy(familyId, request)
        : await _pregnancyRepository.updatePregnancy(
            familyId,
            PregnancyUpdateRequest(
              localExtras: request.localExtras,
              lastMenstrualPeriod: request.lastMenstrualPeriod,
              expectedDueDate: request.expectedDueDate,
              babyNickname: request.babyNickname,
            ),
          );

    _checkAccount(generation);
    _pregnancyProfile = saved;
    _hasLoaded = true;
    notifyListeners();
    return saved;
  }

  Future<SharingPermissionsModel> updateSharing(
    String familyId,
    SharingPermissionsModel permissions,
  ) async {
    final generation = _accountGeneration;
    final updated = await _sharingRepository.updateSharing(
      familyId,
      permissions,
    );
    _checkAccount(generation);
    _sharingPermissions = updated;
    notifyListeners();
    return updated;
  }

  void reset() {
    _accountGeneration++;
    _sharedVisit = null;
    _sharedVisits = const [];
    _tasks = const [];
    _notifications = const [];
    _reminders = const [];
    _preferences = const {};
    _recentVitals = const [];
    _isLoading = false;
    _hasLoaded = false;
    _errorMessage = null;
    _userProfile = null;
    _family = null;
    _pregnancyProfile = null;
    _sharingPermissions = null;
    _isPregnancySharedWithDad = true;
    _inFlightLoad = null;
    notifyListeners();
  }
}
