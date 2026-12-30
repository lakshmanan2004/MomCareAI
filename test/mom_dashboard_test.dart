import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/app/theme/theme_controller.dart';
import 'package:momcareai/features/mom/health/appointments_screen.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';
import 'package:momcareai/features/mom/home/widgets/liquid_glass_bottom_nav.dart';
import 'package:momcareai/features/mom/home/widgets/mom_portal_header.dart';

void main() {
  setUp(() {
    AppThemeController.setThemeMode(ThemeMode.light);
  });

  tearDown(() {
    AppThemeController.setThemeMode(ThemeMode.system);
  });

  Widget buildTestApp() {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeController.themeMode,
      builder: (context, mode, _) {
        return MaterialApp(
          themeMode: mode,
          theme: ThemeData.light(useMaterial3: true),
          darkTheme: ThemeData.dark(useMaterial3: true),
          home: const MomHomeScreen(),
        );
      },
    );
  }

  testWidgets('MomHomeScreen renders header, overview, 6 features, and wellness',
      (WidgetTester tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.byType(MomPortalHeader), findsOneWidget);
    expect(find.text('MomCare AI'), findsOneWidget);
    expect(find.textContaining('Mom!'), findsOneWidget);
    expect(find.text('One beautiful day at a time.'), findsOneWidget);
    expect(find.text('Week 24'), findsOneWidget);
    expect(find.text('Sample Preview'), findsNWidgets(2));

    expect(find.text('Baby’s Weekly Growth'), findsOneWidget);
    expect(find.text('Reports & Medical Records'), findsOneWidget);
    expect(find.text('Doctor Appointments'), findsOneWidget);
    expect(find.text('Food & Nutrition'), findsOneWidget);

    await tester.ensureVisible(find.text('View All Features'));
    await tester.tap(find.text('View All Features'));
    await tester.pumpAndSettle();
    expect(find.text('How are you feeling?'), findsOneWidget);
    expect(find.text('Count Baby Movements'), findsOneWidget);

    expect(find.text('Water Intake'), findsOneWidget);
    expect(find.text('5 / 8 glasses'), findsOneWidget);
    expect(find.text('Daily Wellness Checklist'), findsOneWidget);
  });

  testWidgets('Water intake, checklist, theme toggle, tabs, and feature navigation work',
      (WidgetTester tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.byType(LiquidGlassBottomNavBar), findsOneWidget);
    final nav = find.byType(LiquidGlassBottomNavBar);
    expect(find.text('Home'), findsOneWidget);
    expect(find.descendant(of: nav, matching: find.byIcon(Icons.home_rounded)), findsOneWidget);
    expect(find.descendant(of: nav, matching: find.byIcon(Icons.crib_rounded)), findsOneWidget);
    expect(find.descendant(of: nav, matching: find.byIcon(Icons.favorite_rounded)), findsOneWidget);
    expect(find.descendant(of: nav, matching: find.byIcon(Icons.auto_awesome_rounded)), findsOneWidget);
    expect(find.descendant(of: nav, matching: find.byIcon(Icons.person_rounded)), findsOneWidget);

    // Toggle Light -> Dark mode via header button.
    expect(AppThemeController.themeMode.value, ThemeMode.light);
    await tester.tap(find.byIcon(Icons.dark_mode_rounded));
    await tester.pumpAndSettle();
    expect(AppThemeController.themeMode.value, ThemeMode.dark);

    // Increment water intake.
    final addButton = find.byIcon(Icons.add_rounded);
    await tester.ensureVisible(addButton);
    await tester.tap(addButton);
    await tester.pump();
    expect(find.text('6 / 8 glasses'), findsOneWidget);

    // Toggle a checklist item.
    final stretchItem = find.text('10-min gentle stretch');
    await tester.ensureVisible(stretchItem);
    await tester.tap(stretchItem);
    await tester.pump();
    expect(find.text('2/3'), findsOneWidget);

    // Tap AI destination in LiquidGlassBottomNavBar.
    await tester.tap(
      find.descendant(
        of: nav,
        matching: find.byIcon(Icons.auto_awesome_rounded),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MomPortalHeader), findsOneWidget);
    expect(find.text('MomCare AI Assistant'), findsOneWidget);

    // Tap Home destination and verify water intake state was preserved.
    await tester.tap(
      find.descendant(of: nav, matching: find.byIcon(Icons.home_rounded)),
    );
    await tester.pumpAndSettle();
    expect(find.text('6 / 8 glasses'), findsOneWidget);

    // Drag horizontally on the bottom nav bar from Home toward Baby/Health.
    final navBar = find.byType(LiquidGlassBottomNavBar);
    await tester.drag(navBar, const Offset(160, 0));
    await tester.pumpAndSettle();
    expect(find.text('Good morning!'), findsNothing);

    // Return to Home via tap and open a Quick Access feature card.
    await tester.tap(
      find.descendant(of: nav, matching: find.byIcon(Icons.home_rounded)),
    );
    await tester.pumpAndSettle();
    final appointmentsCard = find.text('Doctor Appointments');
    await tester.ensureVisible(appointmentsCard);
    await tester.tap(appointmentsCard);
    await tester.pumpAndSettle();
    expect(find.byType(AppointmentsDashboardScreen), findsOneWidget);
  });
}
