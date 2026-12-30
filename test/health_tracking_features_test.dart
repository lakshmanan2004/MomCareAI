import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/app/localization/app_localizations.dart';
import 'package:momcareai/features/mom/baby/baby_development_view.dart';
import 'package:momcareai/features/mom/health/health_tracking_store.dart';
import 'package:momcareai/features/mom/health/kick_counter_screen.dart';
import 'package:momcareai/features/mom/health/mom_health_view.dart';
import 'package:momcareai/features/mom/health/mood_tracker_screen.dart';
import 'package:momcareai/features/mom/health/pregnancy_tracker_screen.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';
import 'package:momcareai/features/mom/profile/mom_profile_models.dart';

void main() {
  late LocalHealthTrackingStore store;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLocaleController.reset();
    store = LocalHealthTrackingStore();
  });

  tearDown(() {
    AppLocaleController.reset();
  });

  testWidgets('PregnancyTrackerScreen shows overview, adds, edits, and deletes vitals',
      (WidgetTester tester) async {
    final lmp = DateTime.now().subtract(const Duration(days: 140));
    final info = MomPregnancyInfo(
      lmpDate: lmp,
      dueDate: MomPregnancyInfo.dueDateFromLmp(lmp),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PregnancyTrackerScreen(store: store, pregnancyInfo: info),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Week 20 · Day 0'), findsOneWidget);
    expect(find.text('Weight'), findsOneWidget);
    expect(find.text('Blood Pressure'), findsOneWidget);
    expect(find.text('Blood Sugar'), findsOneWidget);
    expect(find.text('Heart Rate'), findsOneWidget);

    // Add a reading.
    await tester.tap(find.text('Add Reading'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '63.2');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('63.2 kg'), findsOneWidget);
    expect(store.vitalReadings.length, 1);

    // Edit reading.
    await tester.ensureVisible(find.byIcon(Icons.edit_outlined).first);
    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '64.0');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('64.0 kg'), findsOneWidget);

    // Delete reading.
    await tester.ensureVisible(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pumpAndSettle();
    expect(store.vitalReadings, isEmpty);
  });

  testWidgets('MoodTrackerScreen supports all 8 moods, journal, edit, and delete',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MoodTrackerScreen(store: store),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('How are you feeling today?'), findsOneWidget);
    expect(find.textContaining('Happy'), findsOneWidget);
    expect(find.textContaining('Calm'), findsOneWidget);
    expect(find.textContaining('Loved'), findsOneWidget);
    expect(find.textContaining('Neutral'), findsOneWidget);
    expect(find.textContaining('Anxious'), findsOneWidget);
    expect(find.textContaining('Sad'), findsOneWidget);
    expect(find.textContaining('Stressed'), findsOneWidget);
    expect(find.textContaining('Tired'), findsOneWidget);

    await tester.ensureVisible(find.textContaining('Loved'));
    await tester.tap(find.textContaining('Loved'));
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Feeling peaceful today');
    await tester.ensureVisible(find.text('Save Mood'));
    await tester.tap(find.text('Save Mood'));
    await tester.pumpAndSettle();

    expect(store.moodEntries.length, 1);
    expect(find.text('Feeling peaceful today'), findsOneWidget);

    await tester.ensureVisible(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pumpAndSettle();
    expect(store.moodEntries, isEmpty);
  });

  testWidgets('KickCounterScreen counts kicks, resets with confirmation, and saves session history',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KickCounterScreen(store: store),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Baby Kick Counter'), findsAtLeastNWidgets(1));
    expect(find.text('I Felt a Kick'), findsOneWidget);
    expect(
      find.textContaining('not a medical assessment'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('I Felt a Kick'));
    await tester.tap(find.text('I Felt a Kick'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I Felt a Kick'));
    await tester.pumpAndSettle();
    expect(store.activeKickCount, 2);

    // Reset with confirmation.
    await tester.ensureVisible(find.text('Reset Session'));
    await tester.tap(find.text('Reset Session'));
    await tester.pumpAndSettle();
    expect(find.text('Reset Session?'), findsOneWidget);
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(store.activeKickCount, 0);

    // Record kick and End Session -> appears in history.
    await tester.ensureVisible(find.text('I Felt a Kick'));
    await tester.tap(find.text('I Felt a Kick'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('End Session'));
    await tester.tap(find.text('End Session'));
    await tester.pumpAndSettle();

    expect(store.kickSessions.length, 1);
    expect(find.textContaining('1 kicks'), findsOneWidget);
  });

  testWidgets('MomHomeScreen shortcuts open MoodTrackerScreen and KickCounterScreen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MomHomeScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('View All Features'));
    await tester.tap(find.text('View All Features'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Count Baby Movements'));
    await tester.tap(find.text('Count Baby Movements'));
    await tester.pumpAndSettle();
    expect(find.byType(KickCounterScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('How are you feeling?'));
    await tester.tap(find.text('How are you feeling?'));
    await tester.pumpAndSettle();
    expect(find.byType(MoodTrackerScreen), findsOneWidget);
  });

  testWidgets(
      'MomHealthView removes mini cards, updates vital graph on tap & +Log, and Baby page opens Kick Counter',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: MomHealthView()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();

    // Mini cards removed from Health screen.
    expect(find.text('Pregnancy'), findsNothing);
    expect(find.text('Kick Counter'), findsNothing);

    // Tapping Weight graph card opens log sheet pre-selected to Weight and updates value.
    await tester.tap(find.text('Weight'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '63.5');
    await tester.tap(find.text('Save Entry'));
    await tester.pumpAndSettle();
    expect(find.text('63.5'), findsOneWidget);

    // Tapping + Log allows selecting Hemoglobin and updating it.
    await tester.tap(find.text('Log'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hemoglobin').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '11.6');
    await tester.tap(find.text('Save Entry'));
    await tester.pumpAndSettle();
    expect(find.text('11.6'), findsOneWidget);

    // Tapping a mood asks what makes you feel that mood and saves note; dragging selects Low.
    final happyFinder = find.text('Happy');
    await tester.ensureVisible(happyFinder);
    await tester.tap(happyFinder);
    await tester.pumpAndSettle();

    expect(find.textContaining('What makes you feel happy?'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Share what makes you feel this way...'),
      'Had a peaceful walk',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Note: Had a peaceful walk'), findsOneWidget);

    // Drag across mood bar from Happy toward Low.
    await tester.drag(
      happyFinder,
      tester.getCenter(find.text('Low').last) - tester.getCenter(happyFinder),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('What makes you feel low?'), findsOneWidget);

    // Drag across Health segmented tab bar from Tracker to Diet.
    await tester.ensureVisible(find.text('Tracker'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.text('Tracker'),
      tester.getCenter(find.text('Diet')) -
          tester.getCenter(find.text('Tracker')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Weight'), findsNothing);

    // Return to Tracker tab for BabyDevelopmentView check below.
    await tester.ensureVisible(find.text('Tracker'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tracker'));
    await tester.pumpAndSettle();

    // BabyDevelopmentView has Kick Counter card in Tamil & Dark Mode.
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
        home: const Scaffold(body: BabyDevelopmentView()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('குழந்தை உதை எண்ணிக்கை'), findsOneWidget);
    await tester.tap(find.text('குழந்தை உதை எண்ணிக்கை'));
    await tester.pumpAndSettle();
    expect(find.byType(KickCounterScreen), findsOneWidget);
  });
}
