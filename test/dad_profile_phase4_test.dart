import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:momcareai/app/localization/language_controller.dart';
import 'package:momcareai/app/theme/theme_controller.dart';
import 'package:momcareai/features/dad/profile/dad_family_sharing_screen.dart';
import 'package:momcareai/features/dad/profile/dad_photo_picker.dart';
import 'package:momcareai/features/dad/profile/dad_profile_models.dart';
import 'package:momcareai/features/dad/profile/dad_profile_view.dart';
import 'package:momcareai/features/dad/profile/dad_settings_screen.dart';

class _FakeDadPhotoPicker implements DadPhotoPicker {
  _FakeDadPhotoPicker(this.path);

  final String? path;

  @override
  Future<String?> pickImageFromGallery() async => path;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppThemeController.setThemeMode(ThemeMode.light);
    AppLanguageController.setLanguage(AppLanguage.english);
  });

  tearDown(() {
    AppThemeController.setThemeMode(ThemeMode.system);
    AppLanguageController.setLanguage(AppLanguage.english);
  });

  testWidgets(
    'DadProfileView supports profile editing and gallery photo pick/remove',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DadProfileView(
              photoPicker: _FakeDadPhotoPicker('/tmp/fake_dad.jpg'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Dad Profile'), findsOneWidget);
      expect(find.text('60%'), findsOneWidget);

      // Edit Profile -> updates display name and phone -> completion increases to 80%.
      await tester.tap(find.text('Edit Profile'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Karthik Raman');
      await tester.enterText(find.byType(TextFormField).at(2), '9840012345');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Karthik Raman'), findsOneWidget);
      expect(find.text('80%'), findsOneWidget);

      // Pick photo from gallery -> 100%.
      await tester.tap(find.byIcon(Icons.camera_alt_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from Gallery'));
      await tester.pumpAndSettle();
      expect(find.text('100%'), findsOneWidget);

      // Remove photo -> 80%.
      await tester.tap(find.byIcon(Icons.camera_alt_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove Photo'));
      await tester.pumpAndSettle();
      expect(find.text('80%'), findsOneWidget);
    },
  );

  testWidgets(
    'DadFamilySharingScreen handles states, copy code, and permission confirmation',
    (WidgetTester tester) async {
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: DadFamilySharingScreen(
            initialState: DadProfileState.initialSample(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Family Sharing'), findsOneWidget);
      expect(find.text('MOM-DAD-2480'), findsOneWidget);
      expect(find.text('Baby development'), findsOneWidget);
      expect(find.text('Health records'), findsOneWidget);

      // Switch to Pending and Empty states.
      await tester.tap(find.text('Pending'));
      await tester.pumpAndSettle();
      expect(find.text('Invitation Pending'), findsOneWidget);

      await tester.tap(find.text('Empty'));
      await tester.pumpAndSettle();
      expect(find.text('No Family Connection Yet'), findsOneWidget);

      // Copy invitation code.
      await tester.tap(find.text('Copy'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(copiedText, 'MOM-DAD-2480');
      expect(find.text('Invitation code copied to clipboard'), findsOneWidget);

      // Toggle Health records permission -> shows confirmation dialog.
      final healthRecordsRow = find.text('Health records');
      await tester.ensureVisible(healthRecordsRow);
      await tester.tap(find.byType(Switch).at(5));
      await tester.pumpAndSettle();
      expect(find.text('Enable Health records?'), findsOneWidget);
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(
        find.text('Preview: Private unless explicitly shared'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'DadSettingsScreen updates theme, language, notifications & shows account dialogs',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DadSettingsScreen(
            initialState: DadProfileState.initialSample(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);

      // Dark mode selection.
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(AppThemeController.themeMode.value, ThemeMode.dark);

      // Tamil language selection.
      await tester.tap(find.text('தமிழ்'));
      await tester.pumpAndSettle();
      expect(AppLanguageController.language.value, AppLanguage.tamil);

      // Account sign-out confirmation UI.
      final signOutRow = find.text('Sign out');
      await tester.ensureVisible(signOutRow);
      await tester.tap(signOutRow);
      await tester.pumpAndSettle();
      expect(find.text('Sign out?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Account delete confirmation UI (dialog reads updated Tamil locale).
      final deleteRow = find.text('Delete account');
      await tester.ensureVisible(deleteRow);
      await tester.tap(deleteRow);
      await tester.pumpAndSettle();
      expect(find.text('கணக்கை நீக்கவா?'), findsOneWidget);
    },
  );

  testWidgets('Dad settings runs the sign-out action after confirmation', (
    WidgetTester tester,
  ) async {
    var signOutCalled = false;
    await tester.pumpWidget(
      MaterialApp(
        home: DadSettingsScreen(
          initialState: DadProfileState.initialSample(),
          onSignOut: () async {
            signOutCalled = true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sign out'));
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();

    expect(signOutCalled, isTrue);
  });
}
