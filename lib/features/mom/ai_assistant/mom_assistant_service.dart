import '../../../core/network/ai_chat_api_client.dart';
import 'mom_assistant_models.dart';

/// Abstract service contract for the MomCare AI Assistant.
///
/// Implementations must communicate through the secure MomCare FastAPI backend
/// and must never embed Gemini API keys in the Flutter client.
abstract class MomAssistantService {
  Future<MomAssistantReply> sendMessage({
    required List<MomChatMessage> history,
    MomPregnancyContext? pregnancyContext,
  });
}

/// Production backend service adapter connected to `POST /api/v1/ai/chat`.
class BackendMomAssistantService implements MomAssistantService {
  const BackendMomAssistantService({this.apiClient});

  final AiChatApiClient? apiClient;

  AiChatApiClient get _client => apiClient ?? AiChatApiClient();

  @override
  Future<MomAssistantReply> sendMessage({
    required List<MomChatMessage> history,
    MomPregnancyContext? pregnancyContext,
    String? conversationId,
  }) async {
    final lastUser = history.lastWhere(
      (m) => m.role == MomChatRole.user,
      orElse: () => MomChatMessage(
        id: 'empty',
        role: MomChatRole.user,
        content: '',
        timestamp: DateTime.now(),
      ),
    );
    final language = pregnancyContext?.preferredLanguage == 'ta' ? 'ta' : 'en';
    final effectiveConvId = conversationId ??
        (lastUser.conversationId.isNotEmpty &&
                !lastUser.conversationId.startsWith('conv_')
            ? lastUser.conversationId
            : null);

    try {
      final response = await _client.sendMessage(
        conversationId: effectiveConvId,
        message: lastUser.content,
        language: language,
        pregnancyWeek: pregnancyContext?.week,
      );

      final assistantJson =
          response['assistant_message'] as Map<String, dynamic>? ?? const {};
      final convJson = response['conversation'] as Map<String, dynamic>?;

      final content = (assistantJson['content'] as String? ?? '').trim();
      if (content.isEmpty) {
        throw MomAssistantException(
          kind: MomAssistantErrorKind.server,
          message: language == 'ta'
              ? 'AI உதவியாளர் காலியான பதிலை அனுப்பியது. மீண்டும் முயற்சிக்கவும்.'
              : 'AI assistant returned an empty response. Please try again.',
        );
      }

      final timestamp =
          DateTime.tryParse(assistantJson['timestamp'] as String? ?? '') ??
              DateTime.now();

      MomConversation? conversation;
      if (convJson != null) {
        conversation = MomConversation(
          conversationId: convJson['conversation_id'] as String? ?? '',
          userId: convJson['uid'] as String? ?? '',
          title: convJson['title'] as String? ?? 'MomCare AI Chat',
          createdAt:
              DateTime.tryParse(convJson['created_at'] as String? ?? '') ??
                  DateTime.now(),
          updatedAt:
              DateTime.tryParse(convJson['updated_at'] as String? ?? '') ??
                  DateTime.now(),
          lastMessagePreview:
              convJson['last_message_preview'] as String? ?? content,
        );
      }

      return MomAssistantReply(
        content: content,
        timestamp: timestamp,
        conversation: conversation,
      );
    } on AiChatApiException catch (e) {
      throw MomAssistantException(
        kind: _mapErrorKind(e.kind),
        message: e.message,
      );
    }
  }

  MomAssistantErrorKind _mapErrorKind(AiChatApiErrorKind kind) {
    switch (kind) {
      case AiChatApiErrorKind.unauthorized:
        return MomAssistantErrorKind.unauthorized;
      case AiChatApiErrorKind.forbidden:
        return MomAssistantErrorKind.forbidden;
      case AiChatApiErrorKind.rateLimited:
        return MomAssistantErrorKind.rateLimited;
      case AiChatApiErrorKind.timeout:
        return MomAssistantErrorKind.timeout;
      case AiChatApiErrorKind.network:
        return MomAssistantErrorKind.network;
      case AiChatApiErrorKind.server:
        return MomAssistantErrorKind.server;
    }
  }
}
