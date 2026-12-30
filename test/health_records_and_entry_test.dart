import 'package:shared_preferences/shared_preferences.dart';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/app/localization/app_localizations.dart';
import 'package:momcareai/features/mom/health/health_entry_screen.dart';
import 'package:momcareai/features/mom/health/health_records_screen.dart';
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
    'HealthRecordsScreen supports empty state, add with validation, filter, search, details, edit, and delete',
    (tester) async {
      await tester.pumpWidget(_wrapTestApp(const HealthRecordsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('No medical records yet'), findsOneWidget);
      expect(find.text('Total Records: 0'), findsOneWidget);

      // Open Add Record form
      await tester.tap(find.text('Add Record').first);
      await tester.pumpAndSettle();

      // Submit empty form -> validation messages
      await tester.ensureVisible(find.text('Save Record'));
      await tester.tap(find.text('Save Record'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter a record title.'), findsOneWidget);
      expect(find.text('Please select a record category.'), findsOneWidget);

      // Fill form and save
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Record Title *'),
        'Anomaly Scan',
      );
      await tester.tap(find.byType(DropdownButtonFormField<HealthRecordCategory>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ultrasound / Scan Reports').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Doctor / Hospital Name (Optional)'),
        'Dr. Meera · City Care',
      );

      await tester.ensureVisible(find.text('Save Record'));
      await tester.tap(find.text('Save Record'));
      await tester.pumpAndSettle();

      expect(find.text('Total Records: 1'), findsOneWidget);
      expect(find.text('Anomaly Scan'), findsOneWidget);

      // Add a second record directly in store with PDF attachment for filter/search/preview
      LocalHealthTrackingStore.instance.addMedicalRecord(
        MedicalRecordItem(
          id: 'rec_pdf_1',
          title: 'CBC Blood Panel',
          category: HealthRecordCategory.bloodTestReports,
          recordDate: DateTime.now().subtract(const Duration(days: 5)),
          doctorOrHospital: 'Metro Labs',
          description: 'Hemoglobin and platelet check',
          attachment: const RecordAttachment(
            fileName: 'cbc_report.pdf',
            fileType: 'PDF',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Total Records: 2'), findsOneWidget);

      // Category filter (via MomFilterDropdown)
      final dropdown = find.text('All').first;
      await tester.ensureVisible(dropdown);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Blood Test Reports').last);
      await tester.pumpAndSettle();
      expect(find.text('CBC Blood Panel'), findsOneWidget);
      expect(find.text('Anomaly Scan'), findsNothing);

      final bloodDropdown = find.text('Blood Test Reports').first;
      await tester.ensureVisible(bloodDropdown);
      await tester.tap(bloodDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('All').last);
      await tester.pumpAndSettle();

      // Search
      await tester.enterText(find.byType(TextField).first, 'CBC');
      await tester.pumpAndSettle();
      expect(find.text('CBC Blood Panel'), findsOneWidget);
      expect(find.text('Anomaly Scan'), findsNothing);

      // Open details screen
      await tester.tap(find.text('CBC Blood Panel'));
      await tester.pumpAndSettle();
      expect(find.text('Record Details'), findsOneWidget);
      expect(find.text('cbc_report.pdf'), findsOneWidget);

      // Edit record
      await tester.ensureVisible(find.text('Edit Record'));
      await tester.tap(find.text('Edit Record'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Record Title *'),
        'CBC Blood Panel Updated',
      );
      await tester.ensureVisible(find.text('Update Record'));
      await tester.tap(find.text('Update Record'));
      await tester.pumpAndSettle();
      expect(find.text('CBC Blood Panel Updated'), findsOneWidget);

      // Delete record with confirmation
      await tester.tap(find.text('Delete Record'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Record?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Total Records: 1'), findsOneWidget);
    },
  );

  testWidgets(
    'HealthRecordDetailsScreen renders in-memory image attachment preview',
    (tester) async {
      final pngBytes = Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
        0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
        0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
        0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
        0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
        0x42, 0x60, 0x82,
      ]);
      LocalHealthTrackingStore.instance.addMedicalRecord(
        MedicalRecordItem(
          id: 'rec_img_1',
          title: 'Scan Photo',
          category: HealthRecordCategory.ultrasoundScanReports,
          recordDate: DateTime.now(),
          attachment: RecordAttachment(
            fileName: 'scan.png',
            fileType: 'PNG',
            bytes: pngBytes,
          ),
        ),
      );

      await tester.pumpWidget(
        _wrapTestApp(
          const HealthRecordDetailsScreen(recordId: 'rec_img_1'),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Attachment Preview'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('PNG · scan.png'), findsOneWidget);
    },
  );

  testWidgets(
    'HealthEntryScreen validates fields, updates units by type, saves, edits, and deletes entries',
    (tester) async {
      await tester.pumpWidget(_wrapTestApp(const HealthEntryScreen()));
      await tester.pumpAndSettle();

      // Default unit for Weight is kg
      expect(find.text('kg'), findsOneWidget);

      // Validation on empty value
      await tester.tap(find.text('Save Entry'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter a reading or value.'), findsOneWidget);

      // Switch to Blood Pressure -> unit updates to mmHg and validates format
      await tester.tap(find.byType(DropdownButtonFormField<HealthEntryType>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Blood Pressure').last);
      await tester.pumpAndSettle();
      expect(find.text('mmHg'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Reading / Value *'),
        '118/76',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Notes (Optional)'),
        'Morning reading',
      );
      await tester.tap(find.text('Save Entry'));
      await tester.pumpAndSettle();

      expect(find.text('Blood Pressure · 118/76 mmHg'), findsOneWidget);
      expect(find.text('Morning reading'), findsOneWidget);

      // Edit entry
      await tester.ensureVisible(find.byIcon(Icons.edit_outlined));
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Reading / Value *'),
        '120/78',
      );
      await tester.tap(find.text('Update Entry'));
      await tester.pumpAndSettle();
      expect(find.text('Blood Pressure · 120/78 mmHg'), findsOneWidget);

      // Delete entry
      await tester.ensureVisible(find.byIcon(Icons.delete_outline_rounded));
      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.pumpAndSettle();
      expect(find.text('No manual health entries recorded yet.'), findsOneWidget);
    },
  );

  testWidgets(
    'MomHealthView Reports tab displays filtered health entries & medical records, and MomHomeScreen opens HealthRecordsScreen',
    (tester) async {
      LocalHealthTrackingStore.instance.addManualHealthEntry(
        ManualHealthEntry(
          id: 'e1',
          type: HealthEntryType.temperature,
          value: '98.4',
          unit: '°F',
          recordedAt: DateTime.now(),
        ),
      );
      LocalHealthTrackingStore.instance.addMedicalRecord(
        MedicalRecordItem(
          id: 'r1',
          title: 'Prescription Rx',
          category: HealthRecordCategory.prescriptions,
          recordDate: DateTime.now(),
        ),
      );

      await tester.pumpWidget(_wrapTestApp(const Scaffold(body: MomHealthView())));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();

      expect(find.text('Health Entry History'), findsOneWidget);
      expect(find.text('Medical Record History'), findsOneWidget);
      expect(find.text('Temperature · 98.4 °F'), findsOneWidget);
      expect(find.text('Prescription Rx'), findsOneWidget);

      // Home Dashboard -> Health Records shortcut opens HealthRecordsScreen
      await tester.pumpWidget(_wrapTestApp(const MomHomeScreen()));
      await tester.pumpAndSettle();
      final recordsCard = find.text('Reports & Medical Records').first;
      await tester.ensureVisible(recordsCard);
      await tester.tap(recordsCard);
      await tester.pumpAndSettle();
      expect(find.text('Total Records: 1'), findsOneWidget);
    },
  );
}
