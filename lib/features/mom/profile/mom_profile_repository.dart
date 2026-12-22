import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/security/token_storage.dart';
import 'mom_profile_models.dart';

class MomAccountDeletionException implements Exception {
  const MomAccountDeletionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Repository contract for Mom Profile, Pregnancy Info, Sharing, Preferences,
/// Sign-Out, and Backend Account Deletion.
abstract class MomProfileRepository {
  Future<MomProfileData> loadProfile();

  Future<MomProfileData> updatePersonalInfo(MomPersonalInfo info);

  Future<MomProfileData> updatePregnancyInfo(MomPregnancyInfo info);

  Future<MomProfileData> updateSharing(MomSharingPreferences sharing);

  Future<MomProfileData> updatePreferences(MomAppPreferences preferences);

  Future<MomProfileData> addEmergencyContact(MomEmergencyContact contact);

  Future<MomProfileData> updateEmergencyContact(MomEmergencyContact contact);

  Future<MomProfileData> deleteEmergencyContact(String contactId);

  Future<void> signOut();

  /// Must invoke the backend deletion workflow (`DELETE /api/v1/users/account`)
  /// and never delete Firebase data directly from the Flutter client.
  Future<void> requestAccountDeletion();
}

/// Session-scoped fallback repository used until Firebase Auth and the
/// FastAPI HTTP client (`lib/core/network/`) are wired in Flutter.
class InMemoryMomProfileRepository implements MomProfileRepository {
  MomProfileData _current = MomProfileData(
    isSampleData: true,
    personalInfo: MomPersonalInfo(
      fullName: 'Mom Preview',
      email: 'Connect account to sync',
      phoneNumber: 'Not set',
      dateOfBirth: DateTime(1998, 5, 14),
      address: 'Chennai',
      pregnancyType: 'First pregnancy',
    ),
    pregnancyInfo: MomPregnancyInfo(
      lmpDate: DateTime.now().subtract(const Duration(days: 135)),
      dueDate: DateTime.now().add(const Duration(days: 145)),
      pregnancyType: 'First pregnancy',
    ),
    sharing: const MomSharingPreferences(
      partnerName: 'Partner Preview',
      partnerPhone: 'Not linked',
      isPartnerLinked: false,
      shareMood: true,
      shareKickCounts: true,
      shareAppointments: true,
      shareMedicalReports: false,
    ),
    preferences: const MomAppPreferences(),
    emergencyContacts: const [
      MomEmergencyContact(
        id: 'ec_1',
        name: 'Care Obstetrician',
        role: 'Obstetrician · Sample Clinic',
        phoneNumber: 'Add clinic phone',
        isClinic: true,
      ),
    ],
  );

  @override
  Future<MomProfileData> loadProfile() async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    return _current;
  }

  @override
  Future<MomProfileData> updatePersonalInfo(MomPersonalInfo info) async {
    _current = _current.copyWith(personalInfo: info);
    return _current;
  }

  @override
  Future<MomProfileData> updatePregnancyInfo(MomPregnancyInfo info) async {
    _current = _current.copyWith(pregnancyInfo: info);
    return _current;
  }

  @override
  Future<MomProfileData> updateSharing(MomSharingPreferences sharing) async {
    _current = _current.copyWith(sharing: sharing);
    return _current;
  }

  @override
  Future<MomProfileData> updatePreferences(
    MomAppPreferences preferences,
  ) async {
    _current = _current.copyWith(preferences: preferences);
    return _current;
  }

  @override
  Future<MomProfileData> addEmergencyContact(
    MomEmergencyContact contact,
  ) async {
    _current = _current.copyWith(
      emergencyContacts: [..._current.emergencyContacts, contact],
    );
    return _current;
  }

  @override
  Future<MomProfileData> updateEmergencyContact(
    MomEmergencyContact contact,
  ) async {
    _current = _current.copyWith(
      emergencyContacts: _current.emergencyContacts
          .map((c) => c.id == contact.id ? contact : c)
          .toList(),
    );
    return _current;
  }

  @override
  Future<MomProfileData> deleteEmergencyContact(String contactId) async {
    _current = _current.copyWith(
      emergencyContacts: _current.emergencyContacts
          .where((c) => c.id != contactId)
          .toList(),
    );
    return _current;
  }

  @override
  Future<void> signOut() async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
  }

  @override
  Future<void> requestAccountDeletion() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    throw const MomAccountDeletionException(
      'Authenticated backend API client is not connected yet. Account deletion must run through DELETE /api/v1/users/account to preserve family ownership-transfer safeguards.',
    );
  }
}

/// Incomplete setup draft for resuming Mom Profile Setup after interruption.
class MomProfileSetupDraft {
  const MomProfileSetupDraft({
    this.fullName,
    this.phoneNumber,
    this.dateOfBirth,
    this.address,
    this.photoUrl,
    this.language = MomAppLanguage.english,
    this.notificationsEnabled = true,
    this.timezone = 'Asia/Kolkata',
  });

  final String? fullName;
  final String? phoneNumber;
  final DateTime? dateOfBirth;
  final String? address;
  final String? photoUrl;
  final MomAppLanguage language;
  final bool notificationsEnabled;
  final String timezone;

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'phoneNumber': phoneNumber,
        'dateOfBirth': dateOfBirth?.toIso8601String(),
        'address': address,
        'photoUrl': photoUrl,
        'language': language.name,
        'notificationsEnabled': notificationsEnabled,
        'timezone': timezone,
      };

  factory MomProfileSetupDraft.fromJson(Map<String, dynamic> json) {
    return MomProfileSetupDraft(
      fullName: json['fullName'] as String?,
      phoneNumber: json['phoneNumber'] as String?,
      dateOfBirth: json['dateOfBirth'] is String
          ? DateTime.tryParse(json['dateOfBirth'] as String)
          : null,
      address: json['address'] as String?,
      photoUrl: json['photoUrl'] as String?,
      language: json['language'] == MomAppLanguage.tamil.name
          ? MomAppLanguage.tamil
          : MomAppLanguage.english,
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      timezone: json['timezone'] as String? ?? 'Asia/Kolkata',
    );
  }
}

/// Local UID-scoped persistence for extended Mom profile fields that are not
/// yet stored in the FastAPI `UserProfileResponse` schema, plus incomplete
/// setup draft recovery.
abstract class MomProfileLocalStore {
  Future<MomProfileData?> readProfile(String uid);
  Future<void> saveProfile(String uid, MomProfileData data);
  Future<MomProfileSetupDraft?> readDraft(String uid);
  Future<void> saveDraft(String uid, MomProfileSetupDraft draft);
  Future<void> clearDraft(String uid);
}

class InMemoryMomProfileLocalStore implements MomProfileLocalStore {
  final Map<String, MomProfileData> _profiles = {};
  final Map<String, MomProfileSetupDraft> _drafts = {};

  @override
  Future<MomProfileData?> readProfile(String uid) async => _profiles[uid];

  @override
  Future<void> saveProfile(String uid, MomProfileData data) async {
    _profiles[uid] = data;
  }

  @override
  Future<MomProfileSetupDraft?> readDraft(String uid) async => _drafts[uid];

  @override
  Future<void> saveDraft(String uid, MomProfileSetupDraft draft) async {
    _drafts[uid] = draft;
  }

  @override
  Future<void> clearDraft(String uid) async {
    _drafts.remove(uid);
  }
}

class FileMomProfileLocalStore implements MomProfileLocalStore {
  final Map<String, MomProfileData> _memoryProfiles = {};
  final Map<String, MomProfileSetupDraft> _memoryDrafts = {};

  File _fileFor(String prefix, String uid) {
    final safeUid = uid.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}momcare_${prefix}_$safeUid.json',
    );
  }

  @override
  Future<MomProfileData?> readProfile(String uid) async {
    if (_memoryProfiles.containsKey(uid)) return _memoryProfiles[uid];
    if (kIsWeb) return null;
    try {
      final file = _fileFor('profile', uid);
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final data = _profileFromJson(decoded);
      _memoryProfiles[uid] = data;
      return data;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveProfile(String uid, MomProfileData data) async {
    _memoryProfiles[uid] = data;
    if (kIsWeb) return;
    try {
      final file = _fileFor('profile', uid);
      await file.writeAsString(jsonEncode(_profileToJson(data)), flush: true);
    } catch (_) {
      // Keep in-memory copy on filesystem errors.
    }
  }

  @override
  Future<MomProfileSetupDraft?> readDraft(String uid) async {
    if (_memoryDrafts.containsKey(uid)) return _memoryDrafts[uid];
    if (kIsWeb) return null;
    try {
      final file = _fileFor('profile_draft', uid);
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final draft = MomProfileSetupDraft.fromJson(decoded);
      _memoryDrafts[uid] = draft;
      return draft;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveDraft(String uid, MomProfileSetupDraft draft) async {
    _memoryDrafts[uid] = draft;
    if (kIsWeb) return;
    try {
      final file = _fileFor('profile_draft', uid);
      await file.writeAsString(jsonEncode(draft.toJson()), flush: true);
    } catch (_) {
      // Keep in-memory draft.
    }
  }

  @override
  Future<void> clearDraft(String uid) async {
    _memoryDrafts.remove(uid);
    if (kIsWeb) return;
    try {
      final file = _fileFor('profile_draft', uid);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Ignore cleanup errors.
    }
  }

  Map<String, dynamic> _profileToJson(MomProfileData data) {
    return {
      'personalInfo': {
        'fullName': data.personalInfo.fullName,
        'email': data.personalInfo.email,
        'phoneNumber': data.personalInfo.phoneNumber,
        'dateOfBirth': data.personalInfo.dateOfBirth?.toIso8601String(),
        'address': data.personalInfo.address,
        'pregnancyType': data.personalInfo.pregnancyType,
        'photoUrl': data.personalInfo.photoUrl,
      },
      'pregnancyInfo': {
        'lmpDate': data.pregnancyInfo.lmpDate?.toIso8601String(),
        'dueDate': data.pregnancyInfo.dueDate?.toIso8601String(),
        'pregnancyType': data.pregnancyInfo.pregnancyType,
        'pregnancyStatus': data.pregnancyInfo.pregnancyStatus,
        'isFirstPregnancy': data.pregnancyInfo.isFirstPregnancy,
        'previousPregnanciesCount': data.pregnancyInfo.previousPregnanciesCount,
        'notes': data.pregnancyInfo.notes,
        'isDoctorProvidedDueDate': data.pregnancyInfo.isDoctorProvidedDueDate,
      },
      'sharing': {
        'partnerName': data.sharing.partnerName,
        'partnerPhone': data.sharing.partnerPhone,
        'isPartnerLinked': data.sharing.isPartnerLinked,
        'shareMood': data.sharing.shareMood,
        'shareKickCounts': data.sharing.shareKickCounts,
        'shareAppointments': data.sharing.shareAppointments,
        'shareMedicalReports': data.sharing.shareMedicalReports,
      },
      'preferences': {
        'language': data.preferences.language.name,
        'medicineReminders': data.preferences.medicineReminders,
        'weeklyBabyUpdates': data.preferences.weeklyBabyUpdates,
        'quietHoursEnabled': data.preferences.quietHoursEnabled,
        'timezone': data.preferences.timezone,
      },
      'profileCompletedAt': data.profileCompletedAt?.toIso8601String(),
      'emergencyContacts': data.emergencyContacts
          .map(
            (c) => {
              'id': c.id,
              'name': c.name,
              'role': c.role,
              'phoneNumber': c.phoneNumber,
              'isClinic': c.isClinic,
            },
          )
          .toList(),
    };
  }

  MomProfileData _profileFromJson(Map<String, dynamic> json) {
    final personal = json['personalInfo'] as Map<String, dynamic>? ?? {};
    final pregnancy = json['pregnancyInfo'] as Map<String, dynamic>? ?? {};
    final sharing = json['sharing'] as Map<String, dynamic>? ?? {};
    final prefs = json['preferences'] as Map<String, dynamic>? ?? {};

    return MomProfileData(
      isSampleData: false,
      profileCompletedAt: json['profileCompletedAt'] is String
          ? DateTime.tryParse(json['profileCompletedAt'] as String)
          : null,
      personalInfo: MomPersonalInfo(
        fullName: personal['fullName'] as String? ?? 'Mom',
        email: personal['email'] as String? ?? '',
        phoneNumber: personal['phoneNumber'] as String? ?? 'Not set',
        dateOfBirth: personal['dateOfBirth'] is String
            ? DateTime.tryParse(personal['dateOfBirth'] as String)
            : null,
        address: personal['address'] as String?,
        pregnancyType: personal['pregnancyType'] as String?,
        photoUrl: personal['photoUrl'] as String?,
      ),
      pregnancyInfo: MomPregnancyInfo(
        lmpDate: pregnancy['lmpDate'] is String
            ? DateTime.tryParse(pregnancy['lmpDate'] as String)
            : null,
        dueDate: pregnancy['dueDate'] is String
            ? DateTime.tryParse(pregnancy['dueDate'] as String)
            : null,
        pregnancyType:
            pregnancy['pregnancyType'] as String? ?? 'First pregnancy',
        pregnancyStatus:
            pregnancy['pregnancyStatus'] as String? ?? 'Active pregnancy',
        isFirstPregnancy: pregnancy['isFirstPregnancy'] as bool? ?? true,
        previousPregnanciesCount:
            pregnancy['previousPregnanciesCount'] as int? ?? 0,
        notes: pregnancy['notes'] as String?,
        isDoctorProvidedDueDate:
            pregnancy['isDoctorProvidedDueDate'] as bool? ?? false,
      ),
      sharing: MomSharingPreferences(
        partnerName: sharing['partnerName'] as String?,
        partnerPhone: sharing['partnerPhone'] as String?,
        isPartnerLinked: sharing['isPartnerLinked'] as bool? ?? false,
        shareMood: sharing['shareMood'] as bool? ?? true,
        shareKickCounts: sharing['shareKickCounts'] as bool? ?? true,
        shareAppointments: sharing['shareAppointments'] as bool? ?? true,
        shareMedicalReports: sharing['shareMedicalReports'] as bool? ?? false,
      ),
      preferences: MomAppPreferences(
        language: prefs['language'] == MomAppLanguage.tamil.name
            ? MomAppLanguage.tamil
            : MomAppLanguage.english,
        medicineReminders: prefs['medicineReminders'] as bool? ?? true,
        weeklyBabyUpdates: prefs['weeklyBabyUpdates'] as bool? ?? true,
        quietHoursEnabled: prefs['quietHoursEnabled'] as bool? ?? false,
        timezone: prefs['timezone'] as String? ?? 'Asia/Kolkata',
      ),
      emergencyContacts: (json['emergencyContacts'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(
            (c) => MomEmergencyContact(
              id: c['id'] as String? ?? '',
              name: c['name'] as String? ?? '',
              role: c['role'] as String? ?? '',
              phoneNumber: c['phoneNumber'] as String? ?? '',
              isClinic: c['isClinic'] as bool? ?? false,
            ),
          )
          .toList(),
    );
  }
}

/// Persistent Mom Profile repository backed by FastAPI (`/api/v1/users/profile`,
/// `/api/v1/users/account`) and UID-scoped local storage for extended fields.
///
/// Falls back to [InMemoryMomProfileRepository] preview data when no
/// authenticated session is present.
class RemoteMomProfileRepository implements MomProfileRepository {
  RemoteMomProfileRepository({
    TokenStorage? tokenStorage,
    this.httpClient,
    MomProfileLocalStore? localStore,
    String? baseUrl,
  })  : _tokenStorage = tokenStorage ?? LocalAuthTokenStorage(),
        _localStore = localStore ?? FileMomProfileLocalStore(),
        _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final TokenStorage _tokenStorage;
  final HttpJsonClient? httpClient;
  final MomProfileLocalStore _localStore;
  final String _baseUrl;
  final InMemoryMomProfileRepository _previewFallback =
      InMemoryMomProfileRepository();

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Map<String, String> _headers(String token) => {
        'Authorization': 'Bearer $token',
      };

  @override
  Future<MomProfileData> loadProfile() async {
    final session = await _tokenStorage.readSession();
    if (session == null || session.idToken.isEmpty) {
      return _previewFallback.loadProfile();
    }

    final local = await _localStore.readProfile(session.uid);
    Map<String, dynamic>? remote;
    if (httpClient != null) {
      try {
        remote = await httpClient!.requestJson(
          method: 'GET',
          uri: _uri('/users/profile'),
          headers: _headers(session.idToken),
        );
      } on ApiException catch (e) {
        if (e.statusCode == 401 || e.statusCode == 403) {
          rethrow;
        }
        // Offline / 404 fallback to cached UID-scoped profile if available.
        if (local != null) return local;
      }
    }

    final displayName = remote?['display_name'] as String? ??
        local?.personalInfo.fullName ??
        session.displayName ??
        'Mom';
    final email =
        remote?['email'] as String? ?? local?.personalInfo.email ?? session.email;

    final merged = (local ??
            MomProfileData(
              isSampleData: false,
              personalInfo: MomPersonalInfo(
                fullName: displayName,
                email: email,
                phoneNumber: 'Not set',
              ),
              pregnancyInfo: const MomPregnancyInfo(),
              sharing: const MomSharingPreferences(),
              preferences: const MomAppPreferences(),
              emergencyContacts: const [],
            ))
        .copyWith(
      isSampleData: false,
      personalInfo: (local?.personalInfo ??
              MomPersonalInfo(
                fullName: displayName,
                email: email,
                phoneNumber: 'Not set',
              ))
          .copyWith(
        fullName: displayName,
        email: email,
      ),
    );

    await _localStore.saveProfile(session.uid, merged);
    return merged;
  }

  /// Completes initial Mom Profile Setup by persisting `display_name` to
  /// FastAPI (`POST` or `PATCH /api/v1/users/profile`, handling `409 Conflict`
  /// safely) and storing extended personal info & preferences per UID.
  Future<MomProfileData> completeInitialSetup({
    required MomPersonalInfo personalInfo,
    required MomAppPreferences preferences,
  }) async {
    final session = await _tokenStorage.readSession();
    if (session == null || session.idToken.isEmpty) {
      throw const ApiException(
        message: 'Authentication required to save profile.',
        statusCode: 401,
        code: 'UNAUTHORIZED',
      );
    }

    await _syncRemoteDisplayName(
      idToken: session.idToken,
      personalInfo: personalInfo,
    );

    final existing = await _localStore.readProfile(session.uid);
    final completedAt = DateTime.now().toUtc();
    final saved = (existing ??
            MomProfileData(
              isSampleData: false,
              personalInfo: personalInfo,
              pregnancyInfo: const MomPregnancyInfo(),
              sharing: const MomSharingPreferences(),
              preferences: preferences,
              emergencyContacts: const [],
            ))
        .copyWith(
      isSampleData: false,
      personalInfo: personalInfo.copyWith(email: session.email),
      preferences: preferences,
      profileCompletedAt: completedAt,
    );

    await _localStore.saveProfile(session.uid, saved);
    await _localStore.clearDraft(session.uid);
    return saved;
  }

  Future<void> _syncRemoteDisplayName({
    required String idToken,
    required MomPersonalInfo personalInfo,
  }) async {
    final client = httpClient;
    if (client == null) return;
    final phone = personalInfo.phoneNumber.trim();
    final dob = personalInfo.dateOfBirth;
    final address = (personalInfo.address ?? '').trim();
    final patchBody = <String, dynamic>{
      'display_name': personalInfo.fullName.trim(),
      if (phone.isNotEmpty) 'phone_number': phone,
      if (dob != null)
        'date_of_birth':
            '${dob.year.toString().padLeft(4, '0')}-${dob.month.toString().padLeft(2, '0')}-${dob.day.toString().padLeft(2, '0')}',
      if (address.isNotEmpty) 'address_line': address,
    };
    try {
      await client.requestJson(
        method: 'PATCH',
        uri: _uri('/users/profile'),
        headers: _headers(idToken),
        body: patchBody,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 404 ||
          (e.statusCode == 401 && e.message.toLowerCase().contains('not found'))) {
        try {
          await client.requestJson(
            method: 'POST',
            uri: _uri('/users/profile'),
            headers: _headers(idToken),
            body: {...patchBody, 'role': 'mom'},
          );
        } on ApiException catch (createErr) {
          // 409 Conflict means profile already exists; update via PATCH.
          if (createErr.statusCode == 409) {
            await client.requestJson(
              method: 'PATCH',
              uri: _uri('/users/profile'),
              headers: _headers(idToken),
              body: patchBody,
            );
          } else {
            rethrow;
          }
        }
      } else {
        rethrow;
      }
    }
  }

  Future<MomProfileSetupDraft?> loadSetupDraft() async {
    final session = await _tokenStorage.readSession();
    if (session == null) return null;
    return _localStore.readDraft(session.uid);
  }

  Future<void> saveSetupDraft(MomProfileSetupDraft draft) async {
    final session = await _tokenStorage.readSession();
    if (session == null) return;
    await _localStore.saveDraft(session.uid, draft);
  }

  @override
  Future<MomProfileData> updatePersonalInfo(MomPersonalInfo info) async {
    final session = await _tokenStorage.readSession();
    if (session == null || session.idToken.isEmpty) {
      return _previewFallback.updatePersonalInfo(info);
    }

    await _syncRemoteDisplayName(
      idToken: session.idToken,
      personalInfo: info,
    );

    final current = await loadProfile();
    final updated = current.copyWith(
      isSampleData: false,
      personalInfo: info.copyWith(email: current.personalInfo.email),
    );
    await _localStore.saveProfile(session.uid, updated);
    return updated;
  }

  @override
  Future<MomProfileData> updatePregnancyInfo(MomPregnancyInfo info) async {
    final session = await _tokenStorage.readSession();
    if (session == null || session.idToken.isEmpty) {
      return _previewFallback.updatePregnancyInfo(info);
    }
    final current = await loadProfile();
    final updated = current.copyWith(pregnancyInfo: info);
    await _localStore.saveProfile(session.uid, updated);
    return updated;
  }

  @override
  Future<MomProfileData> updateSharing(MomSharingPreferences sharing) async {
    final session = await _tokenStorage.readSession();
    if (session == null || session.idToken.isEmpty) {
      return _previewFallback.updateSharing(sharing);
    }
    final current = await loadProfile();
    final updated = current.copyWith(sharing: sharing);
    await _localStore.saveProfile(session.uid, updated);
    return updated;
  }

  @override
  Future<MomProfileData> updatePreferences(
    MomAppPreferences preferences,
  ) async {
    final session = await _tokenStorage.readSession();
    if (session == null || session.idToken.isEmpty) {
      return _previewFallback.updatePreferences(preferences);
    }
    final current = await loadProfile();
    final updated = current.copyWith(preferences: preferences);
    await _localStore.saveProfile(session.uid, updated);
    return updated;
  }

  @override
  Future<MomProfileData> addEmergencyContact(
    MomEmergencyContact contact,
  ) async {
    final session = await _tokenStorage.readSession();
    if (session == null || session.idToken.isEmpty) {
      return _previewFallback.addEmergencyContact(contact);
    }
    final current = await loadProfile();
    final updated = current.copyWith(
      emergencyContacts: [...current.emergencyContacts, contact],
    );
    await _localStore.saveProfile(session.uid, updated);
    return updated;
  }

  @override
  Future<MomProfileData> updateEmergencyContact(
    MomEmergencyContact contact,
  ) async {
    final session = await _tokenStorage.readSession();
    if (session == null || session.idToken.isEmpty) {
      return _previewFallback.updateEmergencyContact(contact);
    }
    final current = await loadProfile();
    final updated = current.copyWith(
      emergencyContacts: current.emergencyContacts
          .map((c) => c.id == contact.id ? contact : c)
          .toList(),
    );
    await _localStore.saveProfile(session.uid, updated);
    return updated;
  }

  @override
  Future<MomProfileData> deleteEmergencyContact(String contactId) async {
    final session = await _tokenStorage.readSession();
    if (session == null || session.idToken.isEmpty) {
      return _previewFallback.deleteEmergencyContact(contactId);
    }
    final current = await loadProfile();
    final updated = current.copyWith(
      emergencyContacts: current.emergencyContacts
          .where((c) => c.id != contactId)
          .toList(),
    );
    await _localStore.saveProfile(session.uid, updated);
    if ((contactId == 'primary_ec' || updated.emergencyContacts.isEmpty) &&
        httpClient != null) {
      await httpClient!.requestJson(
        method: 'PATCH',
        uri: _uri('/users/profile'),
        headers: _headers(session.idToken),
        body: {'contact_name': '', 'contact_phone': ''},
      );
    }
    return updated;
  }

  @override
  Future<void> signOut() async {
    await _tokenStorage.clearSession();
  }

  @override
  Future<void> requestAccountDeletion() async {
    final session = await _tokenStorage.readSession();
    if (session == null || session.idToken.isEmpty || httpClient == null) {
      return _previewFallback.requestAccountDeletion();
    }

    try {
      await httpClient!.requestJson(
        method: 'DELETE',
        uri: _uri('/users/account'),
        headers: _headers(session.idToken),
      );
      await _tokenStorage.clearSession();
    } on ApiException catch (e) {
      throw MomAccountDeletionException(e.message);
    }
  }
}
