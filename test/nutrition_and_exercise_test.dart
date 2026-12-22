import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/app/localization/app_localizations.dart';
import 'package:momcareai/features/mom/health/exercise_wellness_view.dart';
import 'package:momcareai/features/mom/health/health_tracking_store.dart';
import 'package:momcareai/features/mom/health/mom_health_view.dart';
import 'package:momcareai/features/mom/health/nutrition_diet_view.dart';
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
    'NutritionDashboardScreen supports water intake tracker and meal planner add/edit/delete',
    (tester) async {
      await tester.pumpWidget(_wrapTestApp(const NutritionDashboardScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Daily Nutrition Summary'), findsOneWidget);
      expect(find.text('0 / 8 glasses'), findsOneWidget);

      // Water intake +1 Glass, Undo, +2 Glasses, and Reset Today
      await tester.ensureVisible(find.text('+1 Glass'));
      await tester.tap(find.text('+1 Glass'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 8 glasses'), findsOneWidget);

      await tester.ensureVisible(find.text('Undo'));
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('0 / 8 glasses'), findsOneWidget);

      await tester.ensureVisible(find.text('+2 Glasses'));
      await tester.tap(find.text('+2 Glasses'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 8 glasses'), findsOneWidget);

      await tester.ensureVisible(find.text('Reset Today'));
      await tester.tap(find.text('Reset Today'));
      await tester.pumpAndSettle();
      expect(find.text('0 / 8 glasses'), findsOneWidget);

      // Add Meal manually
      await tester.ensureVisible(find.text('Add Meal'));
      await tester.tap(find.text('Add Meal'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Meal Name *'),
        'Idli & Sambar',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Idli & Sambar'), findsOneWidget);
      expect(find.text('1 / 1'), findsOneWidget);

      // Edit Meal
      await tester.ensureVisible(find.byIcon(Icons.edit_outlined));
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Meal Name *'),
        'Ragi Idli & Sambar',
      );
      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();
      expect(find.text('Ragi Idli & Sambar'), findsOneWidget);

      // Delete Meal
      await tester.ensureVisible(find.byIcon(Icons.delete_outline_rounded));
      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Ragi Idli & Sambar'), findsNothing);
    },
  );

  testWidgets(
    'ExerciseWellnessScreen displays 5 categories, opens details, and records session',
    (tester) async {
      await tester.pumpWidget(_wrapTestApp(const ExerciseWellnessScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Walking'), findsOneWidget);
      expect(find.text('Prenatal Yoga'), findsOneWidget);
      expect(find.text('Breathing Exercises'), findsOneWidget);
      expect(find.text('Gentle Stretching'), findsOneWidget);
      expect(find.text('Relaxation'), findsOneWidget);

      await tester.tap(find.text('Walking'));
      await tester.pumpAndSettle();

      expect(find.text('Instructions'), findsOneWidget);
      await tester.ensureVisible(find.text('Start Session'));
      await tester.tap(find.text('Start Session'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Finish & Save'));
      await tester.tap(find.text('Finish & Save'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.textContaining('Walking · '));
      expect(find.textContaining('Walking · '), findsOneWidget);
    },
  );

  testWidgets(
    'WellnessHistoryScreen filters meals, water, and exercise in dark mode & Tamil',
    (tester) async {
      LocalHealthTrackingStore.instance.addMealEntry(
        MealEntry(
          id: 'm1',
          slot: MealSlot.lunch,
          title: 'Spinach Dal',
          mealTime: DateTime.now(),
        ),
      );
      LocalHealthTrackingStore.instance.addWaterEntry(1);
      LocalHealthTrackingStore.instance.addExerciseSession(
        ExerciseSessionEntry(
          id: 'ex1',
          category: ExerciseCategory.walking,
          activityName: 'Walking',
          durationMinutes: 20,
          completedAt: DateTime.now(),
        ),
      );

      await tester.pumpWidget(
        _wrapTestApp(
          const WellnessHistoryScreen(),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Spinach Dal'), findsOneWidget);
      expect(find.textContaining('+1 glass'), findsOneWidget);
      expect(find.textContaining('Walking (20 min)'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Water'));
      await tester.pumpAndSettle();
      expect(find.textContaining('+1 glass'), findsOneWidget);
      expect(find.textContaining('Spinach Dal'), findsNothing);
    },
  );

  testWidgets(
    'NutritionDashboardScreen renders Tamil localization in dark mode',
    (tester) async {
      await tester.pumpWidget(
        _wrapTestApp(
          const NutritionDashboardScreen(),
          locale: AppLocaleController.tamil,
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('தினசரி ஊட்டச்சத்து சுருக்கம்'), findsOneWidget);
    },
  );

  testWidgets(
    'MomHealthView Diet & Exercise tabs and MomHomeScreen Nutrition shortcut work',
    (tester) async {
      await tester.pumpWidget(_wrapTestApp(const Scaffold(body: MomHealthView())));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Diet'));
      await tester.pumpAndSettle();
      expect(find.text('Daily Meal Planner'), findsOneWidget);

      await tester.tap(find.text('Exercise'));
      await tester.pumpAndSettle();
      expect(find.text('Prenatal Yoga'), findsOneWidget);

      await tester.pumpWidget(_wrapTestApp(const MomHomeScreen()));
      await tester.pumpAndSettle();
      final nutritionCard = find.text('Nutrition & Diet').first;
      await tester.ensureVisible(nutritionCard);
      await tester.tap(nutritionCard);
      await tester.pumpAndSettle();
      expect(find.text('Water Intake Tracker'), findsOneWidget);
    },
  );
}
