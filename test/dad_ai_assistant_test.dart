import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:momcareai/app/localization/language_controller.dart';
import 'package:momcareai/features/dad/ai_chat/dad_ai_assistant_view.dart';
import 'package:momcareai/features/dad/ai_chat/dad_assistant_models.dart';
import 'package:momcareai/features/dad/ai_chat/dad_assistant_service.dart';

class _FailingDadAssistantService implements DadAssistantService {
  @override
  Future<DadAssistantReply> sendMessage({
    required List<DadChatMessage> history,
    required DadAssistantContext context,
  }) async {
    throw Exception('Simulated network error');
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLanguageController.setLanguage(AppLanguage.english);
  });

  tearDown(() {
    AppLanguageController.setLanguage(AppLanguage.english);
  });

  testWidgets('DadAiAssistantView renders header, welcome, disclaimer, and 4 categories',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DadAiAssistantView(service: MockDadAssistantService()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('MomCare AI – Dad Assistant'), findsOneWidget);
    expect(find.text('Your companion for Mom and Baby Care'), findsOneWidget);
    expect(
      find.textContaining('Hey Dad! ❤️'),
      findsOneWidget,
    );
    expect(
      find.text(DadAssistantStrings.disclaimer(AppLanguage.english)),
      findsOneWidget,
    );
    expect(find.text('Mom Care'), findsOneWidget);
    expect(find.text('Baby Care'), findsOneWidget);
    expect(find.text('Fatherhood'), findsOneWidget);
    expect(find.text('Pregnancy Support'), findsOneWidget);
  });

  testWidgets('Suggested question, multiple messages, regenerate, new chat, history, and Tamil toggle work',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: const Scaffold(
          body: DadAiAssistantView(service: MockDadAssistantService()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Send suggested question.
    await tester.tap(find.text('How can I support Mom during pregnancy?'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.textContaining('Supporting Mom'), findsOneWidget);
    expect(find.text('Suggested follow-ups'), findsOneWidget);

    // Send another message via input bar.
    await tester.enterText(find.byType(TextField), 'How is baby developing?');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.textContaining('Baby Development'), findsOneWidget);

    // Regenerate response.
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.textContaining('Baby Development'), findsOneWidget);

    // New conversation.
    await tester.tap(find.byTooltip('New conversation'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hey Dad! ❤️'), findsOneWidget);

    // Open Chat History and verify saved conversation.
    await tester.tap(find.byTooltip('Chat history'));
    await tester.pumpAndSettle();
    expect(find.text('Chat History'), findsOneWidget);
    expect(find.text('4 messages'), findsOneWidget);
    await tester.tap(find.text('4 messages'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Baby Development'), findsOneWidget);

    // Switch to Tamil language.
    await tester.tap(find.byTooltip('New conversation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    expect(find.text('MomCare AI – அப்பா உதவியாளர்'), findsOneWidget);
    expect(find.textContaining('வணக்கம் அப்பா!'), findsOneWidget);
  });

  testWidgets('Urgent symptom notice and error/retry UI states work',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DadAiAssistantView(
            service: _FailingDadAssistantService(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Mom has severe pain');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();

    expect(
      find.text(DadAssistantStrings.urgentCareNotice(AppLanguage.english)),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
  });
}
