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
  }) : _userRepository = userRepository ?? BackendUserProfileDataRepository(),
       _familyRepository = familyRepository ?? BackendFamilyDataRepository(),
       _pregnancyRepository =
           pregnancyRepository ?? BackendPregnancyDataRepository(),
       _sharingRepository = sharingRepository ?? BackendSharingDataRepository();

  static final FamilyContextStore shared = _createShared();

  static FamilyContextStore _createShared() {
    final store = FamilyContextStore();
    AccountSessionCleanup.register(store, store.reset);
    return store;
  }

  final UserProfileDataRepository _userRepository;
  final FamilyDataRepository _familyRepository;
  final PregnancyDataRepository _pregnancyRepository;
  final SharingDataRepository _sharingRepository;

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
        _hasLoaded = true;
        return;
      }

      final family = await _familyRepository.fetchFamily(familyId);
      if (requestGeneration != _accountGeneration) return;
      _family = family;
      final permissions = await _sharingRepository.fetchSharing(familyId);
      if (requestGeneration != _accountGeneration) return;
      _sharingPermissions = permissions;

      try {
        final pregnancy = await _pregnancyRepository.fetchPregnancy(familyId);
        if (requestGeneration != _accountGeneration) return;
        _pregnancyProfile = pregnancy;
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
