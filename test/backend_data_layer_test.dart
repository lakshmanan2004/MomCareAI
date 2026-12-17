import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:momcareai/core/data/backend_models.dart';
import 'package:momcareai/core/data/backend_repositories.dart';
import 'package:momcareai/core/data/family_context_store.dart';
import 'package:momcareai/core/network/api_client.dart';
import 'package:momcareai/core/network/authenticated_api_client.dart';

class _QueuedProfileRepository implements UserProfileDataRepository {
  _QueuedProfileRepository(this.responses);

  final List<Completer<UserProfileModel?>> responses;

  @override
  Future<UserProfileModel?> fetchProfile() => responses.removeAt(0).future;

  @override
  Future<UserProfileModel> createProfile(UserProfileCreateRequest request) {
    throw UnimplementedError();
  }

  @override
  Future<UserProfileModel> updateProfile(UserProfileUpdateRequest request) {
    throw UnimplementedError();
  }
}

class _RecordedHttpCall {
  _RecordedHttpCall({
    required this.method,
    required this.uri,
    this.headers,
    this.body,
  });

  final String method;
  final Uri uri;
  final Map<String, String>? headers;
  final Map<String, dynamic>? body;
}

class _FakeHttpClient implements HttpJsonClient {
  final List<_RecordedHttpCall> calls = [];
  Future<Map<String, dynamic>> Function(_RecordedHttpCall)? handler;

  @override
  Future<Map<String, dynamic>> requestJson({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    final call = _RecordedHttpCall(
      method: method,
      uri: uri,
      headers: headers,
      body: body,
    );
    calls.add(call);
    if (handler != null) {
      return handler!(call);
    }
    return <String, dynamic>{};
  }
}

void main() {
  group('Backend models serialization & mapping', () {
    test(
      'UserProfileCreateRequest & UserProfileModel map snake_case cleanly',
      () {
        final req = UserProfileCreateRequest(
          displayName: '  Kavitha ',
          role: 'mom',
          dateOfBirth: DateTime(1996, 5, 14),
          phoneNumber: '+91 9876543210',
          preferredLanguage: 'ta',
          city: 'Chennai',
          contactName: 'Arun',
          relationship: 'Husband',
          contactPhone: '+91 9876500000',
        );
        final json = req.toJson();
        expect(json['display_name'], 'Kavitha');
        expect(json['date_of_birth'], '1996-05-14');
        expect(json['preferred_language'], 'ta');
        expect(json['city'], 'Chennai');
        expect(json['contact_name'], 'Arun');

        final model = UserProfileModel.fromJson({
          'uid': 'mom-1',
          'email': 'mom@example.com',
          'display_name': 'Kavitha',
          'role': 'mom',
          'family_id': 'fam-1',
          'date_of_birth': '1996-05-14',
          'preferred_language': 'ta',
          'city': 'Chennai',
          'created_at': '2026-12-16T00:00:00Z',
          'updated_at': '2026-12-16T00:00:00Z',
        });
        expect(model.uid, 'mom-1');
        expect(model.familyId, 'fam-1');
        expect(model.dateOfBirth, DateTime(1996, 5, 14));
        expect(model.preferredLanguage, 'ta');
      },
    );

    test('PregnancyCreateRequest keeps EDD alone and nests private details', () {
      final edd = DateTime(2027, 3, 1);
      final req = PregnancyCreateRequest.fromSetupDates(
        expectedDueDate: edd,
        babyNickname: 'Little Star',
        localExtras: const PregnancySetupExtras(
          pregnancyType: 'singleton',
          pregnancyConfirmation: 'Doctor / Scan',
          isFirstPregnancy: true,
          notes: 'Feeling great',
        ),
      );
      final json = req.toJson();
      expect(json['expected_due_date'], '2027-03-01');
      expect(json.containsKey('last_menstrual_period'), isFalse);
      expect(json['baby_nickname'], 'Little Star');
      expect(json.containsKey('pregnancy_type'), isFalse);
      expect(json.containsKey('notes'), isFalse);
      expect(req.localExtras?.pregnancyType, 'singleton');
    });

    test('SharingPermissionsModel serializes and deserializes all 7 flags', () {
      final parsed = SharingPermissionsModel.fromJson({
        'success': true,
        'permissions': {
          'baby_development': true,
          'appointments': true,
          'mood_updates': false,
          'kick_count': true,
          'health_records': false,
          'nutrition_updates': false,
          'pregnancy_profile': true,
        },
      });
      expect(parsed.babyDevelopment, isTrue);
      expect(parsed.pregnancyProfile, isTrue);
      expect(parsed.healthRecords, isFalse);

      final out = parsed.copyWith(healthRecords: true).toJson();
      expect(out['health_records'], isTrue);
      expect(out['pregnancy_profile'], isTrue);
    });
  });

  group('AuthenticatedApiClient & BackendRepositories', () {
    test('retries once on 401 with refreshed token', () async {
      final httpClient = _FakeHttpClient();
      var tokenCalls = 0;
      httpClient.handler = (call) async {
        if (call.headers?['Authorization'] == 'Bearer stale') {
          throw const ApiException(message: 'Expired', statusCode: 401);
        }
        return {
          'uid': 'mom-1',
          'display_name': 'Kavitha',
          'role': 'mom',
          'created_at': '2026-12-16T00:00:00Z',
          'updated_at': '2026-12-16T00:00:00Z',
        };
      };

      final client = AuthenticatedApiClient(
        httpClient: httpClient,
        baseUrl: 'http://10.0.2.2:8000/api/v1',
        tokenProvider: ({bool forceRefresh = false}) async {
          tokenCalls++;
          return forceRefresh ? 'fresh' : 'stale';
        },
      );

      final repo = BackendUserProfileDataRepository(apiClient: client);
      final profile = await repo.fetchProfile();

      expect(tokenCalls, 2);
      expect(profile?.displayName, 'Kavitha');
      expect(httpClient.calls.length, 2);
    });

    test('BackendPregnancyDataRepository loads setup details from the server', () async {
      final httpClient = _FakeHttpClient();
      httpClient.handler = (call) async {
        return {
          'success': true,
          'profile': {
            'family_id': 'fam-1',
            'last_menstrual_period': '2026-06-01',
            'expected_due_date': '2027-03-08',
            'baby_nickname': 'Peanut',
            'setup_details': {'pregnancy_type': 'twins'},
            'created_at': '2026-12-16T00:00:00Z',
            'updated_at': '2026-12-16T00:00:00Z',
            'pregnancy_progress': {
              'gestational_days': 198,
              'pregnancy_week': 28,
              'remaining_days': 82,
            },
          },
        };
      };

      final client = AuthenticatedApiClient(
        httpClient: httpClient,
        baseUrl: 'http://10.0.2.2:8000/api/v1',
        tokenProvider: ({bool forceRefresh = false}) async => 'mom-token',
      );
      final repo = BackendPregnancyDataRepository(apiClient: client);

      final created = await repo.createPregnancy(
        'fam-1',
        PregnancyCreateRequest.fromSetupDates(
          lmpDate: DateTime(2026, 6, 1),
          expectedDueDate: DateTime(2027, 3, 8),
          babyNickname: 'Peanut',
          localExtras: const PregnancySetupExtras(pregnancyType: 'twins'),
        ),
      );
      expect(created.progress.pregnancyWeek, 28);
      expect(created.localExtras?.pregnancyType, 'twins');

      final fetched = await repo.fetchPregnancy('fam-1');
      expect(fetched?.localExtras?.pregnancyType, 'twins');
    });
  });

  group('FamilyContextStore & InMemory repositories', () {
    test('handles missing family_id cleanly without throwing', () async {
      final now = DateTime.now().toUtc();
      final store = FamilyContextStore(
        userRepository: InMemoryUserProfileDataRepository(
          initialProfile: UserProfileModel(
            uid: 'mom-1',
            displayName: 'Kavitha',
            role: 'mom',
            createdAt: now,
            updatedAt: now,
          ),
        ),
        familyRepository: InMemoryFamilyDataRepository(),
        pregnancyRepository: InMemoryPregnancyDataRepository(),
        sharingRepository: InMemorySharingDataRepository(),
      );

      await store.loadAll();

      expect(store.hasLoaded, isTrue);
      expect(store.hasFamily, isFalse);
      expect(store.family, isNull);
      expect(store.pregnancyProfile, isNull);
      expect(store.errorMessage, isNull);
    });

    test(
      'handles Dad 403 Forbidden on pregnancy_profile sharing gracefully',
      () async {
        final httpClient = _FakeHttpClient();
        httpClient.handler = (call) async {
          if (call.uri.path.endsWith('/users/profile')) {
            return {
              'uid': 'dad-1',
              'display_name': 'Arun',
              'role': 'dad',
              'family_id': 'fam-1',
              'created_at': '2026-12-16T00:00:00Z',
              'updated_at': '2026-12-16T00:00:00Z',
            };
          }
          if (call.uri.path.endsWith('/families/fam-1')) {
            return {
              'family_id': 'fam-1',
              'mom_uid': 'mom-1',
              'dad_uid': 'dad-1',
              'status': 'active',
              'created_at': '2026-12-16T00:00:00Z',
            };
          }
          if (call.uri.path.endsWith('/families/fam-1/sharing')) {
            return {
              'success': true,
              'permissions': {'pregnancy_profile': false},
            };
          }
          if (call.uri.path.endsWith('/families/fam-1/pregnancy')) {
            throw const ApiException(
              message: 'Mom has not allowed pregnancy profile sharing.',
              statusCode: 403,
            );
          }
          return {};
        };

        final client = AuthenticatedApiClient(
          httpClient: httpClient,
          baseUrl: 'http://10.0.2.2:8000/api/v1',
          tokenProvider: ({bool forceRefresh = false}) async => 'dad-token',
        );
        final store = FamilyContextStore(
          userRepository: BackendUserProfileDataRepository(apiClient: client),
          familyRepository: BackendFamilyDataRepository(apiClient: client),
          pregnancyRepository: BackendPregnancyDataRepository(
            apiClient: client,
          ),
          sharingRepository: BackendSharingDataRepository(apiClient: client),
        );

        await store.loadAll();

        expect(store.hasLoaded, isTrue);
        expect(store.errorMessage, isNull);
        expect(store.isPregnancySharedWithDad, isFalse);
        expect(store.pregnancyProfile, isNull);
      },
    );

    test('deduplicates concurrent loadAll calls', () async {
      final httpClient = _FakeHttpClient();
      httpClient.handler = (call) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return {
          'uid': 'mom-1',
          'display_name': 'Kavitha',
          'role': 'mom',
          'created_at': '2026-12-16T00:00:00Z',
          'updated_at': '2026-12-16T00:00:00Z',
        };
      };

      final client = AuthenticatedApiClient(
        httpClient: httpClient,
        baseUrl: 'http://10.0.2.2:8000/api/v1',
        tokenProvider: ({bool forceRefresh = false}) async => 'mom-token',
      );
      final store = FamilyContextStore(
        userRepository: BackendUserProfileDataRepository(apiClient: client),
        familyRepository: BackendFamilyDataRepository(apiClient: client),
        pregnancyRepository: BackendPregnancyDataRepository(apiClient: client),
        sharingRepository: BackendSharingDataRepository(apiClient: client),
      );

      await Future.wait([store.loadAll(), store.loadAll()]);
      expect(httpClient.calls.length, 1);
    });

    test(
      'late profile load cannot repopulate family context after account reset',
      () async {
        final momAResponse = Completer<UserProfileModel?>();
        final momBResponse = Completer<UserProfileModel?>();
        final store = FamilyContextStore(
          userRepository: _QueuedProfileRepository([
            momAResponse,
            momBResponse,
          ]),
          familyRepository: InMemoryFamilyDataRepository(),
          pregnancyRepository: InMemoryPregnancyDataRepository(),
          sharingRepository: InMemorySharingDataRepository(),
        );
        final momARequest = store.loadAll();

        store.reset();
        final momBRequest = store.loadAll();
        momBResponse.complete(
          UserProfileModel(
            uid: 'mom-b',
            displayName: 'Mom B',
            role: 'mom',
            createdAt: DateTime.utc(2026, 12, 17),
            updatedAt: DateTime.utc(2026, 12, 17),
          ),
        );
        await momBRequest;
        momAResponse.complete(
          UserProfileModel(
            uid: 'mom-a',
            displayName: 'Mom A',
            role: 'mom',
            createdAt: DateTime.utc(2026, 12, 16),
            updatedAt: DateTime.utc(2026, 12, 16),
          ),
        );
        await momARequest;

        expect(store.userProfile?.uid, 'mom-b');
        expect(store.userProfile?.displayName, 'Mom B');
        expect(store.hasLoaded, isTrue);
      },
    );
  });
}
