import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/core/security/token_storage.dart';
import 'package:momcareai/features/authentication/auth_controller.dart';
import 'package:momcareai/features/authentication/auth_repository.dart';
import 'package:momcareai/features/authentication/backend_auth_api.dart';
import 'package:momcareai/features/authentication/firebase_auth_gateway.dart';
import 'package:momcareai/features/onboarding/onboarding_screen.dart';
import 'package:momcareai/features/onboarding/onboarding_storage.dart';
import 'package:momcareai/features/portal_selection/portal_selection_screen.dart';
import 'package:momcareai/features/splash/splash_screen.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppLocaleController.reset();
    await OnboardingStorage.reset();
  });

  tearDown(() async {
    AppLocaleController.reset();
    await OnboardingStorage.reset();
  });

  testWidgets('Onboarding displays 3 pages, supports swipe, Back, Next and Get Started',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: OnboardingScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // Page 1
    expect(find.text('Your Journey, Our Care'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    // Swipe to Page 2
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 800);
    await tester.pumpAndSettle();
    expect(find.text('Care for Every Little Moment'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);

    // Tap Back to return to Page 1
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Your Journey, Our Care'), findsOneWidget);

    // Tap Next twice to reach Page 3
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Care for Every Little Moment'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Together Through Every Step'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    // Tap Get Started -> navigates to PortalSelectionScreen and persists completion
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.byType(PortalSelectionScreen), findsOneWidget);
    expect(await OnboardingStorage.isCompleted(), isTrue);
  });

  testWidgets('Skip navigates to PortalSelectionScreen and marks onboarding completed',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: OnboardingScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.byType(PortalSelectionScreen), findsOneWidget);
    expect(await OnboardingStorage.isCompleted(), isTrue);
  });

  testWidgets('SplashScreen skips onboarding when already completed',
      (WidgetTester tester) async {
    await OnboardingStorage.markCompleted();
    final isolatedAuthController = AuthController(
      repository: AuthRepository(
        firebaseGateway: LocalFirebaseAuthGateway(),
        backendApi: LocalBackendAuthApi(),
        tokenStorage: InMemoryTokenStorage(),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(authController: isolatedAuthController),
      ),
    );

    // Advance past the 2600ms splash hold + 550ms route transition.
    await tester.pump(const Duration(milliseconds: 2700));
    await tester.pumpAndSettle();

    expect(find.byType(PortalSelectionScreen), findsOneWidget);
  });
}
