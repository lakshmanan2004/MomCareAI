import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/features/mom/baby/baby_development_view.dart';
import 'package:momcareai/features/mom/baby/baby_names_screen.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';

void main() {
  testWidgets('BabyDevelopmentView displays overview, topics, and Mom body changes',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BabyDevelopmentView(initialWeek: 24),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    expect(find.text('Your baby'), findsOneWidget);
    expect(find.text('Week 24'), findsNWidgets(2));
    expect(find.text('2nd trimester'), findsOneWidget);
    expect(find.text('2nd Trimester'), findsOneWidget);
    expect(find.text('Educational Estimate'), findsOneWidget);
    expect(find.text('Size of a ear of corn'), findsOneWidget);

    expect(find.text('This week baby is...'), findsOneWidget);
    expect(find.text('Hearing your voice'), findsOneWidget);
    expect(find.text('Growing tiny nails'), findsOneWidget);
    expect(find.text('Sleeping & waking'), findsOneWidget);
    expect(find.text('Stronger heartbeat & kicks'), findsOneWidget);

    expect(find.text('Mom\'s body this week'), findsOneWidget);
    expect(find.text('Backache'), findsOneWidget);
    expect(find.text('Leg cramps'), findsOneWidget);

    expect(find.text('Kick Counter'), findsOneWidget);
    expect(find.text('Baby Name Ideas'), findsOneWidget);
  });

  testWidgets('Week navigation, week selector, expandable cards, and bookmark work',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: const Scaffold(
          body: BabyDevelopmentView(initialWeek: 24),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    // Tap Week 25 in the horizontal week selector.
    await tester.tap(find.text('25'));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.text('Week 25'), findsNWidgets(2));

    // Tap Week 23 in the horizontal week selector.
    await tester.tap(find.text('23'));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.text('Week 23'), findsNWidgets(2));

    // Bookmark toggle.
    await tester.tap(find.byTooltip('Bookmark week'));
    await tester.pump();
    expect(find.byTooltip('Remove bookmark'), findsOneWidget);

    // Tap Baby Name Ideas card to open BabyNamesScreen.
    final nameIdeasCard = find.text('Baby Name Ideas');
    await tester.ensureVisible(nameIdeasCard);
    await tester.tap(nameIdeasCard);
    await tester.pumpAndSettle();
    expect(find.byType(BabyNamesScreen), findsOneWidget);
    expect(find.text('Aadhya'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.favorite_border_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('Saved Favourites: 1'), findsOneWidget);
  });

  testWidgets('Tapping Baby tab in MomHomeScreen shows BabyDevelopmentView',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MomHomeScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Baby'));
    await tester.pumpAndSettle();
    expect(find.byType(BabyDevelopmentView), findsOneWidget);
  });

  testWidgets('BabyDevelopmentView renders without overflow on narrow 320px screen',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BabyDevelopmentView(initialWeek: 24),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Week 24'), findsNWidgets(2));
  });
}
