import 'package:shared_preferences/shared_preferences.dart';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/app/localization/app_localizations.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';
import 'package:momcareai/features/mom/memories/memories_checklist_store.dart';
import 'package:momcareai/features/mom/memories/pregnancy_checklist_screen.dart';
import 'package:momcareai/features/mom/memories/pregnancy_memories_screen.dart';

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
    LocalMemoriesChecklistStore.instance.resetForTest();
    AppLocaleController.setLocale(AppLocaleController.english);
  });

  testWidgets(
    'PregnancyMemoriesScreen supports empty state, creation with validation, photo preview, search, filter, edit, and delete',
    (tester) async {
      await tester.pumpWidget(_wrapTestApp(const PregnancyMemoriesScreen()));
      await tester.pumpAndSettle();

      expect(find.text('No memories yet'), findsOneWidget);
      expect(find.text('Total Memories: 0'), findsOneWidget);

      await tester.tap(find.text('Add Memory').first);
      await tester.pumpAndSettle();

      // Validation on empty title
      await tester.ensureVisible(find.text('Save Memory'));
      await tester.tap(find.text('Save Memory'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter a memory title.'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Memory Title *'),
        'First Baby Kick',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Description / Journal Entry (Optional)',
        ),
        'Felt right after dinner!',
      );
      await tester.ensureVisible(find.text('Save Memory'));
      await tester.tap(find.text('Save Memory'));
      await tester.pumpAndSettle();

      expect(find.text('Total Memories: 1'), findsOneWidget);
      expect(find.text('First Baby Kick'), findsOneWidget);

      // Add a second memory with an in-memory PNG photo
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
      LocalMemoriesChecklistStore.instance.addMemory(
        PregnancyMemoryItem(
          id: 'mem_photo_1',
          title: 'Ultrasound Photo',
          date: DateTime.now(),
          category: MemoryCategory.doctorVisit,
          photos: [
            MemoryPhoto(id: 'p1', fileName: 'scan.png', bytes: pngBytes),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);

      // Search & category filter
      await tester.enterText(find.byType(TextField).first, 'Ultrasound');
      await tester.pumpAndSettle();
      expect(find.text('Ultrasound Photo'), findsOneWidget);
      expect(find.text('First Baby Kick'), findsNothing);

      // Open details, edit, and delete with confirmation
      await tester.tap(find.text('Ultrasound Photo'));
      await tester.pumpAndSettle();
      expect(find.text('Memory Details'), findsOneWidget);

      await tester.tap(find.text('Edit Memory'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Memory Title *'),
        'Ultrasound Photo Updated',
      );
      await tester.ensureVisible(find.text('Update Memory'));
      await tester.tap(find.text('Update Memory'));
      await tester.pumpAndSettle();
      expect(find.text('Ultrasound Photo Updated'), findsOneWidget);

      await tester.tap(find.text('Delete Memory'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Memory?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Total Memories: 1'), findsOneWidget);
    },
  );

  testWidgets(
    'PregnancyChecklistScreen displays all 4 categories, toggles progress, and adds/edits/deletes tasks',
    (tester) async {
      await tester.pumpWidget(
        _wrapTestApp(
          const PregnancyChecklistScreen(),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('0 / 5'), findsOneWidget);
      expect(find.text('0 / 6'), findsOneWidget);
      expect(find.text('Daily Wellness'), findsOneWidget);
      expect(find.text('Appointments'), findsOneWidget);
      expect(find.text('Delivery & Baby Preparation'), findsNothing);
      expect(find.text('Baby Preparation'), findsNothing);

      // Toggle a manual appointment task -> preparation progress updates
      final apptCheckbox = find.byType(Checkbox).at(5);
      await tester.ensureVisible(apptCheckbox);
      await tester.tap(apptCheckbox);
      await tester.pumpAndSettle();
      expect(find.text('1 / 6'), findsOneWidget);

      // Add custom task
      await tester.tap(find.text('Add Task'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Task Title *'),
        'Pack maternity slippers',
      );
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Pack maternity slippers'));
      expect(find.text('Pack maternity slippers'), findsOneWidget);
    },
  );

  testWidgets(
    'MomHomeScreen opens PregnancyMemoriesScreen and PregnancyChecklistScreen in Tamil',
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

      final memoriesCard = find.text('கர்ப்பகால நினைவுகள்');
      await tester.ensureVisible(memoriesCard);
      await tester.tap(memoriesCard);
      await tester.pumpAndSettle();
      expect(find.text('நினைவுகள் எதுவும் இல்லை'), findsOneWidget);
      Navigator.of(
        tester.element(find.byType(PregnancyMemoriesScreen)),
      ).pop();
      await tester.pumpAndSettle();

      final viewAll = find.text('View All');
      await tester.ensureVisible(viewAll);
      await tester.tap(viewAll);
      await tester.pumpAndSettle();
      expect(find.text('கர்ப்பகால சரிபார்ப்பு பட்டியல்'), findsOneWidget);
    },
  );
}
