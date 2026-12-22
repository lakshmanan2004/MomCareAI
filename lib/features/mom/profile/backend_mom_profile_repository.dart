import '../../../core/data/backend_models.dart';
import '../../../core/data/backend_repositories.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../../../core/security/token_storage.dart';
import 'mom_profile_models.dart';
import 'mom_profile_repository.dart';
import '../memories/memories_checklist_store.dart';

class MomProfileEmptyException implements Exception {
  const MomProfileEmptyException();
}

/// Production Mom Profile repository backed by FastAPI `/api/v1/users/profile`
/// and `/api/v1/users/account`. Never uses hardcoded preview defaults.
class BackendMomProfileRepository implements MomProfileRepository {
  BackendMomProfileRepository({
    UserProfileDataRepository? userRepository,
    this.familyContextStore,
    AuthenticatedApiClient? apiClient,
    TokenStorage? tokenStorage,
  })  : _userRepository = userRepository ??
            BackendUserProfileDataRepository(apiClient: apiClient),
        _apiClient = apiClient ?? AuthenticatedApiClient(),
        _tokenStorage = tokenStorage ?? LocalAuthTokenStorage();

  final UserProfileDataRepository _userRepository;
  final FamilyContextStore? familyContextStore;
  final AuthenticatedApiClient _apiClient;
  final TokenStorage _tokenStorage;

  MomProfileData? _cachedData;

  @override
  Future<MomProfileData> loadProfile() async {
    final model = await _userRepository.fetchProfile();
    if (model == null) {
      throw const MomProfileEmptyException();
    }
    var mapped = _mapModelToProfileData(model);
    if (model.familyId?.isNotEmpty == true) {
      final store = familyContextStore ?? FamilyContextStore.shared;
      await store.loadAll(forceRefresh: true);
      var pregnancy = store.pregnancyProfile;
      // A dashboard refresh can legitimately return without the pregnancy
      // payload during a transient auth/network failure. Read the durable
      // family record directly so the profile sheet never turns a persisted
      // LMP into a misleading "Not set" value.
      if (pregnancy == null) {
        try {
          pregnancy = await BackendPregnancyDataRepository(
            apiClient: _apiClient,
          ).fetchPregnancy(model.familyId!);
        } catch (_) {
          // Preserve the existing empty state when the authoritative record
          // is genuinely unavailable; do not fabricate dates locally.
        }
      }
      if (pregnancy != null && pregnancy.familyId == model.familyId) {
        mapped = mapped.copyWith(pregnancyInfo: MomPregnancyInfo(
          lmpDate: pregnancy.lastMenstrualPeriod, dueDate: pregnancy.expectedDueDate,
          pregnancyType: pregnancy.localExtras?.pregnancyType ?? 'Not specified',
          notes: pregnancy.localExtras?.notes,
          isFirstPregnancy: pregnancy.localExtras?.isFirstPregnancy ?? false,
          isDoctorProvidedDueDate: pregnancy.dueDateOverride,
        ));
      }
    }
    _cachedData = mapped;
    _applyDoctorVisitSchedule(mapped.preferences);
    return mapped;
  }

  @override
  Future<MomProfileData> updatePersonalInfo(MomPersonalInfo info) async {
    final validPhotoUrl = _validRemotePhotoUrl(info.photoUrl);
    final updateReq = UserProfileUpdateRequest(
      displayName: info.fullName.trim(),
      dateOfBirth: info.dateOfBirth,
      phoneNumber: info.phoneNumber.trim(),
      profilePhotoUrl: validPhotoUrl,
      addressLine: info.address?.trim(),
      city: info.city?.trim(),
      state: info.state?.trim(),
      postalCode: info.postalCode?.trim(),
      country: info.country?.trim(),
    );

    UserProfileModel savedModel;
    try {
      savedModel = await _saveOrCreateProfile(
        updateRequest: updateReq,
        fallbackDisplayName: info.fullName.trim(),
      );
    } on BackendApiException {
      rethrow;
    }

    final mapped = _mapModelToProfileData(savedModel);
    _cachedData = mapped;
    return mapped;
  }

  @override
  Future<MomProfileData> updatePreferences(MomAppPreferences preferences) async {
    final langCode = preferences.language == MomAppLanguage.tamil ? 'ta' : 'en';
    final savedModel = await _saveOrCreateProfile(
      updateRequest: UserProfileUpdateRequest(
        preferredLanguage: langCode,
        timezone: preferences.timezone.trim(),
        doctorVisitFrequency: preferences.doctorVisitFrequency.name,
        doctorVisitStartDate: preferences.doctorVisitStartDate,
      ),
      fallbackDisplayName: _cachedData?.personalInfo.fullName ?? 'Mom',
      preferredLanguage: langCode,
      timezone: preferences.timezone.trim(),
    );

    final mapped = _mapModelToProfileData(savedModel).copyWith(
      preferences: preferences,
    );
    _cachedData = mapped;
    _applyDoctorVisitSchedule(preferences);
    return mapped;
  }

  @override
  Future<MomProfileData> addEmergencyContact(
    MomEmergencyContact contact,
  ) async {
    return _persistEmergencyContact(contact);
  }

  @override
  Future<MomProfileData> updateEmergencyContact(
    MomEmergencyContact contact,
  ) async {
    return _persistEmergencyContact(contact);
  }

  @override
  Future<MomProfileData> deleteEmergencyContact(String contactId) async {
    final current = _cachedData ?? await loadProfile();
    final remaining = current.emergencyContacts
        .where((contact) => contact.id != contactId)
        .toList(growable: false);
    final savedModel = await _userRepository.updateProfile(
      UserProfileUpdateRequest(
        emergencyContacts: _contactsToJson(remaining),
      ),
    );
    final mapped = _mapModelToProfileData(savedModel);
    _cachedData = mapped;
    return mapped;
  }

  @override
  Future<MomProfileData> updatePregnancyInfo(MomPregnancyInfo info) async {
    final current = _cachedData ?? await loadProfile();
    final store = familyContextStore ?? FamilyContextStore.shared;
    await store.savePregnancyFromSetup(PregnancyCreateRequest.fromSetupDates(
      lmpDate: info.lmpDate,
      expectedDueDate: info.isDoctorProvidedDueDate || info.lmpDate == null ? info.dueDate : null,
    ));
    final updated = current.copyWith(pregnancyInfo: info, isSampleData: false);
    _cachedData = updated;
    return updated;
  }

  @override
  Future<MomProfileData> updateSharing(MomSharingPreferences sharing) async {
    final current = _cachedData ?? await loadProfile();
    final store = familyContextStore ?? FamilyContextStore.shared;
    final familyId = store.family?.familyId;
    if (familyId != null && familyId.isNotEmpty) {
      await _apiClient.patchJson(
        '/families/$familyId/sharing',
        body: {
          'mood_updates': sharing.shareMood,
          'kick_count': sharing.shareKickCounts,
          'appointments': sharing.shareAppointments,
          'health_records': sharing.shareMedicalReports,
        },
      );
      await store.loadAll(forceRefresh: true);
    }
    final updated = current.copyWith(sharing: sharing, isSampleData: false);
    _cachedData = updated;
    return updated;
  }

  @override
  Future<void> signOut() async {
    await _tokenStorage.clearSession();
    _cachedData = null;
    familyContextStore?.reset();
  }

  @override
  Future<void> requestAccountDeletion() async {
    try {
      await _apiClient.deleteJson('/users/account');
      await _tokenStorage.clearSession();
      _cachedData = null;
      familyContextStore?.reset();
    } on BackendApiException catch (e) {
      throw MomAccountDeletionException(e.message);
    }
  }

  Future<MomProfileData> _persistEmergencyContact(
    MomEmergencyContact contact,
  ) async {
    final current = _cachedData ?? await loadProfile();
    final contacts = [...current.emergencyContacts];
    final index = contacts.indexWhere((item) => item.id == contact.id);
    if (index >= 0) {
      contacts[index] = contact;
    } else {
      contacts.add(contact);
    }
    final savedModel = await _saveOrCreateProfile(
      updateRequest: UserProfileUpdateRequest(
        emergencyContacts: _contactsToJson(contacts),
      ),
      fallbackDisplayName: _cachedData?.personalInfo.fullName ?? 'Mom',
    );
    final mapped = _mapModelToProfileData(savedModel);
    _cachedData = mapped;
    return mapped;
  }

  Future<UserProfileModel> _saveOrCreateProfile({
    required UserProfileUpdateRequest updateRequest,
    required String fallbackDisplayName,
    String? preferredLanguage,
    String? timezone,
  }) async {
    try {
      final updated = await _userRepository.updateProfile(updateRequest);
      if (familyContextStore != null) {
        await familyContextStore!.loadAll(forceRefresh: true);
      }
      return updated;
    } on BackendApiException catch (e) {
      if (e.kind == BackendApiErrorKind.notFound) {
        final created = await _userRepository.createProfile(
          UserProfileCreateRequest(
            displayName: updateRequest.displayName ?? fallbackDisplayName,
            role: 'mom',
            dateOfBirth: updateRequest.dateOfBirth,
            phoneNumber: updateRequest.phoneNumber,
            profilePhotoUrl: updateRequest.profilePhotoUrl,
            preferredLanguage:
                updateRequest.preferredLanguage ?? preferredLanguage,
            timezone: updateRequest.timezone ?? timezone,
            doctorVisitFrequency: updateRequest.doctorVisitFrequency,
            doctorVisitStartDate: updateRequest.doctorVisitStartDate,
            addressLine: updateRequest.addressLine,
            city: updateRequest.city,
            state: updateRequest.state,
            postalCode: updateRequest.postalCode,
            country: updateRequest.country,
            contactName: updateRequest.contactName,
            relationship: updateRequest.relationship,
            contactPhone: updateRequest.contactPhone,
            emergencyContacts: updateRequest.emergencyContacts ?? const [],
          ),
        );
        if (familyContextStore != null) {
          await familyContextStore!.loadAll(forceRefresh: true);
        }
        return created;
      }
      rethrow;
    }
  }

  String? _validRemotePhotoUrl(String? url) {
    if (url == null) return null;
    final trimmed = url.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('https://') ||
        trimmed.startsWith('http://') ||
        trimmed.startsWith('gs://')) {
      return trimmed;
    }
    return null;
  }

  MomProfileData _mapModelToProfileData(UserProfileModel model) {
    final prev = _cachedData;
    final formattedAddress = _formatAddress(model);
    final contacts = model.emergencyContacts.isNotEmpty
        ? model.emergencyContacts.map(_contactFromJson).toList(growable: false)
        : (model.contactName != null &&
            model.contactName!.trim().isNotEmpty)
        ? [
            MomEmergencyContact(
              id: 'primary_ec',
              name: model.contactName!.trim(),
              role: (model.relationship?.trim().isNotEmpty ?? false)
                  ? model.relationship!.trim()
                  : 'Emergency Contact',
              phoneNumber: model.contactPhone?.trim() ?? '',
            ),
          ]
        : const <MomEmergencyContact>[];

    final prevPrefs = prev?.preferences ?? const MomAppPreferences();
    return MomProfileData(
      isSampleData: false,
      personalInfo: MomPersonalInfo(
        fullName: model.displayName,
        email: model.email ?? '',
        phoneNumber: model.phoneNumber ?? '',
        dateOfBirth: model.dateOfBirth,
        address: formattedAddress,
        city: model.city,
        state: model.state,
        postalCode: model.postalCode,
        country: model.country,
        photoUrl: model.profilePhotoUrl,
      ),
      pregnancyInfo: prev?.pregnancyInfo ?? const MomPregnancyInfo(),
      sharing: () {
        final store = familyContextStore ?? FamilyContextStore.shared;
        final fam = store.family;
        final perms = store.sharingPermissions;
        final isLinked = fam?.dadUid != null && fam!.dadUid!.isNotEmpty;
        if (!isLinked && perms == null) {
          return prev?.sharing ?? const MomSharingPreferences();
        }
        return MomSharingPreferences(
          isPartnerLinked: isLinked,
          partnerName: fam?.partnerName,
          partnerPhone: fam?.partnerPhone,
          shareMood: perms?.moodUpdates ?? (prev?.sharing.shareMood ?? false),
          shareKickCounts:
              perms?.kickCount ?? (prev?.sharing.shareKickCounts ?? false),
          shareAppointments:
              perms?.appointments ?? (prev?.sharing.shareAppointments ?? false),
          shareMedicalReports:
              perms?.healthRecords ??
              (prev?.sharing.shareMedicalReports ?? false),
        );
      }(),
      preferences: prevPrefs.copyWith(
        language: model.preferredLanguage == 'ta'
            ? MomAppLanguage.tamil
            : MomAppLanguage.english,
        timezone: (model.timezone?.trim().isNotEmpty ?? false)
            ? model.timezone!.trim()
            : prevPrefs.timezone,
        doctorVisitFrequency: DoctorVisitFrequency.values.firstWhere(
          (value) => value.name == model.doctorVisitFrequency,
          orElse: () => prevPrefs.doctorVisitFrequency,
        ),
        doctorVisitStartDate: model.doctorVisitStartDate ??
            prevPrefs.doctorVisitStartDate,
      ),
      emergencyContacts: contacts,
      profileCompletedAt: model.updatedAt,
    );
  }

  List<Map<String, dynamic>> _contactsToJson(
    Iterable<MomEmergencyContact> contacts,
  ) {
    return contacts
        .map((contact) => <String, dynamic>{
              'id': contact.id,
              'name': contact.name.trim(),
              'role': contact.role.trim(),
              'phone_number': contact.phoneNumber.trim(),
              'is_clinic': contact.isClinic,
            })
        .toList(growable: false);
  }

  MomEmergencyContact _contactFromJson(Map<String, dynamic> json) {
    return MomEmergencyContact(
      id: json['id'] as String? ?? 'emergency_contact',
      name: json['name'] as String? ?? '',
      role: json['role'] as String? ?? 'Emergency Contact',
      phoneNumber: json['phone_number'] as String? ?? '',
      isClinic: json['is_clinic'] == true,
    );
  }

  void _applyDoctorVisitSchedule(MomAppPreferences preferences) {
    LocalMemoriesChecklistStore.instance.setAppointmentSchedule(
      frequency: preferences.doctorVisitFrequency.name,
      startDate: preferences.doctorVisitStartDate,
    );
  }

  String? _formatAddress(UserProfileModel model) {
    final parts = [
      model.addressLine,
      model.city,
      model.state,
      model.postalCode,
      model.country,
    ].whereType<String>().map((s) => s.trim()).where((s) => s.isNotEmpty);
    if (parts.isEmpty) return null;
    return parts.join(', ');
  }
}
