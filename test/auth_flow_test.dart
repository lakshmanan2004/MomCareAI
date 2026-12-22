import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/core/security/token_storage.dart';
import 'package:momcareai/features/authentication/auth_controller.dart';
import 'package:momcareai/features/authentication/auth_models.dart';
import 'package:momcareai/features/authentication/auth_repository.dart';
import 'package:momcareai/features/authentication/auth_strings.dart';
import 'package:momcareai/features/authentication/auth_validators.dart';
import 'package:momcareai/features/authentication/backend_auth_api.dart';
import 'package:momcareai/features/authentication/email_verification_screen.dart';
import 'package:momcareai/features/authentication/firebase_auth_gateway.dart';
import 'package:momcareai/features/authentication/forgot_password_screen.dart';
import 'package:momcareai/features/authentication/initial_profile_setup_screen.dart';
import 'package:momcareai/features/authentication/login_screen.dart';
import 'package:momcareai/features/authentication/signup_screen.dart';
import 'package:momcareai/features/mom/family/family_sharing_store.dart';
import 'package:momcareai/features/mom/baby/baby_names_screen.dart';
import 'package:momcareai/features/mom/health/health_tracking_store.dart';

class MockFirebaseAuthGateway implements FirebaseAuthGateway {
  bool emailExists = false;
  bool invalidCredentials = false;
  bool networkError = false;
  bool isVerified = false;
  bool expiredSession = false;
  int resetCalls = 0;
  int verificationSendCalls = 0;

  @override
  Future<AuthTokens> signUpWithEmailPassword({
    required String email,
    required String password,
    required String displayName,
  }) async {
    if (networkError) {
      throw const AuthException(
        message: 'Unable to reach the server.',
        code: 'NETWORK_UNAVAILABLE',
        isNetworkError: true,
      );
    }
    if (emailExists) {
      throw const AuthException(
        message: 'An account with this email already exists.',
        code: 'EMAIL_EXISTS',
      );
    }
    return AuthTokens(
      uid: 'uid_123',
      email: email,
      idToken: 'id_token_123',
      refreshToken: 'refresh_token_123',
      expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch + 3600000,
      emailVerified: isVerified,
      displayName: displayName,
    );
  }

  @override
  Future<AuthTokens> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    if (networkError) {
      throw const AuthException(
        message: 'Unable to reach the server.',
        code: 'NETWORK_UNAVAILABLE',
        isNetworkError: true,
      );
    }
    if (invalidCredentials) {
      throw const AuthException(
        message: 'Invalid email or password.',
        code: 'INVALID_CREDENTIALS',
      );
    }
    return AuthTokens(
      uid: 'uid_123',
      email: email,
      idToken: 'id_token_123',
      refreshToken: 'refresh_token_123',
      expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch + 3600000,
      emailVerified: isVerified,
      displayName: 'Ananya',
    );
  }

  @override
  Future<AuthTokens> refreshIdToken({required String refreshToken}) async {
    if (expiredSession) {
      throw const AuthException(
        message: 'Your session has expired.',
        code: 'TOKEN_EXPIRED',
        isExpiredSession: true,
      );
    }
    return AuthTokens(
      uid: 'uid_123',
      email: 'mom@example.com',
      idToken: 'id_token_refreshed',
      refreshToken: refreshToken,
      expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch + 3600000,
      emailVerified: isVerified,
      displayName: 'Ananya',
    );
  }

  @override
  Future<AuthTokens> lookupAccount({
    required String idToken,
    required String refreshToken,
    required int expiresAtEpochMs,
  }) async {
    if (expiredSession) {
      throw const AuthException(
        message: 'Your session has expired.',
        code: 'TOKEN_EXPIRED',
        isExpiredSession: true,
      );
    }
    return AuthTokens(
      uid: 'uid_123',
      email: 'mom@example.com',
      idToken: idToken,
      refreshToken: refreshToken,
      expiresAtEpochMs: expiresAtEpochMs,
      emailVerified: isVerified,
      displayName: 'Ananya',
    );
  }

  @override
  Future<void> sendEmailVerification({required String idToken}) async {
    verificationSendCalls++;
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    if (networkError) {
      throw const AuthException(
        message: 'Unable to reach the server.',
        code: 'NETWORK_UNAVAILABLE',
        isNetworkError: true,
      );
    }
    resetCalls++;
  }

  @override
  Future<void> signOut() async {}
}

class MockBackendAuthApi implements BackendAuthApi {
  @override
  Future<void> completePregnancySetup({required String idToken}) async {
    final current = profile;
    if (current == null) throw StateError('Missing profile');
    profile = BackendProfileRecord(
      uid: current.uid,
      email: current.email,
      displayName: current.displayName,
      role: current.role,
      pregnancySetupCompleted: true,
    );
  }


  BackendProfileRecord? profile;
  int sendVerificationCalls = 0;
  String deliveryMethod = 'smtp';
  String? verificationLink;
  Completer<void>? logoutStarted;
  Completer<void>? logoutCompletion;

  @override
  Future<Map<String, dynamic>> getAuthMe({required String idToken}) async {
    return {'success': true};
  }

  @override
  Future<BackendProfileRecord?> getUserProfile({
    required String idToken,
  }) async {
    return profile;
  }

  @override
  Future<BackendProfileRecord> createUserProfile({
    required String idToken,
    required String displayName,
    required AuthPortalRole role,
    String? phoneNumber,
  }) async {
    profile = BackendProfileRecord(
      uid: 'uid_123',
      email: 'mom@example.com',
      displayName: displayName,
      role: role,
    );
    return profile!;
  }

  @override
  Future<VerificationStatusResult> getVerificationStatus({
    required String idToken,
  }) async {
    return VerificationStatusResult(
      uid: 'uid_123',
      email: 'mom@example.com',
      emailVerified: profile != null,
    );
  }

  @override
  Future<VerificationSendResult> sendVerificationEmail({
    required String idToken,
  }) async {
    sendVerificationCalls++;
    return VerificationSendResult(
      success: true,
      message: deliveryMethod == 'dev_link'
          ? 'Email delivery is not configured. Open the development verification link to verify your email, then refresh your Firebase ID token.'
          : 'Verification email sent successfully.',
      email: 'mom@example.com',
      emailVerified: false,
      deliveryMethod: deliveryMethod,
      verificationLink: verificationLink,
    );
  }

  @override
  Future<VerificationRefreshResult> refreshVerificationStatus({
    required String idToken,
  }) async {
    final verified = profile != null;
    return VerificationRefreshResult(
      success: verified,
      message: verified ? 'Verified' : 'Pending',
      emailVerified: verified,
      tokenEmailVerified: verified,
      tokenRefreshed: verified,
    );
  }

  @override
  Future<void> verifyPortalAuthorization({
    required String idToken,
    required AuthPortalRole role,
  }) async {}

  @override
  Future<void> logout({required String idToken}) async {
    if (logoutStarted != null && !logoutStarted!.isCompleted) {
      logoutStarted!.complete();
    }
    await logoutCompletion?.future;
  }
}

void main() {
  late MockFirebaseAuthGateway firebaseGateway;
  late MockBackendAuthApi backendApi;
  late InMemoryTokenStorage tokenStorage;
  late AuthController controller;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLocaleController.reset();
    firebaseGateway = MockFirebaseAuthGateway();
    backendApi = MockBackendAuthApi();
    tokenStorage = InMemoryTokenStorage();
    controller = AuthController(
      repository: AuthRepository(
        firebaseGateway: firebaseGateway,
        backendApi: backendApi,
        tokenStorage: tokenStorage,
      ),
    );
  });

  tearDown(() {
    AppLocaleController.reset();
  });

  group('AuthValidators', () {
    final strings = AuthStrings.fromLanguage(AuthLanguage.english);

    test('validates strong passwords and confirmation match', () {
      expect(AuthValidators.validateStrongPassword('', strings), isNotNull);
      expect(
        AuthValidators.validateStrongPassword('short', strings),
        isNotNull,
      );
      expect(
        AuthValidators.validateStrongPassword('alllowercase1', strings),
        isNotNull,
      );
      expect(
        AuthValidators.validateStrongPassword('ValidPass1', strings),
        isNull,
      );
      expect(
        AuthValidators.validateConfirmPassword(
          'Mismatch1',
          'ValidPass1',
          strings,
        ),
        isNotNull,
      );
      expect(
        AuthValidators.validateConfirmPassword(
          'ValidPass1',
          'ValidPass1',
          strings,
        ),
        isNull,
      );
    });
  });

  group('AuthController & AuthRepository (Mocked)', () {
    test(
      'recent authentication refreshes only the active account session',
      () async {
        await controller.login(
          email: 'mom@example.com',
          password: 'ValidPassword1',
          selectedRole: AuthPortalRole.mom,
          rememberMe: true,
        );

        await controller.reauthenticate(password: 'ValidPassword1');

        final saved = await tokenStorage.readSession();
        expect(saved?.uid, 'uid_123');
        expect(saved?.idToken, 'id_token_123');
        expect(controller.currentUser?.uid, 'uid_123');
      },
    );

    test('successful registration creates profile and routes to email verification', () async {
      final dest = await controller.signUp(
        fullName: 'Ananya',
        email: 'mom@example.com',
        password: 'ValidPassword1',
        selectedRole: AuthPortalRole.mom,
      );

      expect(dest, AuthDestination.emailVerification);
      expect(controller.currentUser?.emailVerified, isFalse);
      expect(backendApi.sendVerificationCalls, 1);
    });

    test('duplicate email throws EMAIL_EXISTS', () async {
      firebaseGateway.emailExists = true;
      await expectLater(
        controller.signUp(
          fullName: 'Ananya',
          email: 'mom@example.com',
          password: 'ValidPassword1',
          selectedRole: AuthPortalRole.mom,
        ),
        throwsA(
          isA<AuthException>().having((e) => e.code, 'code', 'EMAIL_EXISTS'),
        ),
      );
    });

    test(
      'login with unverified email restricts to emailVerification',
      () async {
        firebaseGateway.isVerified = false;
        backendApi.profile = const BackendProfileRecord(
          uid: 'uid_123',
          email: 'mom@example.com',
          displayName: 'Ananya',
          role: AuthPortalRole.mom,
        );

        final dest = await controller.login(
          email: 'mom@example.com',
          password: 'ValidPassword1',
          selectedRole: AuthPortalRole.mom,
          rememberMe: true,
        );

        expect(dest, AuthDestination.emailVerification);
      },
    );

    test(
      'login with verified Mom routes to pregnancySetup until completed',
      () async {
        firebaseGateway.isVerified = true;
        backendApi.profile = const BackendProfileRecord(
          uid: 'uid_123',
          email: 'mom@example.com',
          displayName: 'Ananya',
          role: AuthPortalRole.mom,
        );

        final dest = await controller.login(
          email: 'mom@example.com',
          password: 'ValidPassword1',
          selectedRole: AuthPortalRole.mom,
          rememberMe: true,
        );
        expect(dest, AuthDestination.pregnancySetup);

        final afterPregnancy = await controller.completePregnancySetup();
        expect(afterPregnancy, AuthDestination.momDashboard);
        final nextLogin = await controller.login(
          email: 'mom@example.com',
          password: 'ValidPassword1',
          selectedRole: AuthPortalRole.mom,
          rememberMe: true,
        );
        expect(nextLogin, AuthDestination.momDashboard);
      },
    );

    test('invalid credentials throws INVALID_CREDENTIALS', () async {
      firebaseGateway.invalidCredentials = true;
      await expectLater(
        controller.login(
          email: 'mom@example.com',
          password: 'WrongPassword',
          selectedRole: AuthPortalRole.mom,
          rememberMe: false,
        ),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            'INVALID_CREDENTIALS',
          ),
        ),
      );
    });

    test(
      'session restoration refreshes expired token and restores dashboard',
      () async {
        firebaseGateway.isVerified = true;
        backendApi.profile = const BackendProfileRecord(
          uid: 'uid_123',
          email: 'mom@example.com',
          displayName: 'Ananya',
          role: AuthPortalRole.mom,
        );
        await tokenStorage.saveSession(
          PersistedAuthSession(
            uid: 'uid_123',
            email: 'mom@example.com',
            idToken: 'old_token',
            refreshToken: 'refresh_token_123',
            expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch - 5000,
            emailVerified: true,
            rememberMe: true,
            role: 'mom',
            displayName: 'Ananya',
            profileCompleted: true,
            pregnancySetupCompleted: true,
          ),
        );

        final dest = await controller.restoreSession();
        expect(dest, AuthDestination.momDashboard);
        expect(controller.isAuthenticated, isTrue);
      },
    );

    test('logout clears stored session and auth state', () async {
      firebaseGateway.isVerified = true;
      await controller.login(
        email: 'mom@example.com',
        password: 'ValidPassword1',
        selectedRole: AuthPortalRole.mom,
        rememberMe: true,
      );
      expect(controller.isAuthenticated, isTrue);

      await controller.logout();
      expect(controller.isAuthenticated, isFalse);
      expect(await tokenStorage.readSession(), isNull);
    });

    test('local session storage exposes non-remembered session to API clients', () async {
      final authStorage = LocalAuthTokenStorage(
        fileName:
            'momcare_auth_test_${DateTime.now().microsecondsSinceEpoch}.json',
      );
      final apiClientStorage = LocalAuthTokenStorage(
        fileName:
            'momcare_api_test_${DateTime.now().microsecondsSinceEpoch}.json',
      );
      final session = PersistedAuthSession(
        uid: 'mom-a-uid',
        email: 'mom-a@example.test',
        idToken: 'session-only-id-token',
        refreshToken: 'session-only-refresh-token',
        expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch + 3600000,
        emailVerified: true,
        rememberMe: false,
        role: 'mom',
      );

      await authStorage.saveSession(session);

      expect((await apiClientStorage.readSession())?.uid, 'mom-a-uid');
      expect(
        File(
          '${Directory.systemTemp.path}${Platform.pathSeparator}${authStorage.fileName}',
        ).existsSync(),
        isFalse,
      );
      await apiClientStorage.clearSession();
      expect(await authStorage.readSession(), isNull);
    });

    test(
      'logout clears health data before waiting for backend revocation',
      () async {
        firebaseGateway.isVerified = true;
        await controller.login(
          email: 'mom@example.com',
          password: 'ValidPassword1',
          selectedRole: AuthPortalRole.mom,
          rememberMe: true,
        );
        final store = LocalHealthTrackingStore.instance;
        store.addVitalReading(
          VitalReadingEntry(
            id: 'mom-a-vital',
            kind: VitalKind.weight,
            value: '72',
            unit: 'kg',
            recordedAt: DateTime(2026, 12, 17),
          ),
        );
        LocalFamilySharingStore.instance.updatePermissions(
          const FamilySharingPermissions(healthRecords: true),
        );
        LocalBabyNamesStore.instance.addCustomName(
          name: 'Mom A private choice',
          meaning: 'private',
          gender: BabyNameGender.unisex,
        );
        backendApi.logoutStarted = Completer<void>();
        backendApi.logoutCompletion = Completer<void>();

        final logout = controller.logout();
        await backendApi.logoutStarted!.future;
        await logout;

        expect(controller.currentUser, isNull);
        expect(store.vitalReadings, isEmpty);
        expect(
          LocalFamilySharingStore.instance.permissions.healthRecords,
          isFalse,
        );
        expect(
          LocalBabyNamesStore.instance.names.where((name) => name.isCustom),
          isEmpty,
        );
        expect(backendApi.logoutCompletion!.isCompleted, isFalse);

        backendApi.logoutCompletion!.complete();
        expect(await tokenStorage.readSession(), isNull);
      },
    );

    test('network failure surfaces user-friendly AuthException', () async {
      firebaseGateway.networkError = true;
      await expectLater(
        controller.login(
          email: 'mom@example.com',
          password: 'ValidPassword1',
          selectedRole: AuthPortalRole.mom,
          rememberMe: false,
        ),
        throwsA(
          isA<AuthException>().having((e) => e.isNetworkError, 'network', true),
        ),
      );
    });
  });

  group('Auth Screens Widget Tests', () {
    testWidgets('LoginScreen validates inputs and switches to Tamil', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(role: AuthPortalRole.mom, controller: controller),
        ),
      );

      await tester.tap(find.text('Sign In').last);
      await tester.pump();
      expect(find.text('Email address is required.'), findsOneWidget);
      expect(find.text('Password is required.'), findsOneWidget);

      await tester.tap(find.text('தமிழ்'));
      await tester.pump();
      expect(find.text('மீண்டும் வருக'), findsOneWidget);
    });

    testWidgets('Tamil layout does not overflow on narrow 360px phone screen', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      controller.setLanguage(AuthLanguage.tamil);
      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(role: AuthPortalRole.mom, controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('மீண்டும் வருக'), findsOneWidget);
    });

    testWidgets(
      'SignUpScreen navigates to EmailVerificationScreen on success',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: SignUpScreen(
              role: AuthPortalRole.mom,
              controller: controller,
            ),
          ),
        );

        await tester.enterText(find.byType(TextFormField).at(0), 'Ananya');
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'mom@example.com',
        );
        await tester.enterText(
          find.byType(TextFormField).at(2),
          'ValidPassword1',
        );
        await tester.enterText(
          find.byType(TextFormField).at(3),
          'ValidPassword1',
        );
        await tester.tap(find.byType(Checkbox));
        await tester.pump();

        await tester.ensureVisible(find.text('Create Account').last);
        await tester.tap(find.text('Create Account').last);
        await tester.pumpAndSettle();

        expect(find.byType(EmailVerificationScreen), findsOneWidget);
      },
    );

    testWidgets(
      'EmailVerificationScreen pending state, 60s resend cooldown, app-resume detection, and Continue navigation',
      (WidgetTester tester) async {
        await controller.signUp(
          fullName: 'Ananya',
          email: 'mom@example.com',
          password: 'ValidPassword1',
          selectedRole: AuthPortalRole.mom,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: EmailVerificationScreen(
              role: AuthPortalRole.mom,
              controller: controller,
            ),
          ),
        );

        // Pending state shows clean UI without Refresh Status, Continue, or Sign Out buttons.
        expect(find.text('Check your email'), findsOneWidget);
        expect(find.text('mom@example.com'), findsOneWidget);
        expect(find.text('Resend email'), findsOneWidget);
        expect(find.text('Change email address'), findsOneWidget);
        expect(find.text('Refresh Verification Status'), findsNothing);
        expect(find.text('Continue'), findsNothing);
        expect(find.text('Sign Out'), findsNothing);

        // Tap Resend email -> starts 60s cooldown and prevents duplicate calls.
        await tester.tap(find.text('Resend email'));
        await tester.pump();
        expect(backendApi.sendVerificationCalls, 2);
        expect(find.text('Resend email in 60s'), findsOneWidget);

        await tester.tap(find.text('Resend email in 60s'));
        await tester.pump();
        expect(backendApi.sendVerificationCalls, 2);

        // Advance 60s to verify cooldown completes.
        await tester.pump(const Duration(seconds: 60));
        expect(find.text('Resend email'), findsOneWidget);

        // Verify externally and resume app -> automatically detects verification.
        firebaseGateway.isVerified = true;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        expect(find.text('Email verified'), findsOneWidget);
        expect(find.text('Resend email'), findsNothing);
        expect(find.text('Change email address'), findsNothing);
        expect(find.text('Continue'), findsOneWidget);

        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(find.byType(InitialProfileSetupScreen), findsOneWidget);
      },
    );

    testWidgets(
      'EmailVerificationScreen triggers Firebase fallback on dev_link, never displays verification link, and supports Tamil dark mode',
      (WidgetTester tester) async {
        const devUrl =
            'https://momcareai-6b983.firebaseapp.com/__/auth/action?mode=verifyEmail&oobCode=test';
        backendApi.deliveryMethod = 'dev_link';
        backendApi.verificationLink = devUrl;

        await controller.signUp(
          fullName: 'Ananya',
          email: 'mom@example.com',
          password: 'ValidPassword1',
          selectedRole: AuthPortalRole.mom,
        );
        expect(firebaseGateway.verificationSendCalls, 1);

        await tester.pumpWidget(
          MaterialApp(
            themeMode: ThemeMode.dark,
            darkTheme: ThemeData.dark(),
            home: EmailVerificationScreen(
              role: AuthPortalRole.mom,
              controller: controller,
            ),
          ),
        );

        await tester.tap(find.text('Resend email'));
        await tester.pumpAndSettle();

        expect(firebaseGateway.verificationSendCalls, 2);
        expect(find.text('Development Verification Link'), findsNothing);
        expect(find.text(devUrl), findsNothing);
        expect(find.text('Copy Link'), findsNothing);
        expect(
          find.text('Verification email sent. Please check your inbox.'),
          findsOneWidget,
        );

        // Switch to Tamil and verify localized copy renders cleanly.
        controller.setLanguage(AuthLanguage.tamil);
        await tester.pump();
        expect(find.text('உங்கள் மின்னஞ்சலைப் பாருங்கள்'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ForgotPasswordScreen sends reset link and shows confirmation',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: ForgotPasswordScreen(
              role: AuthPortalRole.dad,
              controller: controller,
            ),
          ),
        );

        await tester.enterText(
          find.byType(TextFormField).first,
          'dad@example.com',
        );
        await tester.tap(find.text('Send Reset Link'));
        await tester.pumpAndSettle();

        expect(firebaseGateway.resetCalls, 1);
        expect(
          find.text('Password reset email sent. Please check your inbox.'),
          findsOneWidget,
        );
      },
    );
  });
}
