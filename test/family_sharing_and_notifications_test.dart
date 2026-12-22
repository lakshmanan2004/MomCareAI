import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/app/localization/app_localizations.dart';
import 'package:momcareai/features/mom/family/family_linking_models.dart';
import 'package:momcareai/features/mom/family/family_sharing_screen.dart';
import 'package:momcareai/features/mom/family/family_sharing_store.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';
import 'package:momcareai/features/mom/notifications/notifications_center_screen.dart';
import 'package:momcareai/features/mom/notifications/notifications_store.dart';
import 'package:momcareai/features/mom/profile/mom_profile_repository.dart';
import 'package:momcareai/features/mom/profile/mom_profile_view.dart';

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
    LocalFamilySharingStore.instance.clearAllForTest();
    LocalNotificationsStore.instance.resetMockDataForTest();
    AppLocaleController.setLocale(AppLocaleController.english);
  });

  testWidgets(
    'FamilySharingScreen supports toggles, sensitive confirmation, reset confirmation, and Partner View preview',
    (tester) async {
      await tester.pumpWidget(_wrapTestApp(const FamilySharingScreen()));
      await tester.pumpAndSettle();

      expect(find.text('No partner connected yet'), findsOneWidget);
      expect(find.text('7 of 8 categories enabled'), findsOneWidget);

      // Connect a partner in local store
      LocalFamilySharingStore.instance.setInvitation(
        const FamilyInvitationState(
          partnerName: 'Arjun',
          partnerEmail: 'arjun@example.com',
          relationship: PartnerRelationship.husband,
          status: MockInvitationStatus.accepted,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Arjun'), findsOneWidget);

      // Sensitive Health Records toggle requires confirmation
      final healthRecordsTile = find.text('Health Records');
      await tester.ensureVisible(healthRecordsTile);
      await tester.tap(healthRecordsTile);
      await tester.pumpAndSettle();
      expect(find.text('Enable Health Records Preview?'), findsOneWidget);
      await tester.tap(find.text('Enable'));
      await tester.pumpAndSettle();
      expect(find.text('8 of 8 categories enabled'), findsOneWidget);

      // Reset Preferences with confirmation
      await tester.ensureVisible(find.text('Reset Preferences'));
      await tester.tap(find.text('Reset Preferences'));
      await tester.pumpAndSettle();
      expect(find.text('Reset Sharing Preferences?'), findsOneWidget);
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(find.text('7 of 8 categories enabled'), findsOneWidget);

      // Drag across Mom View -> Partner View -> Health Records (disabled) must NOT appear
      await tester.ensureVisible(find.text('Mom View'));
      await tester.drag(
        find.text('Mom View'),
        tester.getCenter(find.text('Partner View')) -
            tester.getCenter(find.text('Mom View')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Partner View Preview'), findsOneWidget);
      expect(find.text('Baby Development'), findsOneWidget);
      expect(find.text('Health Records'), findsNothing);
    },
  );

  testWidgets(
    'NotificationsCenterScreen supports filters, read/unread, mark all read, delete, clear all, and settings',
    (tester) async {
      await tester.pumpWidget(_wrapTestApp(const NotificationsCenterScreen()));
      await tester.pumpAndSettle();

      expect(find.text('4 Unread'), findsOneWidget);

      // Filter by Appointments (via MomFilterDropdown)
      await tester.tap(find.text('All').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Appointments').last);
      await tester.pumpAndSettle();
      expect(find.text('Checkup Preview Reminder'), findsOneWidget);
      expect(find.text('New Pregnancy Week Milestone'), findsNothing);

      // Mark as Read updates unread count
      await tester.tap(find.text('Mark as Read'));
      await tester.pumpAndSettle();
      expect(find.text('3 Unread'), findsOneWidget);

      // Back to All and Mark All as Read
      await tester.tap(find.text('Appointments').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('All').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark All as Read'));
      await tester.pumpAndSettle();
      expect(find.text('0 Unread'), findsOneWidget);

      // Open Notification Settings
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Notification Settings'), findsOneWidget);
      await tester.tap(find.text('Appointment Updates'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Clear All with confirmation
      await tester.tap(find.text('Clear All'));
      await tester.pumpAndSettle();
      expect(find.text('Clear All Notifications?'), findsOneWidget);
      await tester.tap(find.text('Clear All').last);
      await tester.pumpAndSettle();
      expect(find.text('No notifications yet'), findsOneWidget);
    },
  );

  testWidgets(
    'MomHomeScreen opens NotificationsCenterScreen in dark mode',
    (tester) async {
      await tester.pumpWidget(
        _wrapTestApp(
          const MomHomeScreen(),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('4'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.notifications_none_rounded));
      await tester.pumpAndSettle();
      expect(find.text('4 Unread'), findsOneWidget);
    },
  );

  testWidgets(
    'MomProfileView opens FamilySharingScreen in dark mode & Tamil',
    (tester) async {
      AppLocaleController.setLocale(AppLocaleController.tamil);
      await tester.pumpWidget(
        _wrapTestApp(
          Scaffold(body: MomProfileView(repository: InMemoryMomProfileRepository())),
          locale: AppLocaleController.tamil,
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();
      final familyBtn = find.text('குடும்பப் பகிர்வு');
      await tester.ensureVisible(familyBtn);
      await tester.tap(familyBtn);
      await tester.pumpAndSettle();
      expect(find.text('குடும்பப் பகிர்வு'), findsWidgets);
    },
  );
}
