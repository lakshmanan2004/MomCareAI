import 'pregnancy_calculations.dart';
import '../network/authenticated_api_client.dart';
import 'backend_models.dart';

abstract class UserProfileDataRepository {
  Future<UserProfileModel?> fetchProfile();
  Future<UserProfileModel> createProfile(UserProfileCreateRequest request);
  Future<UserProfileModel> updateProfile(UserProfileUpdateRequest request);
}

class BackendUserProfileDataRepository implements UserProfileDataRepository {
  BackendUserProfileDataRepository({AuthenticatedApiClient? apiClient})
      : _apiClient = apiClient ?? AuthenticatedApiClient();

  final AuthenticatedApiClient _apiClient;

  @override
  Future<UserProfileModel?> fetchProfile() async {
    try {
      final response = await _apiClient.getJson('/users/profile');
      return UserProfileModel.fromJson(response);
    } on BackendApiException catch (e) {
      if (e.kind == BackendApiErrorKind.notFound) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<UserProfileModel> createProfile(
    UserProfileCreateRequest request,
  ) async {
    final response = await _apiClient.postJson(
      '/users/profile',
      body: request.toJson(),
    );
    return UserProfileModel.fromJson(response);
  }

  @override
  Future<UserProfileModel> updateProfile(
    UserProfileUpdateRequest request,
  ) async {
    final response = await _apiClient.patchJson(
      '/users/profile',
      body: request.toJson(),
    );
    return UserProfileModel.fromJson(response);
  }
}

class InMemoryUserProfileDataRepository implements UserProfileDataRepository {
  InMemoryUserProfileDataRepository({UserProfileModel? initialProfile})
      : _profile = initialProfile;

  UserProfileModel? _profile;

  @override
  Future<UserProfileModel?> fetchProfile() async => _profile;

  @override
  Future<UserProfileModel> createProfile(
    UserProfileCreateRequest request,
  ) async {
    final now = DateTime.now().toUtc();
    _profile = UserProfileModel(
      uid: 'local_user',
      email: 'user@example.com',
      displayName: request.displayName.trim(),
      role: request.role,
      createdAt: now,
      updatedAt: now,
      dateOfBirth: request.dateOfBirth,
      phoneNumber: request.phoneNumber,
      profilePhotoUrl: request.profilePhotoUrl,
      preferredLanguage: request.preferredLanguage,
      timezone: request.timezone,
      addressLine: request.addressLine,
      city: request.city,
      state: request.state,
      postalCode: request.postalCode,
      country: request.country,
      contactName: request.contactName,
      relationship: request.relationship,
      contactPhone: request.contactPhone,
    );
    return _profile!;
  }

  @override
  Future<UserProfileModel> updateProfile(
    UserProfileUpdateRequest request,
  ) async {
    final current = _profile;
    if (current == null) {
      throw const BackendApiException(
        kind: BackendApiErrorKind.notFound,
        message: 'User profile not found.',
        statusCode: 404,
      );
    }
    _profile = current.copyWith(
      displayName: request.displayName,
      dateOfBirth: request.dateOfBirth,
      phoneNumber: request.phoneNumber,
      profilePhotoUrl: request.profilePhotoUrl,
      preferredLanguage: request.preferredLanguage,
      timezone: request.timezone,
      addressLine: request.addressLine,
      city: request.city,
      state: request.state,
      postalCode: request.postalCode,
      country: request.country,
      contactName: request.contactName,
      relationship: request.relationship,
      contactPhone: request.contactPhone,
      updatedAt: DateTime.now().toUtc(),
    );
    return _profile!;
  }
}

abstract class FamilyDataRepository {
  Future<FamilyModel> createFamily({required String partnerEmail});
  Future<FamilyModel?> fetchFamily(String familyId);
}

class BackendFamilyDataRepository implements FamilyDataRepository {
  BackendFamilyDataRepository({AuthenticatedApiClient? apiClient})
      : _apiClient = apiClient ?? AuthenticatedApiClient();

  final AuthenticatedApiClient _apiClient;

  @override
  Future<FamilyModel> createFamily({required String partnerEmail}) async {
    final response = await _apiClient.postJson(
      '/families/',
      body: {if (partnerEmail.trim().isNotEmpty) 'partner_email': partnerEmail.trim()},
    );
    final familyJson = response['family'] is Map<String, dynamic>
        ? response['family'] as Map<String, dynamic>
        : response;
    return FamilyModel.fromJson(familyJson);
  }

  @override
  Future<FamilyModel?> fetchFamily(String familyId) async {
    if (familyId.trim().isEmpty) return null;
    try {
      final response = await _apiClient.getJson('/families/${familyId.trim()}');
      return FamilyModel.fromJson(response);
    } on BackendApiException catch (e) {
      if (e.kind == BackendApiErrorKind.notFound) {
        return null;
      }
      rethrow;
    }
  }
}

class InMemoryFamilyDataRepository implements FamilyDataRepository {
  InMemoryFamilyDataRepository({FamilyModel? initialFamily})
      : _family = initialFamily;

  FamilyModel? _family;

  @override
  Future<FamilyModel> createFamily({required String partnerEmail}) async {
    _family = FamilyModel(
      familyId: 'fam_local_1',
      momUid: 'local_mom',
      status: 'pending',
      createdAt: DateTime.now().toUtc(),
    );
    return _family!;
  }

  @override
  Future<FamilyModel?> fetchFamily(String familyId) async {
    if (_family == null || _family!.familyId != familyId) return null;
    return _family;
  }
}

abstract class PregnancyDataRepository {
  Future<PregnancyProfileModel?> fetchPregnancy(String familyId);
  Future<PregnancyProfileModel> createPregnancy(
    String familyId,
    PregnancyCreateRequest request,
  );
  Future<PregnancyProfileModel> updatePregnancy(
    String familyId,
    PregnancyUpdateRequest request,
  );
}

class BackendPregnancyDataRepository implements PregnancyDataRepository {
  BackendPregnancyDataRepository({AuthenticatedApiClient? apiClient})
      : _apiClient = apiClient ?? AuthenticatedApiClient();

  final AuthenticatedApiClient _apiClient;
  final Map<String, PregnancySetupExtras> _localExtrasByFamily = {};

  @override
  Future<PregnancyProfileModel?> fetchPregnancy(String familyId) async {
    if (familyId.trim().isEmpty) return null;
    try {
      final response = await _apiClient.getJson(
        '/families/${familyId.trim()}/pregnancy?utc_offset=${DateTime.now().timeZoneOffset.inMinutes}',
      );
      return PregnancyProfileModel.fromJson(
        response,
        localExtras: _localExtrasByFamily[familyId.trim()],
      );
    } on BackendApiException catch (e) {
      if (e.kind == BackendApiErrorKind.notFound) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<PregnancyProfileModel> createPregnancy(
    String familyId,
    PregnancyCreateRequest request,
  ) async {
    if (request.localExtras != null) {
      _localExtrasByFamily[familyId.trim()] = request.localExtras!;
    }
    final response = await _apiClient.postJson(
      '/families/${familyId.trim()}/pregnancy?utc_offset=${DateTime.now().timeZoneOffset.inMinutes}',
      body: request.toJson(),
    );
    return PregnancyProfileModel.fromJson(
      response,
      localExtras: _localExtrasByFamily[familyId.trim()],
    );
  }

  @override
  Future<PregnancyProfileModel> updatePregnancy(
    String familyId,
    PregnancyUpdateRequest request,
  ) async {
    final response = await _apiClient.patchJson(
      '/families/${familyId.trim()}/pregnancy?utc_offset=${DateTime.now().timeZoneOffset.inMinutes}',
      body: request.toJson(),
    );
    return PregnancyProfileModel.fromJson(
      response,
      localExtras: _localExtrasByFamily[familyId.trim()],
    );
  }
}

class InMemoryPregnancyDataRepository implements PregnancyDataRepository {
  InMemoryPregnancyDataRepository({PregnancyProfileModel? initialProfile})
      : _profile = initialProfile;

  PregnancyProfileModel? _profile;

  @override
  Future<PregnancyProfileModel?> fetchPregnancy(String familyId) async {
    if (_profile == null || _profile!.familyId != familyId) return null;
    return _profile;
  }

  @override
  Future<PregnancyProfileModel> createPregnancy(
    String familyId,
    PregnancyCreateRequest request,
  ) async {
    final now = DateTime.now().toUtc();
    final days = PregnancyCalculations.calculate(lastMenstrualPeriod: request.lastMenstrualPeriod, expectedDueDate: request.expectedDueDate).gestationalDays;
    _profile = PregnancyProfileModel(
      familyId: familyId,
      lastMenstrualPeriod: request.lastMenstrualPeriod,
      expectedDueDate: request.expectedDueDate,
      babyNickname: request.babyNickname,
      createdAt: now,
      updatedAt: now,
      progress: PregnancyProgressModel(
        gestationalDays: days,
        pregnancyWeek: days ~/ 7,
        remainingDays: (280 - days).clamp(0, 280),
      ),
      localExtras: request.localExtras,
    );
    return _profile!;
  }

  @override
  Future<PregnancyProfileModel> updatePregnancy(
    String familyId,
    PregnancyUpdateRequest request,
  ) async {
    final existing = _profile;
    if (existing == null || existing.familyId != familyId) {
      throw const BackendApiException(
        kind: BackendApiErrorKind.notFound,
        message: 'Pregnancy profile not found.',
        statusCode: 404,
      );
    }
    final lmp = request.lastMenstrualPeriod ?? existing.lastMenstrualPeriod;
    final days = PregnancyCalculations.calculate(lastMenstrualPeriod: lmp, expectedDueDate: request.expectedDueDate ?? existing.expectedDueDate).gestationalDays;
    _profile = PregnancyProfileModel(
      familyId: familyId,
      lastMenstrualPeriod: lmp,
      expectedDueDate: request.expectedDueDate ?? existing.expectedDueDate,
      babyNickname: request.babyNickname ?? existing.babyNickname,
      createdAt: existing.createdAt,
      updatedAt: DateTime.now().toUtc(),
      progress: PregnancyProgressModel(
        gestationalDays: days,
        pregnancyWeek: days ~/ 7,
        remainingDays: (280 - days).clamp(0, 280),
      ),
      localExtras: existing.localExtras,
    );
    return _profile!;
  }
}

abstract class SharingDataRepository {
  Future<SharingPermissionsModel> fetchSharing(String familyId);
  Future<SharingPermissionsModel> updateSharing(
    String familyId,
    SharingPermissionsModel permissions,
  );
}

class BackendSharingDataRepository implements SharingDataRepository {
  BackendSharingDataRepository({AuthenticatedApiClient? apiClient})
      : _apiClient = apiClient ?? AuthenticatedApiClient();

  final AuthenticatedApiClient _apiClient;

  @override
  Future<SharingPermissionsModel> fetchSharing(String familyId) async {
    final response = await _apiClient.getJson(
      '/families/${familyId.trim()}/sharing',
    );
    return SharingPermissionsModel.fromJson(response);
  }

  @override
  Future<SharingPermissionsModel> updateSharing(
    String familyId,
    SharingPermissionsModel permissions,
  ) async {
    final response = await _apiClient.patchJson(
      '/families/${familyId.trim()}/sharing',
      body: permissions.toJson(),
    );
    return SharingPermissionsModel.fromJson(response);
  }
}

class InMemorySharingDataRepository implements SharingDataRepository {
  InMemorySharingDataRepository({
    SharingPermissionsModel? initialPermissions,
  }) : _permissions = initialPermissions ?? const SharingPermissionsModel();

  SharingPermissionsModel _permissions;

  @override
  Future<SharingPermissionsModel> fetchSharing(String familyId) async {
    return _permissions;
  }

  @override
  Future<SharingPermissionsModel> updateSharing(
    String familyId,
    SharingPermissionsModel permissions,
  ) async {
    _permissions = permissions;
    return _permissions;
  }
}
