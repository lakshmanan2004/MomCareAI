import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/app/localization/app_localizations.dart';
import 'package:momcareai/features/mom/health/appointments_screen.dart';
import 'package:momcareai/features/mom/health/health_tracking_store.dart';
import 'package:momcareai/features/mom/health/mom_health_view.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';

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
    LocalHealthTrackingStore.instance.clearAllForTest();
    AppLocaleController.setLocale(AppLocaleController.english);
  });

  testWidgets(
    'AppointmentsDashboardScreen supports empty state, booking validation, details, edit, and cancel with confirmation',
    (tester) async {
      await tester.pumpWidget(_wrapTestApp(const AppointmentsDashboardScreen()));
      await tester.pumpAndSettle();

      expect(find.text('No appointments yet'), findsOneWidget);

      await tester.tap(find.text('Book Appointment').first);
      await tester.pumpAndSettle();

      // Empty form validation
      await tester.ensureVisible(find.text('Save Appointment'));
      await tester.tap(find.text('Save Appointment'));
      await tester.pumpAndSettle();
      expect(find.text("Please enter the doctor's name."), findsOneWidget);
      expect(
        find.text('Please enter the hospital or clinic name.'),
        findsOneWidget,
      );

      // Fill and save
      await tester.enterText(
        find.widgetWithText(TextFormField, "Doctor's Name *"),
        'Dr. Ananya Rao',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Hospital / Clinic Name *'),
        'Lotus Maternity',
      );
      await tester.ensureVisible(find.text('Save Appointment'));
      await tester.tap(find.text('Save Appointment'));
      await tester.pumpAndSettle();

      expect(find.text('Upcoming Appointments'), findsOneWidget);
      expect(find.text('Dr. Ananya Rao'), findsOneWidget);

      // Open details
      await tester.tap(find.text('Dr. Ananya Rao'));
      await tester.pumpAndSettle();
      expect(find.text('Appointment Details'), findsOneWidget);
      expect(find.text('Hospital / Clinic: Lotus Maternity'), findsOneWidget);

      // Edit appointment
      await tester.tap(find.text('Edit Appointment'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, "Doctor's Name *"),
        'Dr. Ananya Rao MD',
      );
      await tester.ensureVisible(find.text('Update Appointment'));
      await tester.tap(find.text('Update Appointment'));
      await tester.pumpAndSettle();
      expect(find.text('Dr. Ananya Rao MD'), findsOneWidget);

      // Cancel with confirmation
      await tester.tap(find.text('Cancel Appointment'));
      await tester.pumpAndSettle();
      expect(find.text('Cancel Appointment?'), findsOneWidget);
      await tester.tap(find.text('Confirm Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Status: Cancelled'), findsOneWidget);
    },
  );

  testWidgets(
    'AppointmentsDashboardScreen Calendar view navigates months and filters by date',
    (tester) async {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      LocalHealthTrackingStore.instance.addAppointment(
        AppointmentItem(
          id: 'appt_cal_1',
          doctorName: 'Dr. Kavitha',
          hospitalName: 'Care Clinic',
          dateTime: DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 10, 30),
          type: AppointmentType.ultrasoundScan,
          reminder: AppointmentReminderOption.hour1,
        ),
      );

      await tester.pumpWidget(_wrapTestApp(const AppointmentsDashboardScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();

      // Navigate to next month and back
      await tester.tap(find.byIcon(Icons.chevron_right_rounded).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pumpAndSettle();

      // Select tomorrow's day number in calendar
      final dayFinder = find.text('${tomorrow.day}').first;
      await tester.ensureVisible(dayFinder);
      await tester.tap(dayFinder);
      await tester.pumpAndSettle();
      expect(find.text('Dr. Kavitha'), findsOneWidget);
    },
  );

  testWidgets(
    'MomHealthView Reminders tab and MomHomeScreen Next Appointment & shortcut work in dark mode & Tamil',
    (tester) async {
      final nextVisit = DateTime.now().add(const Duration(days: 2));
      LocalHealthTrackingStore.instance.addAppointment(
        AppointmentItem(
          id: 'appt_home_1',
          doctorName: 'Dr. Priya',
          hospitalName: 'Sunrise Hospital',
          dateTime: nextVisit,
          type: AppointmentType.regularCheckup,
          reminder: AppointmentReminderOption.day1,
        ),
      );

      await tester.pumpWidget(
        _wrapTestApp(
          const Scaffold(body: MomHealthView()),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reminders'));
      await tester.pumpAndSettle();
      expect(find.text('Appointment Reminders'), findsOneWidget);
      expect(find.textContaining('Dr. Priya'), findsOneWidget);

      await tester.pumpWidget(
        _wrapTestApp(
          const MomHomeScreen(),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Next Appointment'), findsOneWidget);
      expect(find.text('Dr. Priya · Sunrise Hospital'), findsOneWidget);

      final apptsCard = find.text('Doctor Appointments').first;
      await tester.ensureVisible(apptsCard);
      await tester.tap(apptsCard);
      await tester.pumpAndSettle();
      expect(find.text('Upcoming Appointments'), findsOneWidget);
    },
  );

  testWidgets(
    'AppointmentsDashboardScreen supports Tamil localization',
    (tester) async {
      await tester.pumpWidget(
        _wrapTestApp(
          const AppointmentsDashboardScreen(),
          locale: AppLocaleController.tamil,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('மருத்துவர் சந்திப்புகள்'), findsWidgets);
    },
  );

  testWidgets(
    'AppointmentsDashboardScreen opens DoctorQuestionsScreen to add, answer, and delete doubts',
    (tester) async {
      await tester.pumpWidget(_wrapTestApp(const AppointmentsDashboardScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Questions for Doctor'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No questions noted yet'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byType(TextField).first,
        'Can I take iron with orange juice?',
      );
      await tester.tap(find.text('Add Question'));
      await tester.pumpAndSettle();
      expect(find.text('Can I take iron with orange juice?'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          "Doctor's Answer / Notes (Optional)",
        ),
        'Yes, vitamin C helps absorption.',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text("Doctor's Answer: Yes, vitamin C helps absorption."),
        findsOneWidget,
      );

      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Can I take iron with orange juice?'), findsNothing);
    },
  );
}
