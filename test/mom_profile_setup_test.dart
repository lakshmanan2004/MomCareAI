import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/core/network/api_client.dart';
import 'package:momcareai/core/security/token_storage.dart';
import 'package:momcareai/features/authentication/auth_controller.dart';
import 'package:momcareai/features/authentication/auth_models.dart';
import 'package:momcareai/features/authentication/auth_repository.dart';
import 'package:momcareai/features/authentication/initial_profile_setup_screen.dart';
import 'package:momcareai/features/authentication/pregnancy_setup_screen.dart';
import 'package:momcareai/features/mom/profile/mom_profile_models.dart';
import 'package:momcareai/features/mom/profile/mom_profile_repository.dart';

import 'auth_flow_test.dart';

class MockProfileHttpClient implements HttpJsonClient {
  String displayName = 'Ananya';
  bool profileExists = true;
  bool unauthorized = false;
  int patchCount = 0;
  int postCount = 0;

  @override
  Future<Map<String, dynamic>> requestJson({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    if (unauthorized || !(headers?['Authorization']?.startsWith('Bearer ') ?? false)) {
      throw const ApiException(
        message: 'Authentication credentials are required.',
        statusCode: 401,
        code: 'UNAUTHORIZED',
      );
    }

    if (uri.path.endsWith('/users/profile')) {
      if (method == 'GET') {
        if (!profileExists) {
          throw const ApiException(
            message: 'User profile not found.',
            statusCode: 404,
          );
        }
        return {
          'uid': 'uid_123',
          'email': 'mom@example.com',
          'display_name': displayName,
          'role': 'mom',
        };
      }
      if (method == 'PATCH') {
        if (!profileExists) {
          throw const ApiException(
            message: 'User profile not found.',
            statusCode: 404,
          );
        }
        patchCount++;
        displayName = body?['display_name'] as String? ?? displayName;
        return {
          'uid': 'uid_123',
          'email': 'mom@example.com',
          'display_name': displayName,
          'role': 'mom',
        };
      }
      if (method == 'POST') {
        if (profileExists) {
          throw const ApiException(
            message: 'User profile already exists.',
            statusCode: 409,
          );
        }
        postCount++;
        profileExists = true;
        displayName = body?['display_name'] as String? ?? displayName;
        return {
          'uid': 'uid_123',
          'email': 'mom@example.com',
          'display_name': displayName,
          'role': 'mom',
        };
      }
    }

    return {'success': true};
  }
}

void main() {
  late MockFirebaseAuthGateway firebaseGateway;
  late MockBackendAuthApi backendApi;
  late InMemoryTokenStorage tokenStorage;
  late MockProfileHttpClient httpClient;
  late InMemoryMomProfileLocalStore localStore;
  late RemoteMomProfileRepository profileRepo;
  late AuthController authController;

  setUp(() async {
    firebaseGateway = MockFirebaseAuthGateway()..isVerified = true;
    backendApi = MockBackendAuthApi();
    tokenStorage = InMemoryTokenStorage();
    httpClient = MockProfileHttpClient();
    localStore = InMemoryMomProfileLocalStore();

    profileRepo = RemoteMomProfileRepository(
      tokenStorage: tokenStorage,
      httpClient: httpClient,
      localStore: localStore,
      baseUrl: 'https://mock.local/api/v1',
    );

    authController = AuthController(
      repository: AuthRepository(
        firebaseGateway: firebaseGateway,
        backendApi: backendApi,
        tokenStorage: tokenStorage,
      ),
    );
  });

  Future<void> signUpAndVerifyMom() async {
    await authController.signUp(
      fullName: 'Ananya',
      email: 'mom@example.com',
      password: 'ValidPassword1',
      selectedRole: AuthPortalRole.mom,
    );
    await authController.refreshVerificationStatus();
  }

  test('First-time Mom flows to profileSetup before pregnancySetup', () async {
    await signUpAndVerifyMom();
    final dest = authController.resolveNextDestination(
      authController.currentUser!,
      fallbackRole: AuthPortalRole.mom,
    );
    expect(dest, AuthDestination.profileSetup);
  });

  test('Unauthorized profile submission is rejected with 401', () async {
    await expectLater(
      profileRepo.completeInitialSetup(
        personalInfo: const MomPersonalInfo(
          fullName: 'Ananya',
          email: 'mom@example.com',
          phoneNumber: '9840012345',
        ),
        preferences: const MomAppPreferences(),
      ),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'code', 401)),
    );
  });

  test('Profile persists across restart and edits preserve existing fields',
      () async {
    await signUpAndVerifyMom();

    final saved = await profileRepo.completeInitialSetup(
      personalInfo: MomPersonalInfo(
        fullName: 'Ananya Karthik',
        email: 'mom@example.com',
        phoneNumber: '9840012345',
        dateOfBirth: DateTime(1996, 8, 12),
        address: 'Chennai',
      ),
      preferences: const MomAppPreferences(
        language: MomAppLanguage.tamil,
        medicineReminders: true,
        weeklyBabyUpdates: true,
        timezone: 'Asia/Kolkata',
      ),
    );

    expect(saved.profileCompletedAt, isNotNull);
    expect(saved.personalInfo.fullName, 'Ananya Karthik');
    expect(saved.preferences.language, MomAppLanguage.tamil);

    // Simulate app restart with new repository instance sharing storage.
    final restartedRepo = RemoteMomProfileRepository(
      tokenStorage: tokenStorage,
      httpClient: httpClient,
      localStore: localStore,
      baseUrl: 'https://mock.local/api/v1',
    );
    final loaded = await restartedRepo.loadProfile();
    expect(loaded.personalInfo.fullName, 'Ananya Karthik');
    expect(loaded.personalInfo.phoneNumber, '9840012345');
    expect(loaded.personalInfo.address, 'Chennai');
    expect(loaded.preferences.language, MomAppLanguage.tamil);

    // Editing display name preserves address/phone/DOB.
    final edited = await restartedRepo.updatePersonalInfo(
      loaded.personalInfo.copyWith(fullName: 'Ananya R'),
    );
    expect(edited.personalInfo.fullName, 'Ananya R');
    expect(edited.personalInfo.phoneNumber, '9840012345');
    expect(edited.personalInfo.address, 'Chennai');
    expect(httpClient.patchCount, 2);
  });

  test('Returning user with completed profile and pregnancy skips setup',
      () async {
    await signUpAndVerifyMom();
    await authController.completeProfileSetup(
      displayName: 'Ananya',
      role: AuthPortalRole.mom,
    );
    await authController.completePregnancySetup();

    final dest = await authController.restoreSession();
    expect(dest, AuthDestination.momDashboard);
  });

  testWidgets('InitialProfileSetupScreen validates required fields & recovers draft',
      (WidgetTester tester) async {
    await signUpAndVerifyMom();

    // Save an incomplete draft to test recovery.
    await profileRepo.saveSetupDraft(
      const MomProfileSetupDraft(
        fullName: 'Priya',
        phoneNumber: '123',
        address: 'Madurai',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: InitialProfileSetupScreen(
          role: AuthPortalRole.mom,
          controller: authController,
          profileRepository: profileRepo,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Draft restored.
    expect(find.text('Priya'), findsOneWidget);
    expect(find.text('Madurai'), findsOneWidget);

    // Submit with invalid phone and missing DOB.
    final saveButton = find.text('Save & Continue');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pump();

    expect(find.text('Date of birth is required.'), findsOneWidget);
    expect(find.text('Please enter a valid phone number.'), findsOneWidget);
  });

  testWidgets('Valid profile submission navigates to PregnancySetupScreen',
      (WidgetTester tester) async {
    await signUpAndVerifyMom();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: InitialProfileSetupScreen(
          role: AuthPortalRole.mom,
          controller: authController,
          profileRepository: profileRepo,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Pick Date of Birth.
    await tester.tap(find.text('Select your date of birth'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Enter valid phone number.
    await tester.enterText(find.byType(TextFormField).at(1), '9840012345');

    final saveButton = find.text('Save & Continue');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(find.byType(PregnancySetupScreen), findsOneWidget);
    expect(authController.currentUser?.profileCompleted, isTrue);
    expect(authController.currentUser?.profileCompletedAt, isNotNull);
  });
}
