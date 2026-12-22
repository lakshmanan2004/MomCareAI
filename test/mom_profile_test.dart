import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/app/theme/theme_controller.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';
import 'package:momcareai/features/mom/home/widgets/liquid_glass_bottom_nav.dart';
import 'package:momcareai/features/mom/profile/mom_profile_models.dart';
import 'package:momcareai/features/mom/profile/mom_profile_repository.dart';
import 'package:momcareai/features/mom/profile/mom_profile_view.dart';
import 'package:momcareai/features/portal_selection/portal_selection_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppThemeController.setThemeMode(ThemeMode.light);
    AppLocaleController.reset();
  });

  tearDown(() {
    AppThemeController.setThemeMode(ThemeMode.system);
    AppLocaleController.reset();
  });

  testWidgets(
    'MomProfileView renders overview, partner sharing, preferences, contacts, account & support',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MomProfileView(repository: InMemoryMomProfileRepository()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      expect(find.text('My Profile'), findsOneWidget);
      expect(find.text('Sample Preview'), findsOneWidget);
      expect(find.text('Mom Preview'), findsOneWidget);
      expect(find.text('Partner'), findsOneWidget);
      expect(find.text('Preferences'), findsOneWidget);
      expect(find.text('EN'), findsOneWidget);
      expect(find.text('தமிழ்'), findsOneWidget);
      expect(find.text('Emergency contacts'), findsOneWidget);
      expect(find.text('Account'), findsOneWidget);
      expect(find.text('Support'), findsOneWidget);
      expect(find.text('Log out'), findsOneWidget);
    },
  );

  testWidgets(
    'Editing profile, switching language & appearance, and account deletion error work',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MomProfileView(repository: InMemoryMomProfileRepository()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      // Edit profile via Edit Profile row.
      final editRow = find.text('Edit Profile');
      await tester.ensureVisible(editRow);
      await tester.tap(editRow);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Priya Karthik');
      await tester.enterText(find.byType(TextFormField).at(1), '9840012345');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(find.text('Priya Karthik'), findsOneWidget);

      // Toggle Dark mode in Preferences.
      final darkChip = find.text('Dark');
      await tester.ensureVisible(darkChip);
      await tester.tap(darkChip);
      await tester.pumpAndSettle();
      expect(AppThemeController.themeMode.value, ThemeMode.dark);

      // Toggle Tamil language.
      final tamilChip = find.text('தமிழ்');
      await tester.ensureVisible(tamilChip);
      await tester.tap(tamilChip);
      await tester.pumpAndSettle();

      // Verify account deletion requires typed confirmation and fails closed
      // when this isolated widget test has no authenticated session.
      final deleteRow = find.text('கணக்கை நீக்கு');
      await tester.ensureVisible(deleteRow);
      await tester.tap(deleteRow);
      await tester.pumpAndSettle();
      expect(find.text('What Account Deletion Means'), findsOneWidget);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'DELETE');
      await tester.tap(find.widgetWithText(FilledButton, 'Delete Account'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Account deletion failed'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Verify Sign out (now in Tamil) navigates to PortalSelectionScreen.
      final logoutBtn = find.text('வெளியேறு');
      await tester.ensureVisible(logoutBtn);
      await tester.tap(logoutBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log out').last);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(find.byType(PortalSelectionScreen), findsOneWidget);
    },
  );

  testWidgets('Emergency contacts can be edited and deleted', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MomProfileView(repository: InMemoryMomProfileRepository()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    final editIcon = find.byIcon(Icons.edit_outlined).first;
    await tester.ensureVisible(editIcon);
    await tester.tap(editIcon);
    await tester.pumpAndSettle();

    expect(find.text('Edit emergency contact'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Dr. Meera');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Dr. Meera'), findsOneWidget);

    final deleteIcon = find.byIcon(Icons.delete_outline_rounded).first;
    await tester.ensureVisible(deleteIcon);
    await tester.tap(deleteIcon);
    await tester.pumpAndSettle();

    expect(find.text('Delete contact?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Dr. Meera'), findsNothing);
  });

  testWidgets('MomPregnancyInfo calculates due date and week accurately', (
    WidgetTester tester,
  ) async {
    final lmp = DateTime(2026, 1, 1);
    final due = MomPregnancyInfo.dueDateFromLmp(lmp);
    expect(due, lmp.add(const Duration(days: 280)));

    final info = MomPregnancyInfo(lmpDate: lmp, dueDate: due);
    expect(info.currentWeek(referenceDate: DateTime(2026, 5, 21)), 20);
    expect(
      info.trimesterLabel(referenceDate: DateTime(2026, 5, 21)),
      '2nd Trimester',
    );
  });

  testWidgets('Tapping Profile tab in MomHomeScreen displays MomProfileView', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MomHomeScreen()));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(LiquidGlassBottomNavBar),
        matching: find.byIcon(Icons.person_rounded),
      ),
    );
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byType(MomProfileView), findsOneWidget);
  });
}
