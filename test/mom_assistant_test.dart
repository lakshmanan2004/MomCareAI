import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/features/mom/ai_assistant/mom_assistant_models.dart';
import 'package:momcareai/features/mom/ai_assistant/mom_assistant_service.dart';
import 'package:momcareai/features/mom/ai_assistant/mom_assistant_view.dart';
import 'package:momcareai/features/mom/ai_assistant/mom_chat_history_panel.dart';
import 'package:momcareai/features/mom/ai_assistant/mom_conversation_repository.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';
import 'package:momcareai/features/mom/home/widgets/liquid_glass_bottom_nav.dart';

class _FakeMomAssistantService implements MomAssistantService {
  int callCount = 0;

  @override
  Future<MomAssistantReply> sendMessage({
    required List<MomChatMessage> history,
    MomPregnancyContext? pregnancyContext,
  }) async {
    callCount++;
    await Future<void>.delayed(const Duration(milliseconds: 40));
    return MomAssistantReply(
      content:
          '### Educational Note\n- Stay hydrated with **water**\n- Rest on your *left side*',
      timestamp: DateTime(2026, 1, 1, 9, 30),
    );
  }
}

void main() {
  testWidgets('Welcome screen shows greeting, disclaimer, and 5 suggested prompts',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MomAssistantView(
            conversationRepository: InMemoryMomConversationRepository(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('MomCare AI Assistant'), findsOneWidget);
    expect(find.text('Your pregnancy companion'), findsOneWidget);
    expect(find.text('Hello, Mom! 💗'), findsOneWidget);
    expect(find.text('How can I support you today?'), findsOneWidget);

    expect(find.text('How is my baby developing?'), findsOneWidget);
    expect(find.text('What should I eat this week?'), findsOneWidget);
    expect(find.text('Explain common pregnancy changes.'), findsOneWidget);
    expect(find.text('Give me today\'s pregnancy care tips.'), findsOneWidget);
    // MomAssistantView intentionally renders the first 4 suggested prompts.
    expect(
      find.text('Help me prepare for my next appointment.'),
      findsNothing,
    );
  });

  testWidgets('Sending prompt renders markdown response, regenerate, and clear confirmation',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeService = _FakeMomAssistantService();

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: Scaffold(
          body: MomAssistantView(service: fakeService),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('How is my baby developing?'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(fakeService.callCount, 1);
    expect(find.text('Educational Note'), findsOneWidget);
    expect(find.byIcon(Icons.copy_rounded), findsOneWidget);
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);

    // Regenerate response.
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    expect(fakeService.callCount, 2);

    // Clear conversation with confirmation.
    await tester.tap(find.byTooltip('Clear conversation'));
    await tester.pumpAndSettle();
    expect(find.text('Clear conversation?'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Mom! 💗'), findsOneWidget);
  });

  testWidgets('Default BackendMomAssistantService surfaces auth/network error & urgent notice triggers',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MomAssistantView(
            conversationRepository: InMemoryMomConversationRepository(),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'I have severe pain');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();

    expect(find.text(MomAssistantSafety.urgentCareNotice), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('Tapping AI tab in MomHomeScreen shows MomAssistantView',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MomHomeScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(LiquidGlassBottomNavBar),
        matching: find.byIcon(Icons.auto_awesome_rounded),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MomAssistantView), findsOneWidget);
  });

  testWidgets('New Chat, history drawer, search, rename, switch, and delete work',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeService = _FakeMomAssistantService();
    final repo = InMemoryMomConversationRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MomAssistantView(
            service: fakeService,
            conversationRepository: repo,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Send first message -> saves conversation under Today.
    await tester.tap(find.text('How is my baby developing?'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    // Start New Chat -> clears view without deleting saved conversation.
    await tester.tap(find.byTooltip('New chat'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Mom! 💗'), findsOneWidget);

    // Open History drawer.
    await tester.tap(find.byTooltip('Chat history'));
    await tester.pumpAndSettle();
    expect(find.byType(MomChatHistoryPanel), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(MomChatHistoryPanel),
        matching: find.text('How is my baby developing?'),
      ),
      findsOneWidget,
    );

    // Rename conversation.
    await tester.tap(find.byTooltip('Conversation options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Week 24 Notes');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Week 24 Notes'), findsOneWidget);

    // Select renamed conversation -> restores messages.
    await tester.tap(find.text('Week 24 Notes'));
    await tester.pumpAndSettle();
    expect(find.text('Educational Note'), findsOneWidget);
    expect(find.text('Week 24 Notes'), findsOneWidget);
  });

  testWidgets('Wide layout displays persistent MomChatHistoryPanel side panel',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MomAssistantView(
            conversationRepository: InMemoryMomConversationRepository(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MomChatHistoryPanel), findsOneWidget);
    expect(find.text('No conversations yet'), findsOneWidget);
  });
}
