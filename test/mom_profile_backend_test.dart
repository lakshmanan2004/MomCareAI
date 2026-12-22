import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/core/data/backend_repositories.dart';
import 'package:momcareai/core/data/family_context_store.dart';
import 'package:momcareai/core/network/api_client.dart';
import 'package:momcareai/core/network/authenticated_api_client.dart';
import 'package:momcareai/core/security/token_storage.dart';
import 'package:momcareai/features/authentication/auth_models.dart';
import 'package:momcareai/features/mom/profile/backend_mom_profile_repository.dart';
import 'package:momcareai/features/mom/profile/mom_profile_models.dart';
import 'package:momcareai/features/mom/profile/mom_profile_view.dart';

class _InMemoryBackendServer implements HttpJsonClient {
  final Map<String, Map<String, dynamic>> usersByUid = {};
  String currentUid = 'mom-1';
  bool failWithNetworkError = false;
  bool failWithUnauthorized = false;

  @override
  Future<Map<String, dynamic>> requestJson({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    if (failWithNetworkError) {
      throw const ApiException(
        message: 'Unable to reach the server.',
        code: 'NETWORK_UNAVAILABLE',
      );
    }
    if (failWithUnauthorized) {
      throw const ApiException(
        message: 'Invalid or expired authentication token.',
        statusCode: 401,
      );
    }

    if (uri.path.endsWith('/users/profile')) {
      if (method == 'GET') {
        final doc = usersByUid[currentUid];
        if (doc == null) {
          throw const ApiException(
            message: 'User profile not found.',
            statusCode: 404,
          );
        }
        return Map<String, dynamic>.from(doc);
      }
      if (method == 'POST') {
        if (usersByUid.containsKey(currentUid)) {
          throw const ApiException(
            message: 'User profile already exists.',
            statusCode: 409,
          );
        }
        final created = <String, dynamic>{
          'uid': currentUid,
          'email': '$currentUid@example.com',
          ...?body,
          'created_at': '2026-12-16T00:00:00Z',
          'updated_at': '2026-12-16T00:00:00Z',
        };
        usersByUid[currentUid] = created;
        return Map<String, dynamic>.from(created);
      }
      if (method == 'PATCH') {
        final existing = usersByUid[currentUid];
        if (existing == null) {
          throw const ApiException(
            message: 'User profile not found.',
            statusCode: 404,
          );
        }
        final updated = <String, dynamic>{
          ...existing,
          ...?body,
          'updated_at': '2026-12-16T01:00:00Z',
        };
        usersByUid[currentUid] = updated;
        return Map<String, dynamic>.from(updated);
      }
    }

    return <String, dynamic>{};
  }
}

void main() {
  late _InMemoryBackendServer server;
  late AuthenticatedApiClient apiClient;
  late FamilyContextStore sharedStore;
  late BackendMomProfileRepository repository;

  setUp(() {
    server = _InMemoryBackendServer();
    apiClient = AuthenticatedApiClient(
      httpClient: server,
      baseUrl: 'http://10.0.2.2:8000/api/v1',
      tokenProvider: ({bool forceRefresh = false}) async {
        if (server.failWithUnauthorized) {
          throw const AuthException(
            message: 'Your session has expired.',
            code: 'NO_SESSION',
            isExpiredSession: true,
          );
        }
        return 'valid-token-${server.currentUid}';
      },
    );
    sharedStore = FamilyContextStore(
      userRepository: BackendUserProfileDataRepository(apiClient: apiClient),
      familyRepository: InMemoryFamilyDataRepository(),
      pregnancyRepository: InMemoryPregnancyDataRepository(),
      sharingRepository: InMemorySharingDataRepository(),
    );
    repository = BackendMomProfileRepository(
      apiClient: apiClient,
      familyContextStore: sharedStore,
      tokenStorage: InMemoryTokenStorage(),
    );
  });

  test('loads profile from backend and maps structured address & emergency contact',
      () async {
    server.usersByUid['mom-1'] = {
      'uid': 'mom-1',
      'email': 'kavitha@example.com',
      'display_name': 'Kavitha',
      'role': 'mom',
      'date_of_birth': '1996-05-14',
      'phone_number': '+91 9876543210',
      'profile_photo_url': 'https://example.com/photo.jpg',
      'preferred_language': 'ta',
      'timezone': 'Asia/Kolkata',
      'address_line': '12 Anna Salai',
      'city': 'Chennai',
      'state': 'Tamil Nadu',
      'postal_code': '600002',
      'country': 'India',
      'contact_name': 'Arun',
      'relationship': 'Husband',
      'contact_phone': '+91 9876500000',
      'created_at': '2026-12-16T00:00:00Z',
      'updated_at': '2026-12-16T00:00:00Z',
    };

    final loaded = await repository.loadProfile();

    expect(loaded.isSampleData, isFalse);
    expect(loaded.personalInfo.fullName, 'Kavitha');
    expect(loaded.personalInfo.email, 'kavitha@example.com');
    expect(loaded.personalInfo.phoneNumber, '+91 9876543210');
    expect(loaded.personalInfo.dateOfBirth, DateTime(1996, 5, 14));
    expect(loaded.personalInfo.city, 'Chennai');
    expect(loaded.personalInfo.address, contains('12 Anna Salai'));
    expect(loaded.personalInfo.address, contains('Chennai'));
    expect(loaded.preferences.language, MomAppLanguage.tamil);
    expect(loaded.emergencyContacts.length, 1);
    expect(loaded.emergencyContacts.first.name, 'Arun');
    expect(loaded.emergencyContacts.first.role, 'Husband');
  });

  test('creates profile via POST when missing and updates shared store', () async {
    final created = await repository.updatePersonalInfo(
      MomPersonalInfo(
        fullName: 'Ananya',
        email: 'ananya@example.com',
        phoneNumber: '+91 9988776655',
        dateOfBirth: DateTime(1997, 8, 20),
        address: '42 MG Road',
        city: 'Bengaluru',
        state: 'Karnataka',
        postalCode: '560001',
        country: 'India',
      ),
    );

    expect(created.personalInfo.fullName, 'Ananya');
    expect(server.usersByUid['mom-1']?['role'], 'mom');
    expect(server.usersByUid['mom-1']?['city'], 'Bengaluru');
    expect(sharedStore.userProfile?.displayName, 'Ananya');
  });

  test('partial updates & emergency contact CRUD persist across repository recreation',
      () async {
    await repository.updatePersonalInfo(
      const MomPersonalInfo(
        fullName: 'Priya',
        email: 'priya@example.com',
        phoneNumber: '+91 9840012345',
      ),
    );

    await repository.updatePreferences(
      const MomAppPreferences(
        language: MomAppLanguage.tamil,
        timezone: 'Asia/Kolkata',
      ),
    );

    await repository.addEmergencyContact(
      const MomEmergencyContact(
        id: 'ec_1',
        name: 'Dr. Meera',
        role: 'Obstetrician',
        phoneNumber: '+91 9840099999',
      ),
    );

    // Simulate logout/login by creating a fresh repository instance against the same backend.
    final recreatedRepo = BackendMomProfileRepository(
      apiClient: apiClient,
      tokenStorage: InMemoryTokenStorage(),
    );
    final reloaded = await recreatedRepo.loadProfile();

    expect(reloaded.personalInfo.fullName, 'Priya');
    expect(reloaded.preferences.language, MomAppLanguage.tamil);
    expect(reloaded.emergencyContacts.length, 1);
    expect(reloaded.emergencyContacts.first.name, 'Dr. Meera');

    // Delete emergency contact
    final afterDelete = await recreatedRepo.deleteEmergencyContact(
      reloaded.emergencyContacts.first.id,
    );
    expect(afterDelete.emergencyContacts, isEmpty);
    expect(server.usersByUid['mom-1']?['contact_name'] ?? '', '');
  });

  test('surfaces authentication failure cleanly', () async {
    server.failWithUnauthorized = true;
    expect(
      () => repository.loadProfile(),
      throwsA(
        isA<BackendApiException>().having(
          (e) => e.kind,
          'kind',
          BackendApiErrorKind.unauthorized,
        ),
      ),
    );
  });

  testWidgets('MomProfileView shows error & Retry on network failure, then loads on retry',
      (WidgetTester tester) async {
    server.usersByUid['mom-1'] = {
      'uid': 'mom-1',
      'email': 'kavitha@example.com',
      'display_name': 'Kavitha',
      'role': 'mom',
      'created_at': '2026-12-16T00:00:00Z',
      'updated_at': '2026-12-16T00:00:00Z',
    };
    server.failWithNetworkError = true;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MomProfileView(repository: repository),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Try Again'), findsOneWidget);
    expect(find.text('Kavitha'), findsNothing);

    server.failWithNetworkError = false;
    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();

    expect(find.text('Kavitha'), findsOneWidget);
    expect(find.text('Sample Preview'), findsNothing);
  });
}
