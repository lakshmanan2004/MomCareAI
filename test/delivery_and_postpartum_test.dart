import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/app/localization/app_localizations.dart';
import 'package:momcareai/features/mom/delivery/delivery_preparation_screen.dart';
import 'package:momcareai/features/mom/delivery/delivery_preparation_store.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';
import 'package:momcareai/features/postpartum/baby_care/baby_care_screen.dart';
import 'package:momcareai/features/postpartum/mom_recovery/mom_recovery_screen.dart';
import 'package:momcareai/features/postpartum/postpartum_dashboard_screen.dart';
import 'package:momcareai/features/postpartum/postpartum_store.dart';
import 'package:momcareai/features/postpartum/vaccination/vaccination_tracker_screen.dart';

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
    LocalDeliveryPreparationStore.instance.resetForTest();
    LocalPostpartumStore.instance.resetForTest();
    AppLocaleController.setLocale(AppLocaleController.english);
  });

  testWidgets(
    'DeliveryPreparationScreen supports checklists, birth plan, and emergency contacts CRUD',
    (tester) async {
      await tester.pumpWidget(_wrapTestApp(const DeliveryPreparationScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Delivery Preparation: 0%'), findsOneWidget);
      expect(find.text('Hospital Bag Checklist'), findsOneWidget);
      expect(find.text('Important Documents'), findsOneWidget);

      // Toggle first item -> progress updates
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      expect(find.text('Delivery Preparation: 0%'), findsNothing);

      // Save Birth Plan
      final hospitalField =
          find.widgetWithText(TextField, 'Preferred Delivery Hospital');
      await tester.ensureVisible(hospitalField);
      await tester.pumpAndSettle();
      await tester.enterText(hospitalField, 'Lotus Hospital');
      await tester.ensureVisible(find.text('Save Birth Plan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Birth Plan'));
      await tester.pumpAndSettle();
      expect(
        LocalDeliveryPreparationStore.instance.birthPlan.preferredHospital,
        'Lotus Hospital',
      );

      // Add Emergency Contact
      await tester.ensureVisible(find.text('Add Contact'));
      await tester.tap(find.text('Add Contact'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Contact Name *'),
        'Karthik',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Relationship *'),
        'Husband',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Phone Number *'),
        '9840012345',
      );
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Karthik (Husband)'), findsOneWidget);
    },
  );

  testWidgets(
    'PostpartumDashboardScreen navigates to Mom Recovery, Baby Care, and Vaccination Tracker',
    (tester) async {
      await tester.pumpWidget(
        _wrapTestApp(
          const PostpartumDashboardScreen(),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mom Recovery'), findsOneWidget);
      expect(find.text('Baby Care'), findsOneWidget);
      expect(find.text('Vaccination Tracker'), findsOneWidget);

      // Open Mom Recovery
      await tester.tap(find.text('Mom Recovery'));
      await tester.pumpAndSettle();
      expect(find.byType(MomRecoveryScreen), findsOneWidget);
      await tester.ensureVisible(find.text('Save Check-In'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Check-In'));
      await tester.pumpAndSettle();
      expect(LocalPostpartumStore.instance.checkIns.length, 1);

      Navigator.of(tester.element(find.byType(MomRecoveryScreen))).pop();
      await tester.pumpAndSettle();

      // Open Baby Care
      await tester.tap(find.text('Baby Care'));
      await tester.pumpAndSettle();
      expect(find.byType(BabyCareScreen), findsOneWidget);
      await tester.tap(find.text('Add Record'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Details *'),
        '15 min feeding',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.textContaining('15 min feeding'), findsOneWidget);

      Navigator.of(tester.element(find.byType(BabyCareScreen))).pop();
      await tester.pumpAndSettle();

      // Open Vaccination Tracker
      await tester.tap(find.text('Vaccination Tracker'));
      await tester.pumpAndSettle();
      expect(find.byType(VaccinationTrackerScreen), findsOneWidget);
      expect(
        find.text('Sample Entry: Newborn Immunization Check'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'MomHomeScreen opens DeliveryPreparationScreen and PostpartumDashboardScreen in Tamil',
    (tester) async {
      AppLocaleController.setLocale(AppLocaleController.tamil);
      await tester.pumpWidget(
        _wrapTestApp(
          const MomHomeScreen(),
          locale: AppLocaleController.tamil,
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      final deliveryCard = find.text('பிரசவ தயாரிப்பு');
      await tester.ensureVisible(deliveryCard);
      await tester.tap(deliveryCard);
      await tester.pumpAndSettle();
      expect(find.byType(DeliveryPreparationScreen), findsOneWidget);

      Navigator.of(
        tester.element(find.byType(DeliveryPreparationScreen)),
      ).pop();
      await tester.pumpAndSettle();

      final postpartumCard = find.text('பிரசவத்திற்குப் பிந்தைய பராமரிப்பு');
      await tester.ensureVisible(postpartumCard);
      await tester.tap(postpartumCard);
      await tester.pumpAndSettle();
      expect(find.byType(PostpartumDashboardScreen), findsOneWidget);
    },
  );
}
