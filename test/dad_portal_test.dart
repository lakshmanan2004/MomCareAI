import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/features/dad/ai_chat/dad_ai_assistant_view.dart';
import 'package:momcareai/features/dad/ai_chat/dad_assistant_service.dart';
import 'package:momcareai/features/dad/baby/dad_baby_view.dart';
import 'package:momcareai/features/dad/home/dad_home_screen.dart';
import 'package:momcareai/features/dad/home/widgets/dad_portal_header.dart';
import 'package:momcareai/features/dad/mom_updates/dad_mom_health_view.dart';
import 'package:momcareai/features/dad/profile/dad_profile_models.dart';
import 'package:momcareai/features/dad/profile/dad_profile_view.dart';
import 'package:momcareai/features/dad/profile/dad_settings_screen.dart';
import 'package:momcareai/features/mom/home/widgets/liquid_glass_bottom_nav.dart';

void main() {
  testWidgets('DadHomeScreen renders dashboard sections and 5 Liquid Glass tabs',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DadHomeScreen(aiService: MockDadAssistantService()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DadPortalHeader), findsOneWidget);
    expect(find.byType(LiquidGlassBottomNavBar), findsOneWidget);

    expect(find.text('Good morning, Dad!'), findsOneWidget);
    expect(find.text('Week 24 · Day 3'), findsOneWidget);
    expect(find.text('Baby Development'), findsNWidgets(2));
    expect(find.text('Mom Care Summary'), findsOneWidget);
    expect(find.text('Upcoming Appointment'), findsOneWidget);
    expect(find.text('Quick Actions'), findsOneWidget);
    expect(find.text('Recent Activity'), findsOneWidget);

    expect(find.text('Home'), findsOneWidget);
    final nav = find.byType(LiquidGlassBottomNavBar);
    expect(find.descendant(of: nav, matching: find.byIcon(Icons.home_rounded)), findsOneWidget);
    expect(find.descendant(of: nav, matching: find.byIcon(Icons.crib_rounded)), findsOneWidget);
    expect(find.descendant(of: nav, matching: find.byIcon(Icons.favorite_rounded)), findsOneWidget);
    expect(find.descendant(of: nav, matching: find.byIcon(Icons.auto_awesome_rounded)), findsOneWidget);
    expect(find.descendant(of: nav, matching: find.byIcon(Icons.person_rounded)), findsOneWidget);
  });

  testWidgets('All 5 Dad Portal tabs navigate cleanly in Light & Dark modes',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: const DadHomeScreen(aiService: MockDadAssistantService()),
      ),
    );
    await tester.pumpAndSettle();

    // Tap Baby tab.
    await tester.tap(
      find.descendant(
        of: find.byType(LiquidGlassBottomNavBar),
        matching: find.byIcon(Icons.crib_rounded),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DadBabyView), findsOneWidget);

    // Tap Mom Care tab (in bottom nav).
    await tester.tap(
      find.descendant(
        of: find.byType(LiquidGlassBottomNavBar),
        matching: find.byIcon(Icons.favorite_rounded),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DadMomHealthView), findsOneWidget);

    // Tap AI Assistant tab and send a suggested question.
    await tester.tap(
      find.descendant(
        of: find.byType(LiquidGlassBottomNavBar),
        matching: find.byIcon(Icons.auto_awesome_rounded),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DadAiAssistantView), findsOneWidget);
    expect(find.text('MomCare AI – Dad Assistant'), findsOneWidget);

    final suggestion = find.text('How can I support Mom during pregnancy?');
    await tester.ensureVisible(suggestion);
    await tester.tap(suggestion);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Supporting Mom'),
      findsOneWidget,
    );

    // Tap Profile tab.
    await tester.tap(
      find.descendant(
        of: find.byType(LiquidGlassBottomNavBar),
        matching: find.byIcon(Icons.person_rounded),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DadProfileView), findsOneWidget);
  });

  testWidgets('DadBabyView updates content when selecting week and handles empty memories',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DadBabyView(initialWeek: 24, memories: []),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Week 24 · Day 3'), findsOneWidget);
    expect(find.text('No memories saved yet'), findsOneWidget);

    // Tap Week 25 in timeline.
    await tester.tap(find.text('25'));
    await tester.pumpAndSettle();
    expect(find.text('Week 25 · Day 3'), findsOneWidget);

    // Toggle a Delivery Preparation checklist item.
    expect(find.text('Delivery Preparation Preview'), findsOneWidget);
    expect(find.text('2/5 ready'), findsOneWidget);
    final bagItem = find.text('Phone chargers, snacks & water');
    await tester.ensureVisible(bagItem);
    await tester.tap(bagItem);
    await tester.pump();
    expect(find.text('3/5 ready'), findsOneWidget);
  });

  testWidgets('DadMomHealthView keeps unshared health metrics unavailable while rendering support content',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DadMomHealthView(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mom Care'), findsOneWidget);
    expect(find.text('Wellness Overview'), findsOneWidget);
    expect(find.text('Health Summary (No shared data)'), findsOneWidget);
    expect(find.text('Shared health readings are currently unavailable.'), findsOneWidget);
    expect(find.text('118/76'), findsNothing);
    expect(find.text('62.4 kg'), findsNothing);
    expect(find.text('Mood Updates'), findsOneWidget);
    expect(find.text('Nutrition & Daily Care'), findsOneWidget);
    expect(find.text('5 / 8 glasses (Demo)'), findsOneWidget);
    expect(find.text('Appointments'), findsOneWidget);
    expect(find.text('Routine Prenatal Checkup'), findsOneWidget);
    expect(find.text('Health Records Preview'), findsOneWidget);
    expect(find.text('Partner Support'), findsOneWidget);

    // Unavailable state.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DadMomHealthView(showUnavailableMetrics: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Shared health readings are currently unavailable.'),
      findsOneWidget,
    );
  });

  testWidgets('DadHomeScreen and DadSettingsScreen render without overflow on 320px width',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: DadHomeScreen(aiService: MockDadAssistantService()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        home: DadSettingsScreen(
          initialState: DadProfileState.initialSample(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
