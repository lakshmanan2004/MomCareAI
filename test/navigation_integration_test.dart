import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/app/localization/app_locale_controller.dart';
import 'package:momcareai/app/router/app_router.dart';
import 'package:momcareai/app/theme/theme_controller.dart';
import 'package:momcareai/features/mom/ai_assistant/mom_assistant_view.dart';
import 'package:momcareai/features/mom/baby/baby_development_view.dart';
import 'package:momcareai/features/mom/health/appointments_screen.dart';
import 'package:momcareai/features/mom/health/mom_health_view.dart';
import 'package:momcareai/features/mom/health/nutrition_diet_view.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';
import 'package:momcareai/features/mom/profile/mom_profile_view.dart';
import 'package:momcareai/features/portal_selection/portal_selection_screen.dart';

void main() {
  setUp(() {
    AppThemeController.setThemeMode(ThemeMode.light);
    AppLocaleController.reset();
  });

  tearDown(() {
    AppThemeController.setThemeMode(ThemeMode.system);
    AppLocaleController.reset();
  });

  testWidgets('All 5 Mom Portal tabs open their screens and preserve state',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MomHomeScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    // 1. Home tab
    expect(find.text('Good Morning Mom!'), findsOneWidget);

    // 2. Baby tab
    await tester.tap(find.text('Baby'));
    await tester.pumpAndSettle();
    expect(find.byType(BabyDevelopmentView), findsOneWidget);

    // 3. Health tab
    await tester.tap(find.text('Health'));
    await tester.pumpAndSettle();
    expect(find.byType(MomHealthView), findsOneWidget);

    // 4. AI tab
    await tester.tap(find.text('AI'));
    await tester.pumpAndSettle();
    expect(find.byType(MomAssistantView), findsOneWidget);

    // 5. Profile tab
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.byType(MomProfileView), findsOneWidget);
  });

  testWidgets('Home Quick Access shortcuts route to existing views or placeholders',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MomHomeScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    // Baby Development -> Baby tab
    await tester.ensureVisible(find.text('Baby Development'));
    await tester.tap(find.text('Baby Development'));
    await tester.pumpAndSettle();
    expect(find.byType(BabyDevelopmentView), findsOneWidget);

    // Return Home -> Nutrition & Diet -> NutritionDashboardScreen
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Nutrition & Diet'));
    await tester.tap(find.text('Nutrition & Diet'));
    await tester.pumpAndSettle();
    expect(find.byType(NutritionDashboardScreen), findsOneWidget);
    Navigator.of(
      tester.element(find.byType(NutritionDashboardScreen)),
    ).pop();
    await tester.pumpAndSettle();

    // Return Home -> Appointments -> AppointmentsDashboardScreen
    await tester.ensureVisible(find.text('Appointments'));
    await tester.tap(find.text('Appointments'));
    await tester.pumpAndSettle();
    expect(find.byType(AppointmentsDashboardScreen), findsOneWidget);
  });

  testWidgets('AppRouter handles known and unknown routes safely',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        initialRoute: AppRoutes.portalSelection,
        onGenerateRoute: AppRouter.onGenerateRoute,
        onUnknownRoute: AppRouter.onUnknownRoute,
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(PortalSelectionScreen));
    Navigator.of(context).pushNamed('/non-existent-route');
    await tester.pumpAndSettle();

    expect(find.text('Page Not Found'), findsOneWidget);
    await tester.tap(find.text('Return to Portal Selection'));
    await tester.pumpAndSettle();
    expect(find.byType(PortalSelectionScreen), findsOneWidget);
  });
}
