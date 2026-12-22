import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/features/mom/health/mom_health_view.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';

void main() {
  testWidgets(
      'MomHealthView renders Tracker tabs, 4 vitals cards, mood selector, and Eat well section',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MomHealthView(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    expect(find.text('Health'), findsOneWidget);
    expect(find.text('Log'), findsOneWidget);

    expect(find.text('Tracker'), findsOneWidget);
    expect(find.text('Diet'), findsOneWidget);
    expect(find.text('Exercise'), findsOneWidget);
    expect(find.text('Reminders'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);

    expect(find.text('Weight'), findsOneWidget);
    expect(find.text('62.4'), findsOneWidget);
    expect(find.text('Blood pressure'), findsOneWidget);
    expect(find.text('118/76'), findsOneWidget);
    expect(find.text('88'), findsOneWidget);
    expect(find.text('Hemoglobin'), findsOneWidget);
    expect(find.text('10.8'), findsOneWidget);

    expect(find.text('How are you feeling?'), findsOneWidget);
    expect(find.text('Calm'), findsOneWidget);
    expect(find.text('Happy'), findsOneWidget);

    // Tap Happy mood.
    await tester.ensureVisible(find.text('Happy'));
    await tester.tap(find.text('Happy'));
    await tester.pumpAndSettle();

    expect(find.text('Eat well this week'), findsOneWidget);
    expect(find.text('Ragi'), findsOneWidget);
    expect(find.text('Keerai'), findsOneWidget);
    expect(find.text('Dates'), findsOneWidget);
    expect(find.text('Avoid for now'), findsOneWidget);
    expect(find.text('Raw papaya'), findsOneWidget);

    // Switch to Exercise sub-tab.
    await tester.ensureVisible(find.text('Exercise'));
    await tester.tap(find.text('Exercise'));
    await tester.pumpAndSettle();
    expect(find.text('Prenatal Yoga'), findsOneWidget);
  });

  testWidgets('Tapping Health tab in MomHomeScreen displays MomHealthView in dark mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: const MomHomeScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.favorite_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(MomHealthView), findsOneWidget);
  });
}
