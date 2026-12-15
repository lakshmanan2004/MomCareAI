import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/features/authentication/login_screen.dart';
import 'package:momcareai/features/dad/home/dad_home_screen.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';
import 'package:momcareai/features/portal_selection/portal_selection_screen.dart';

void main() {
  testWidgets('PortalSelectionScreen renders heading, subtitle, and both cards',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PortalSelectionScreen(bypassAuth: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome to MomCare AI'), findsOneWidget);
    expect(
      find.text('Choose your space for a more connected pregnancy journey.'),
      findsOneWidget,
    );
    expect(find.text('Mom Portal'), findsOneWidget);
    expect(
      find.text(
        'Your personal space for pregnancy care, health tracking and baby development.',
      ),
      findsOneWidget,
    );
    expect(find.text('Dad Portal'), findsOneWidget);
    expect(
      find.text(
        'Stay connected, support your partner and follow every special milestone.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Tapping Mom Portal shows selection feedback and opens MomHomeScreen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PortalSelectionScreen(bypassAuth: true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mom Portal'));
    await tester.pump();
    // Selection check icon appears immediately on tap.
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    // Advance past the 220ms selection feedback delay + 420ms transition.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.byType(MomHomeScreen), findsOneWidget);
  });

  testWidgets('Tapping Dad Portal opens DadHomeScreen in dark mode as well',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: const PortalSelectionScreen(bypassAuth: true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dad Portal'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.byType(DadHomeScreen), findsOneWidget);
  });

  testWidgets('Unauthenticated portal tap navigates to LoginScreen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PortalSelectionScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mom Portal'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
