import '../../../app/localization/language_controller.dart';
import 'dad_assistant_models.dart';

class DadAssistantReply {
  const DadAssistantReply({
    required this.content,
    required this.followUps,
    required this.timestamp,
  });

  final String content;
  final List<String> followUps;
  final DateTime timestamp;
}

/// Abstract service interface for Dad AI Assistant responses.
///
/// Designed so Gemini backend integration can replace [MockDadAssistantService]
/// without changing UI presentation or conversation state.
abstract class DadAssistantService {
  Future<DadAssistantReply> sendMessage({
    required List<DadChatMessage> history,
    required DadAssistantContext context,
  });
}

/// Local mock response provider (no Gemini API calls).
class MockDadAssistantService implements DadAssistantService {
  const MockDadAssistantService();

  @override
  Future<DadAssistantReply> sendMessage({
    required List<DadChatMessage> history,
    required DadAssistantContext context,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 280));
    final lastUserText = history.lastWhere((m) => m.isUser).content;
    final lower = lastUserText.toLowerCase();
    final isTamil = context.language == AppLanguage.tamil;
    final weekLabel = context.pregnancyWeek != null
        ? 'Week ${context.pregnancyWeek}'
        : 'this stage';

    if (isTamil) {
      if (lower.contains('மருத்துவ') || lower.contains('பிரசவ')) {
        return DadAssistantReply(
          content:
              '### மருத்துவமனை & சந்திப்பு தயாரிப்பு (மாதிரி வழிகாட்டி)\n- மருத்துவக் கோப்புகள் மற்றும் அடையாள அட்டைகளைத் தயாராக வைக்கவும்\n- மருத்துவரிடம் கேட்க வேண்டிய கேள்விகளைக் குறிப்பெடுக்கவும்\n- அம்மா மற்றும் குழந்தைக்குத் தேவையான உடைகளை முன்கூட்டியே அடுக்கவும்',
          followUps: const [
            'மருத்துவமனை பையில் என்ன வைக்க வேண்டும்?',
            'அம்மாவிற்கு மனரீதியாக எப்படி ஆதரவு அளிக்கலாம்?',
          ],
          timestamp: DateTime.now(),
        );
      }

      return DadAssistantReply(
        content:
            '### அப்பா வழிகாட்டி (மாதிரி பதில்)\n- அம்மாவிற்கு குடிக்கத் தண்ணீர் மற்றும் சத்தான சிற்றுண்டி அருகில் வைக்கவும்\n- தினசரி சிறு நடைப்பயிற்சி மற்றும் ஓய்வில் உடன் இருக்கவும்\n- அம்மாவின் உணர்வுகளைக் கவனமாகக் கேட்டு அன்புடன் ஆதரவு அளிக்கவும்',
        followUps: const [
          'இந்த வாரம் என் குழந்தை எப்படி வளர்கிறது?',
          'கடைசி மூன்று மாதங்களில் அம்மாவிற்கு எப்படி உதவலாம்?',
        ],
        timestamp: DateTime.now(),
      );
    }

    if (lower.contains('baby') || lower.contains('developing')) {
      return DadAssistantReply(
        content:
            '### Baby Development ($weekLabel Preview)\n- Baby is growing steadily and becoming more responsive to familiar voices\n- Talking, reading, or playing soft music near Mom\'s bump is a wonderful way to bond',
        followUps: const [
          'How should I prepare for my newborn?',
          'How can I support Mom during pregnancy?',
        ],
        timestamp: DateTime.now(),
      );
    }

    if (lower.contains('appointment') ||
        lower.contains('delivery') ||
        lower.contains('newborn') ||
        lower.contains('hygiene')) {
      return DadAssistantReply(
        content:
            '### Practical Dad Checklist (Demo)\n- Keep prenatal clinic records and ID cards organized\n- Pack comfortable clothes, phone chargers, and snacks for delivery day\n- Practice gentle swaddling and safe sleep basics before baby arrives',
        followUps: const [
          'What should I know about pregnancy nutrition?',
          'How can I emotionally support Mom?',
        ],
        timestamp: DateTime.now(),
      );
    }

    return DadAssistantReply(
      content:
          '### Supporting Mom ($weekLabel Demo)\n- Keep hydration and balanced snacks within easy reach\n- Take over tiring evening chores so Mom can rest comfortably\n- Listen patiently without rushing to fix things—presence matters most',
      followUps: const [
        'What should I prepare for upcoming appointments?',
        'How can I help when Mom feels tired?',
      ],
      timestamp: DateTime.now(),
    );
  }
}
