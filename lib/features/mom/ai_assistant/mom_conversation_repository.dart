import 'mom_assistant_models.dart';

/// Repository contract for user-scoped AI conversation persistence & pagination.
///
/// Missing backend integration: FastAPI/Firestore endpoints for AI
/// conversations and messages are not yet implemented in `backend/app/main.py`.
abstract class MomConversationRepository {
  Future<List<MomConversation>> fetchConversations({
    int limit = 20,
    String? cursor,
  });

  Future<List<MomChatMessage>> fetchMessages(String conversationId);

  Future<MomConversation> saveConversation(
    MomConversation conversation,
    List<MomChatMessage> messages,
  );

  Future<MomConversation> renameConversation(
    String conversationId,
    String newTitle,
  );

  Future<void> deleteConversation(String conversationId);
}

/// Session-scoped in-memory implementation preserving isolated conversations
/// and message history until persistent FastAPI/Firestore endpoints exist.
class InMemoryMomConversationRepository implements MomConversationRepository {
  final Map<String, MomConversation> _conversations = {};
  final Map<String, List<MomChatMessage>> _messagesByConversation = {};

  @override
  Future<List<MomConversation>> fetchConversations({
    int limit = 20,
    String? cursor,
  }) async {
    final sorted = _conversations.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    var startIndex = 0;
    if (cursor != null) {
      final idx = sorted.indexWhere((c) => c.conversationId == cursor);
      if (idx >= 0) {
        startIndex = idx + 1;
      }
    }

    if (startIndex >= sorted.length) return const [];
    final endIndex = (startIndex + limit).clamp(0, sorted.length);
    return sorted.sublist(startIndex, endIndex);
  }

  @override
  Future<List<MomChatMessage>> fetchMessages(String conversationId) async {
    return List<MomChatMessage>.unmodifiable(
      _messagesByConversation[conversationId] ?? const [],
    );
  }

  @override
  Future<MomConversation> saveConversation(
    MomConversation conversation,
    List<MomChatMessage> messages,
  ) async {
    _conversations[conversation.conversationId] = conversation;
    _messagesByConversation[conversation.conversationId] =
        List<MomChatMessage>.from(messages);
    return conversation;
  }

  @override
  Future<MomConversation> renameConversation(
    String conversationId,
    String newTitle,
  ) async {
    final existing = _conversations[conversationId];
    if (existing == null) {
      throw StateError('Conversation not found: $conversationId');
    }
    final updated = existing.copyWith(
      title: newTitle.trim(),
      isCustomTitle: true,
    );
    _conversations[conversationId] = updated;
    return updated;
  }

  @override
  Future<void> deleteConversation(String conversationId) async {
    _conversations.remove(conversationId);
    _messagesByConversation.remove(conversationId);
  }
}
