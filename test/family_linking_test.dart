import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/app/localization/app_localizations.dart';
import 'package:momcareai/features/mom/family/family_linking_screen.dart';
import 'package:momcareai/features/mom/family/invite_partner_screen.dart';
import 'package:momcareai/features/mom/profile/mom_profile_repository.dart';
import 'package:momcareai/features/mom/profile/mom_profile_view.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLocaleController.reset();
  });

  tearDown(() {
    AppLocaleController.reset();
  });

  testWidgets('MomProfileView Manage button opens FamilyLinkingScreen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MomProfileView(repository: InMemoryMomProfileRepository())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(find.text('Share with partner'), findsNothing);
    expect(find.text('Invite Partner'), findsAtLeastNWidgets(1));

    final manageBtn = find.text('Manage');
    await tester.ensureVisible(manageBtn);
    await tester.tap(manageBtn);
    await tester.pumpAndSettle();

    expect(find.byType(FamilyLinkingScreen), findsOneWidget);
    expect(find.text('Your Pregnancy Journey, Together'), findsOneWidget);
    expect(find.text('Not Connected'), findsAtLeastNWidgets(1));
    expect(find.text('Invite Partner'), findsOneWidget);
  });

  testWidgets(
      'InvitePartnerScreen validates, sends mock invitation, and supports status changes & sharing toggles',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: FamilyLinkingScreen(
          momName: 'Ananya',
          momEmail: 'ananya@example.com',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Invite Partner'));
    await tester.pumpAndSettle();
    expect(find.byType(InvitePartnerScreen), findsOneWidget);

    // Validation errors on empty submit.
    await tester.tap(find.text('Send Invitation'));
    await tester.pump();
    expect(find.text("Partner's name is required."), findsOneWidget);
    expect(find.text('Please enter a valid email address.'), findsOneWidget);
    expect(find.text('Please select a relationship.'), findsOneWidget);

    // Fill valid partner details & submit.
    await tester.enterText(find.byType(TextFormField).at(0), 'Karthik');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'karthik@example.com',
    );
    await tester.tap(find.text('Husband'));
    await tester.pump();

    await tester.ensureVisible(find.text('Send Invitation'));
    await tester.tap(find.text('Send Invitation'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Invitation saved! Ask Dad to sign in with this verified email to accept (valid for 7 days).',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Return to Family Overview'));
    await tester.pumpAndSettle();

    expect(find.byType(FamilyLinkingScreen), findsOneWidget);
    expect(find.text('Invitation Pending'), findsOneWidget);
    expect(find.text('Karthik'), findsOneWidget);

    // Simulate Accept -> Connected.
    await tester.ensureVisible(find.text('Simulate Accept'));
    await tester.tap(find.text('Simulate Accept'));
    await tester.pumpAndSettle();
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Invitation Accepted'), findsOneWidget);

    // Toggle Family Sharing Preview switch.
    final firstSwitch = find.byType(Switch).first;
    await tester.ensureVisible(firstSwitch);
    await tester.tap(firstSwitch);
    await tester.pump();
    expect(
      find.text('Preview preferences only — not synchronized or shared.'),
      findsOneWidget,
    );
  });

  testWidgets('Supports Dark Mode and Tamil localization without overflow',
      (WidgetTester tester) async {
    AppLocaleController.setLocale(AppLocaleController.tamil);

    await tester.pumpWidget(
      MaterialApp(
        locale: AppLocaleController.tamil,
        supportedLocales: AppLocaleController.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        theme: ThemeData.dark(useMaterial3: true),
        home: const FamilyLinkingScreen(
          momName: 'Ananya',
          momEmail: 'ananya@example.com',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('உங்கள் கர்ப்பப் பயணம், ஒன்றாக'), findsOneWidget);
    expect(find.text('துணையை அழைக்கவும்'), findsOneWidget);
  });
}
