import 'package:material_ui/material_ui.dart';

import '../../../app/localization/language_controller.dart';

class DadChatMessage {
  const DadChatMessage({
    required this.id,
    required this.isUser,
    required this.content,
    required this.timestamp,
    this.followUps = const [],
  });

  final String id;
  final bool isUser;
  final String content;
  final DateTime timestamp;
  final List<String> followUps;
}

class DadConversation {
  const DadConversation({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.messages,
  });

  final String id;
  final String title;
  final DateTime updatedAt;
  final List<DadChatMessage> messages;

  DadConversation copyWith({
    String? title,
    DateTime? updatedAt,
    List<DadChatMessage>? messages,
  }) {
    return DadConversation(
      id: id,
      title: title ?? this.title,
      updatedAt: updatedAt ?? this.updatedAt,
      messages: messages ?? this.messages,
    );
  }
}

class DadPromptCategory {
  const DadPromptCategory({
    required this.title,
    required this.icon,
    required this.prompts,
  });

  final String title;
  final IconData icon;
  final List<String> prompts;
}

/// Display context for the assistant. The backend remains the source of
/// truth for pregnancy data and revalidates the authorized profile on every
/// AI request; these fields are never treated as trusted medical facts.
class DadAssistantContext {
  const DadAssistantContext({
    this.pregnancyWeek,
    this.expectedDeliveryDate,
    this.language = AppLanguage.english,
    this.dadDisplayName,
  });

  final int? pregnancyWeek;
  final String? expectedDeliveryDate;
  final AppLanguage language;
  final String? dadDisplayName;
}

/// Localized English & Tamil strings for the Dad AI Assistant.
class DadAssistantStrings {
  DadAssistantStrings._();

  static String title(AppLanguage lang) => lang == AppLanguage.tamil
      ? 'MomCare AI – அப்பா உதவியாளர்'
      : 'MomCare AI – Dad Assistant';

  static String subtitle(AppLanguage lang) => lang == AppLanguage.tamil
      ? 'அம்மா மற்றும் குழந்தை பராமரிப்பில் உங்கள் துணை'
      : 'Your companion for Mom and Baby Care';

  static String welcomeMessage(AppLanguage lang) => lang == AppLanguage.tamil
      ? 'வணக்கம் அப்பா! ❤️ அம்மாவை அன்புடன் பராமரிக்கவும், குழந்தையின் வளர்ச்சியைப் புரிந்துகொள்ளவும், தந்தைமைக்குத் தயாராகவும் நான் உதவுகிறேன்.'
      : 'Hey Dad! ❤️ I\'m here to help you support Mom, understand your baby\'s development, and prepare confidently for fatherhood.';

  static String disclaimer(AppLanguage lang) => lang == AppLanguage.tamil
      ? 'AI வழங்கும் தகவல்கள் கல்வி நோக்கத்திற்காக மட்டுமே. இது மருத்துவ ஆலோசனைக்கு மாற்றாகாது.'
      : 'AI-generated information is for educational purposes only. It does not replace professional medical advice.';

  static String urgentCareNotice(AppLanguage lang) => lang == AppLanguage.tamil
      ? 'கடுமையான வலி, அதிக இரத்தப்போக்கு, காய்ச்சல் அல்லது குழந்தையின் அசைவு குறைவது போன்ற அவசர அறிகுறிகள் இருந்தால் உடனடியாக மருத்துவரை அல்லது அவசர சேவையை அணுகவும்.'
      : 'If there are urgent warning signs such as heavy bleeding, severe pain, high fever, or reduced fetal movement, please contact a healthcare professional or emergency service promptly.';

  static String inputHint(AppLanguage lang) => lang == AppLanguage.tamil
      ? 'அம்மா அல்லது குழந்தை குறித்து கேளுங்கள்...'
      : 'Ask about Mom care, baby, or fatherhood...';

  static String followUpLabel(AppLanguage lang) => lang == AppLanguage.tamil
      ? 'தொடர்ந்து கேட்கலாம்'
      : 'Suggested follow-ups';

  static List<DadPromptCategory> categories(AppLanguage lang) {
    if (lang == AppLanguage.tamil) {
      return const [
        DadPromptCategory(
          title: 'அம்மா பராமரிப்பு',
          icon: Icons.favorite_rounded,
          prompts: [
            'கர்ப்ப காலத்தில் அம்மாவை எவ்வாறு ஆதரிக்கலாம்?',
            'அம்மா சோர்வாக இருக்கும்போது நான் எப்படி உதவலாம்?',
            'கர்ப்ப கால ஊட்டச்சத்து பற்றி நான் என்ன தெரிந்து கொள்ள வேண்டும்?',
          ],
        ),
        DadPromptCategory(
          title: 'குழந்தை பராமரிப்பு',
          icon: Icons.crib_rounded,
          prompts: [
            'இந்த வாரம் என் குழந்தை எப்படி வளர்கிறது?',
            'பிறந்த குழந்தையை வரவேற்க நான் எப்படித் தயாராகலாம்?',
            'பிறந்த குழந்தையின் சுகாதார அடிப்படைகள் என்ன?',
          ],
        ),
        DadPromptCategory(
          title: 'தந்தைமை',
          icon: Icons.family_restroom_rounded,
          prompts: [
            'நான் ஒரு ஆதரவான தந்தையாக எவ்வாறு இருக்கலாம்?',
            'அம்மாவிற்கு மனரீதியாக எப்படி ஆதரவு அளிக்கலாம்?',
            'பெற்றோர் பொறுப்பிற்கு நான் எப்படித் தயாராகலாம்?',
          ],
        ),
        DadPromptCategory(
          title: 'கர்ப்ப கால ஆதரவு',
          icon: Icons.calendar_month_rounded,
          prompts: [
            'வரவிருக்கும் மருத்துவ சந்திப்புகளுக்கு என்ன தயார் செய்ய வேண்டும்?',
            'கடைசி மூன்று மாதங்களில் அம்மாவிற்கு எப்படி உதவலாம்?',
            'பிரசவத்திற்கு முன் நாம் என்ன தயார் செய்ய வேண்டும்?',
          ],
        ),
      ];
    }

    return const [
      DadPromptCategory(
        title: 'Mom Care',
        icon: Icons.favorite_rounded,
        prompts: [
          'How can I support Mom during pregnancy?',
          'How can I help when Mom feels tired?',
          'What should I know about pregnancy nutrition?',
        ],
      ),
      DadPromptCategory(
        title: 'Baby Care',
        icon: Icons.crib_rounded,
        prompts: [
          'How is my baby developing this week?',
          'How should I prepare for my newborn?',
          'What are the basics of newborn hygiene?',
        ],
      ),
      DadPromptCategory(
        title: 'Fatherhood',
        icon: Icons.family_restroom_rounded,
        prompts: [
          'How can I become a supportive father?',
          'How can I emotionally support Mom?',
          'How can I prepare for parenthood?',
        ],
      ),
      DadPromptCategory(
        title: 'Pregnancy Support',
        icon: Icons.calendar_month_rounded,
        prompts: [
          'What should I prepare for upcoming appointments?',
          'How can I help Mom during the final trimester?',
          'What should we prepare before delivery?',
        ],
      ),
    ];
  }

  static bool containsUrgentSymptom(String text) {
    final lower = text.toLowerCase();
    const keywords = [
      'bleeding',
      'severe pain',
      'fever',
      'blurred vision',
      'not moving',
      'reduced movement',
      'இரத்தப்போக்கு',
      'காய்ச்சல்',
      'கடுமையான வலி',
    ];
    return keywords.any(lower.contains);
  }
}
