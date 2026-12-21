import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/app/localization/app_localizations.dart';
import 'package:momcareai/app/localization/language_selection_screen.dart';
import 'package:momcareai/features/authentication/auth_controller.dart';
import 'package:momcareai/features/authentication/auth_models.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLocaleController.reset();
    AuthController.instance.setLanguage(AuthLanguage.english);
  });

  tearDown(() {
    AppLocaleController.reset();
    AuthController.instance.setLanguage(AuthLanguage.english);
  });

  testWidgets(
      'LanguageSelectionScreen displays English and Tamil cards and switches live',
      (WidgetTester tester) async {
    bool continued = false;
    await tester.pumpWidget(
      ValueListenableBuilder<Locale>(
        valueListenable: AppLocaleController.locale,
        builder: (context, locale, _) {
          return MaterialApp(
            locale: locale,
            supportedLocales: AppLocaleController.supportedLocales,
            localizationsDelegates: [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: LanguageSelectionScreen(
              onContinue: () => continued = true,
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Choose Your Language'), findsOneWidget);
    expect(
      find.text('Select your preferred language for your pregnancy journey.'),
      findsOneWidget,
    );
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Continue in English'), findsOneWidget);
    expect(find.text('தமிழ்'), findsOneWidget);
    expect(find.text('தமிழில் தொடரவும்'), findsOneWidget);

    await tester.tap(find.text('தமிழ்'));
    await tester.pumpAndSettle();

    expect(AppLocaleController.isTamil, isTrue);
    expect(AuthController.instance.language, AuthLanguage.tamil);
    expect(find.text('உங்கள் மொழியைத் தேர்ந்தெடுக்கவும்'), findsOneWidget);
    expect(find.text('தொடரவும்'), findsOneWidget);

    await tester.tap(find.text('தொடரவும்'));
    await tester.pump();
    expect(continued, isTrue);
  });

  testWidgets('MomHomeScreen updates navigation and headers immediately on Tamil switch',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ValueListenableBuilder<Locale>(
        valueListenable: AppLocaleController.locale,
        builder: (context, locale, _) {
          return MaterialApp(
            locale: locale,
            supportedLocales: AppLocaleController.supportedLocales,
            localizationsDelegates: [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const MomHomeScreen(),
          );
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(
      find.textContaining(RegExp(r'^Good (Morning|Afternoon|Evening|Night) Mom!$')),
      findsOneWidget,
    );
    expect(find.text('Home'), findsOneWidget);

    AppLocaleController.setLocale(AppLocaleController.tamil);
    await tester.pumpAndSettle();

    expect(
      find.textContaining(RegExp(r'^(காலை|மதிய|மாலை) வணக்கம் அம்மா!$|^இனிய இரவு அம்மா!$')),
      findsOneWidget,
    );
    expect(find.text('முகப்பு'), findsOneWidget);
    expect(find.text('Home'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
