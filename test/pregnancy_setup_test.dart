import 'dart:convert';
import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/core/security/token_storage.dart';
import 'package:momcareai/features/authentication/auth_controller.dart';
import 'package:momcareai/features/authentication/auth_models.dart';
import 'package:momcareai/features/authentication/auth_repository.dart';
import 'package:momcareai/features/authentication/pregnancy_setup_screen.dart';
import 'package:momcareai/features/authentication/pregnancy_setup_step2_screen.dart';
import 'package:momcareai/features/authentication/pregnancy_setup_step3_screen.dart';
import 'package:momcareai/features/authentication/pregnancy_setup_step4_screen.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';

import 'auth_flow_test.dart';

final Uint8List _kSamplePngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

class MockProfilePhotoPicker implements ProfilePhotoPicker {
  SelectedProfilePhoto? nextPhoto;
  String? errorCode;
  int pickCalls = 0;

  @override
  Future<SelectedProfilePhoto?> pickFromGallery() async {
    pickCalls++;
    if (errorCode != null) {
      throw PhotoPickException(errorCode!);
    }
    return nextPhoto;
  }
}

void main() {
  late AuthController authController;

  setUp(() {
    authController = AuthController(
      repository: AuthRepository(
        firebaseGateway: MockFirebaseAuthGateway(),
        backendApi: MockBackendAuthApi(),
        tokenStorage: InMemoryTokenStorage(),
      ),
    );
  });

  testWidgets('Step 1 renders header, Section A, Section B, and Continue button',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: PregnancySetupScreen(controller: authController),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Step 1 – Pregnancy Details'), findsOneWidget);
    expect(find.text("Let's Get to Know Your Journey"), findsOneWidget);
    expect(
      find.text('Tell us a little about your pregnancy.'),
      findsOneWidget,
    );

    expect(find.text('Which date would you like to provide?'), findsOneWidget);
    expect(find.text('Last Menstrual Period (LMP)'), findsOneWidget);
    expect(find.text('Estimated Due Date (EDD)'), findsOneWidget);

    expect(find.text('How many babies are you expecting?'), findsOneWidget);
    expect(find.text('Singleton'), findsOneWidget);
    expect(find.text('Twins'), findsOneWidget);
    expect(find.text('Triplets'), findsOneWidget);
    expect(find.text('Not Sure'), findsOneWidget);

    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('Continue validates missing date option and pregnancy type',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: PregnancySetupScreen(controller: authController),
      ),
    );
    await tester.pumpAndSettle();

    final continueButton = find.text('Continue');
    await tester.ensureVisible(continueButton);
    await tester.tap(continueButton);
    await tester.pump();

    expect(
      find.text(
        'Please select either Last Menstrual Period (LMP) or Estimated Due Date (EDD).',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Please select how many babies you are expecting.'),
      findsOneWidget,
    );
  });

  testWidgets(
      'Selecting LMP/EDD opens date picker, updates date, selects type, and retains local state on Continue',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: PregnancySetupScreen(controller: authController),
      ),
    );
    await tester.pumpAndSettle();

    // Select LMP and pick date from date picker.
    await tester.tap(find.text('Last Menstrual Period (LMP)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Month '), findsAtLeastNWidgets(1));
    expect(find.text('Change'), findsOneWidget);
    // Ensure no pregnancy week calculation is displayed in Step 1.
    expect(find.textContaining('Trimester'), findsNothing);

    // Edit the linked EDD through the alternate EDD card.
    await tester.ensureVisible(find.text('Estimated Due Date (EDD)'));
    await tester.tap(find.text('Estimated Due Date (EDD)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Select pregnancy type.
    final twinsCard = find.text('Twins');
    await tester.ensureVisible(twinsCard);
    await tester.tap(twinsCard);
    await tester.pump();

    // Tap Continue -> navigates to Step 2.
    final continueButton = find.text('Continue');
    await tester.ensureVisible(continueButton);
    await tester.tap(continueButton);
    await tester.pumpAndSettle();

    expect(find.byType(PregnancySetupStep2Screen), findsOneWidget);
    expect(find.text('A Little More About Your Journey'), findsOneWidget);
    expect(find.text('Have you confirmed your pregnancy?'), findsOneWidget);
    expect(find.text('Is this your first pregnancy?'), findsOneWidget);
    expect(find.text('Would you like to share anything else?'), findsOneWidget);

    // Step 2 Continue without selections shows validation messages.
    final step2Continue = find.text('Continue');
    await tester.ensureVisible(step2Continue);
    await tester.tap(step2Continue);
    await tester.pump();
    expect(
      find.text('Please select whether your pregnancy is confirmed.'),
      findsOneWidget,
    );
    expect(
      find.text('Please select an option for first pregnancy.'),
      findsOneWidget,
    );

    // Select Step 2 options + enter optional note.
    await tester.ensureVisible(find.text('Yes, through a doctor or scan.'));
    await tester.tap(find.text('Yes, through a doctor or scan.'));
    await tester.pump();

    await tester.ensureVisible(find.text('Yes'));
    await tester.tap(find.text('Yes'));
    await tester.pump();

    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'First ultrasound done.');
    await tester.pump();

    // Tap Back -> returns to Step 1 with Step 1 values preserved.
    final backBtn = find.text('Back');
    await tester.ensureVisible(backBtn);
    await tester.tap(backBtn);
    await tester.pumpAndSettle();

    expect(find.byType(PregnancySetupScreen), findsOneWidget);
    expect(find.textContaining('Month '), findsAtLeastNWidgets(1));

    // Tap Continue again -> Step 2 still has selections & navigates to Step 3.
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('First ultrasound done.'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.byType(PregnancySetupStep3Screen), findsOneWidget);
    expect(find.text("Let's Add a Personal Touch"), findsOneWidget);

    // Back from Step 3 preserves Step 2 data.
    await tester.ensureVisible(find.text('Back'));
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(PregnancySetupStep2Screen), findsOneWidget);
    expect(find.text('First ultrasound done.'), findsOneWidget);

    // Continue through Step 3 -> Step 4.
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.byType(PregnancySetupStep3Screen), findsOneWidget);

    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.byType(PregnancySetupStep4Screen), findsOneWidget);
    expect(find.text('Final Step – Step 4'), findsOneWidget);
    expect(find.text('Everything Looks Good?'), findsOneWidget);
    expect(find.text('Twins – Two babies'), findsOneWidget);
    expect(find.text('Yes, through a doctor or scan.'), findsOneWidget);
    expect(find.text('First ultrasound done.'), findsOneWidget);
    expect(find.text('Default profile avatar'), findsOneWidget);

    // Tap Edit on Step 2 -> jumps back to Step 2 with data intact.
    final editButtons = find.text('Edit');
    await tester.ensureVisible(editButtons.at(3));
    await tester.tap(editButtons.at(3));
    await tester.pumpAndSettle();
    expect(find.byType(PregnancySetupStep2Screen), findsOneWidget);
    expect(find.text('First ultrasound done.'), findsOneWidget);

    // Return to Step 4.
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.byType(PregnancySetupStep4Screen), findsOneWidget);

    // Tap Edit on Step 1 -> jumps back to Step 1 with Selected Date intact.
    await tester.ensureVisible(find.text('Edit').at(1));
    await tester.tap(find.text('Edit').at(1));
    await tester.pumpAndSettle();
    expect(find.byType(PregnancySetupScreen), findsOneWidget);
    expect(find.textContaining('Month '), findsAtLeastNWidgets(1));
  });

  testWidgets(
      'Step 4 displays selected photo, validates checkbox, and completes setup to MomHomeScreen',
      (WidgetTester tester) async {
    PregnancySetupEditTarget? editedTarget;

    await tester.pumpWidget(
      MaterialApp(
        home: PregnancySetupStep4Screen(
          controller: authController,
          step1Data: PregnancyStep1Summary(
            dateOption: PregnancyDateOption.lmp,
            selectedDate: DateTime(2026, 4, 10),
            expectingType: PregnancyExpectingType.singleton,
          ),
          step2Data: const PregnancyStep2Draft(
            confirmation: PregnancyConfirmationStatus.homeTest,
            firstPregnancy: FirstPregnancyAnswer.yes,
            additionalNotes: '',
          ),
          step3Data: PregnancyStep3Draft(
            photo: SelectedProfilePhoto(
              bytes: _kSamplePngBytes,
              fileName: 'mom_photo.png',
            ),
          ),
          onEditStep: (target) => editedTarget = target,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('mom_photo.png'), findsOneWidget);
    expect(find.text('No additional notes provided'), findsOneWidget);

    // Edit photo triggers step3 target.
    await tester.tap(find.text('Edit').first);
    expect(editedTarget, PregnancySetupEditTarget.step3);

    // Complete Setup without checkbox shows validation error.
    final completeBtn = find.text('Complete Setup');
    await tester.ensureVisible(completeBtn);
    await tester.tap(completeBtn);
    await tester.pump();
    expect(
      find.text('Please confirm that the information provided above is correct.'),
      findsOneWidget,
    );

    // Check confirmation and complete setup -> navigates to MomHomeScreen.
    final checkbox = find.byType(Checkbox);
    await tester.ensureVisible(checkbox);
    await tester.tap(checkbox);
    await tester.pump();

    await tester.ensureVisible(completeBtn);
    await tester.tap(completeBtn);
    await tester.pumpAndSettle();

    expect(find.byType(MomHomeScreen), findsOneWidget);
  });

  testWidgets(
      'Step 3 supports photo pick, change, remove, cancel, error, and Continue without photo',
      (WidgetTester tester) async {
    final picker = MockProfilePhotoPicker();

    await tester.pumpWidget(
      MaterialApp(
        home: PregnancySetupStep3Screen(
          controller: authController,
          photoPicker: picker,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Step 3 – Profile Photo'), findsOneWidget);
    expect(find.text('Add Photo'), findsOneWidget);
    expect(find.text('Choose Photo'), findsOneWidget);

    // 1. Gallery cancellation leaves placeholder intact without error.
    picker.nextPhoto = null;
    await tester.tap(find.text('Choose Photo'));
    await tester.pumpAndSettle();
    expect(picker.pickCalls, 1);
    expect(find.text('Add Photo'), findsOneWidget);

    // 2. Permission error shows clear message.
    picker.errorCode = 'PERMISSION_DENIED';
    await tester.tap(find.text('Choose Photo'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Gallery permission was denied. Please allow photo access in settings.',
      ),
      findsOneWidget,
    );
    picker.errorCode = null;

    // 3. Selecting a photo displays Image.memory preview + Change/Remove buttons.
    picker.nextPhoto = SelectedProfilePhoto(
      bytes: _kSamplePngBytes,
      fileName: 'mom_avatar.png',
    );
    await tester.ensureVisible(find.text('Choose Photo'));
    await tester.tap(find.text('Choose Photo'));
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Change Photo'), findsOneWidget);
    expect(find.text('Remove Photo'), findsOneWidget);

    // 4. Change Photo updates selection.
    picker.nextPhoto = SelectedProfilePhoto(
      bytes: _kSamplePngBytes,
      fileName: 'mom_avatar_2.jpg',
    );
    await tester.ensureVisible(find.text('Change Photo'));
    await tester.tap(find.text('Change Photo'));
    await tester.pumpAndSettle();
    expect(picker.pickCalls, 4);
    expect(find.byType(Image), findsOneWidget);

    // 5. Remove Photo restores placeholder.
    await tester.ensureVisible(find.text('Remove Photo'));
    await tester.tap(find.text('Remove Photo'));
    await tester.pumpAndSettle();
    expect(find.text('Add Photo'), findsOneWidget);
    expect(find.text('Choose Photo'), findsOneWidget);

    // 6. Continue works without a photo and shows temporary Step 4 notice.
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(
      find.text('Step 3 details retained locally. Step 4 will be available next.'),
      findsAtLeastNWidgets(1),
    );
  });

  testWidgets('Supports Dark Mode and Tamil localization without overflow',
      (WidgetTester tester) async {
    authController.setLanguage(AuthLanguage.tamil);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: PregnancySetupScreen(controller: authController),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('படி 1 – கர்ப்ப கால விவரங்கள்'), findsOneWidget);
    expect(find.text('உங்கள் பயணத்தை அறிந்து கொள்வோம்'), findsOneWidget);
    expect(find.text('ஒற்றை குழந்தை'), findsOneWidget);
    expect(find.text('இரட்டை குழந்தைகள்'), findsOneWidget);
  });
}
