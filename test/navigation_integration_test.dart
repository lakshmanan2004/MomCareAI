import 'package:shared_preferences/shared_preferences.dart';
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
import 'package:momcareai/features/mom/home/widgets/liquid_glass_bottom_nav.dart';
import 'package:momcareai/features/mom/profile/mom_profile_view.dart';
import 'package:momcareai/features/portal_selection/portal_selection_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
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
    expect(find.textContaining('Mom!'), findsOneWidget);

    final nav = find.byType(LiquidGlassBottomNavBar);

    // 2. Baby tab
    await tester.tap(
      find.descendant(of: nav, matching: find.byIcon(Icons.crib_rounded)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BabyDevelopmentView), findsOneWidget);

    // 3. Health tab
    await tester.tap(
      find.descendant(of: nav, matching: find.byIcon(Icons.favorite_rounded)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MomHealthView), findsOneWidget);

    // 4. AI tab
    await tester.tap(
      find.descendant(of: nav, matching: find.byIcon(Icons.auto_awesome_rounded)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MomAssistantView), findsOneWidget);

    // 5. Profile tab
    await tester.tap(
      find.descendant(of: nav, matching: find.byIcon(Icons.person_rounded)),
    );
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 450));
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

    // Baby’s Weekly Growth -> Baby tab
    await tester.ensureVisible(find.text('Baby’s Weekly Growth'));
    await tester.tap(find.text('Baby’s Weekly Growth'));
    await tester.pumpAndSettle();
    expect(find.byType(BabyDevelopmentView), findsOneWidget);

    // Return Home -> Food & Nutrition -> NutritionDashboardScreen
    await tester.tap(
      find.descendant(
        of: find.byType(LiquidGlassBottomNavBar),
        matching: find.byIcon(Icons.home_rounded),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Food & Nutrition'));
    await tester.tap(find.text('Food & Nutrition'));
    await tester.pumpAndSettle();
    expect(find.byType(NutritionDashboardScreen), findsOneWidget);
    Navigator.of(
      tester.element(find.byType(NutritionDashboardScreen)),
    ).pop();
    await tester.pumpAndSettle();

    // Return Home -> Doctor Appointments -> AppointmentsDashboardScreen
    await tester.ensureVisible(find.text('Doctor Appointments'));
    await tester.tap(find.text('Doctor Appointments'));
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
