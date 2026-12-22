import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/app/localization/app_localizations.dart';
import 'package:momcareai/features/mom/privacy/privacy_dashboard_screen.dart';
import 'package:momcareai/features/mom/privacy/privacy_security_store.dart';
import 'package:momcareai/features/mom/profile/mom_profile_repository.dart';
import 'package:momcareai/features/mom/profile/mom_profile_view.dart';
import 'package:momcareai/core/network/api_client.dart';

class _PrivacyApiClient implements HttpJsonClient {
  Map<String, dynamic> preferences = {
    'family_sharing': true,
    'profile_visibility': true,
    'notification_preferences': true,
    'personal_info_visibility': false,
  };

  @override
  Future<Map<String, dynamic>> requestJson({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    if (method == 'PATCH' && body != null) {
      preferences = {...preferences, ...body};
    }
    return Map<String, dynamic>.from(preferences);
  }
}

Widget _wrapTestApp(
  Widget child, {
  ThemeMode themeMode = ThemeMode.light,
  Locale locale = AppLocaleController.english,
}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: AppLocaleController.supportedLocales,
    localizationsDelegates: [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    theme: ThemeData.light(useMaterial3: true),
    darkTheme: ThemeData.dark(useMaterial3: true),
    themeMode: themeMode,
    home: child,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocalPrivacySecurityStore.instance.clearAllForTest();
    LocalPrivacySecurityStore.instance.configureForTest(_PrivacyApiClient());
    AppLocaleController.setLocale(AppLocaleController.english);
  });

  testWidgets(
    'PrivacyDashboardScreen opens info screens, toggles sensitive control, resets preferences, and signs out',
    (tester) async {
      await tester.pumpWidget(_wrapTestApp(const PrivacyDashboardScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Privacy Dashboard'), findsOneWidget);
      expect(find.text('Personal Information'), findsOneWidget);
      expect(find.text('Data Privacy'), findsOneWidget);
      expect(find.text('Account Controls'), findsOneWidget);

      // Open Privacy Policy info screen
      await tester.ensureVisible(find.text('Privacy Policy'));
      await tester.tap(find.text('Privacy Policy'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Sample Informational Summary'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Sensitive Personal Information Visibility requires confirmation
      final personalToggle = find.text('Personal Information Visibility');
      await tester.ensureVisible(personalToggle);
      await tester.tap(personalToggle);
      await tester.pumpAndSettle();
      expect(find.text('Enable Personal Info Visibility?'), findsOneWidget);
      await tester.tap(find.text('Enable'));
      await tester.pumpAndSettle();
      expect(
        LocalPrivacySecurityStore.instance.preferences.personalInfoVisibility,
        isTrue,
      );

      // Reset Preferences with confirmation
      await tester.ensureVisible(find.text('Reset Preferences'));
      await tester.tap(find.text('Reset Preferences'));
      await tester.pumpAndSettle();
      expect(find.text('Reset Privacy Preferences?'), findsOneWidget);
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(
        LocalPrivacySecurityStore.instance.preferences.personalInfoVisibility,
        isFalse,
      );

      // Sign Out confirmation invokes the real local-first session cleanup.
      await tester.ensureVisible(find.text('Sign Out'));
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      expect(find.text('Sign Out?'), findsOneWidget);
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Simulated sign-out preview complete'),
        findsNothing,
      );
    },
  );

  testWidgets('DeleteAccountScreen requires explicit typed confirmation', (
    tester,
  ) async {
    await tester.pumpWidget(_wrapTestApp(const DeleteAccountScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete Account'));
    await tester.pumpAndSettle();
    expect(
      find.text('Confirm the warning and type DELETE to continue.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'SecuritySettingsScreen validates password, strength indicator, and show/hide toggles',
    (tester) async {
      await tester.pumpWidget(
        _wrapTestApp(const SecuritySettingsScreen(), themeMode: ThemeMode.dark),
      );
      await tester.pumpAndSettle();

      // Empty validation
      await tester.tap(find.text('Update Password Preview'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter a new password.'), findsOneWidget);
      expect(find.text('Please confirm your password.'), findsOneWidget);

      // Show/Hide toggle works
      await tester.tap(find.byTooltip('Toggle password visibility'));
      await tester.pumpAndSettle();

      // Strong password & mismatch check
      await tester.enterText(
        find.widgetWithText(TextFormField, 'New Password *'),
        'StrongPass1!',
      );
      await tester.pumpAndSettle();
      expect(find.text('Strong'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm Password *'),
        'Mismatch1!',
      );
      await tester.tap(find.text('Update Password Preview'));
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match.'), findsOneWidget);

      // Matching password succeeds with preview confirmation
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm Password *'),
        'StrongPass1!',
      );
      await tester.tap(find.text('Update Password Preview'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Password preview validated locally'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'MomProfileView navigates to PrivacyDashboardScreen in Tamil & dark mode',
    (tester) async {
      AppLocaleController.setLocale(AppLocaleController.tamil);
      await tester.pumpWidget(
        _wrapTestApp(
          Scaffold(
            body: MomProfileView(repository: InMemoryMomProfileRepository()),
          ),
          locale: AppLocaleController.tamil,
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      final privacyRow = find.text('தனியுரிமை & பாதுகாப்பு');
      await tester.ensureVisible(privacyRow);
      await tester.tap(privacyRow);
      await tester.pumpAndSettle();
      expect(find.text('தனியுரிமை முகப்பு'), findsOneWidget);
    },
  );
}
