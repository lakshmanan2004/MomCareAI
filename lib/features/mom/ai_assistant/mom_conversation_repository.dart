import '../../../core/network/ai_chat_api_client.dart';
import '../../../core/security/account_session_cleanup.dart';
import 'mom_assistant_models.dart';

/// Repository contract for user-scoped AI conversation persistence & pagination.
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

/// FastAPI-backed conversation repository reading user-scoped Mom AI
/// conversations from Firestore via `/api/v1/ai/conversations`.
class BackendMomConversationRepository implements MomConversationRepository {
  BackendMomConversationRepository({this.apiClient}) {
    AccountSessionCleanup.register(this, _clearLocalOverrides);
  }

  final AiChatApiClient? apiClient;
  final Map<String, String> _localTitleOverrides = {};
  final Set<String> _hiddenDeletedIds = {};

  void _clearLocalOverrides() {
    _localTitleOverrides.clear();
    _hiddenDeletedIds.clear();
  }

  AiChatApiClient get _client => apiClient ?? AiChatApiClient();

  @override
  Future<List<MomConversation>> fetchConversations({
    int limit = 20,
    String? cursor,
  }) async {
    final response = await _client.fetchConversations(
      limit: limit,
      cursor: cursor,
    );
    final rawList = response['conversations'] as List<dynamic>? ?? const [];
    final results = <MomConversation>[];
    for (final item in rawList) {
      if (item is! Map<String, dynamic>) continue;
      final id = item['conversation_id'] as String? ?? '';
      if (id.isEmpty || _hiddenDeletedIds.contains(id)) continue;
      final overrideTitle = _localTitleOverrides[id];
      results.add(
        MomConversation(
          conversationId: id,
          userId: item['uid'] as String? ?? '',
          title: overrideTitle ?? (item['title'] as String? ?? 'MomCare AI Chat'),
          createdAt:
              DateTime.tryParse(item['created_at'] as String? ?? '') ??
                  DateTime.now(),
          updatedAt:
              DateTime.tryParse(item['updated_at'] as String? ?? '') ??
                  DateTime.now(),
          lastMessagePreview: item['last_message_preview'] as String? ?? '',
          isCustomTitle: overrideTitle != null,
        ),
      );
    }
    return results;
  }

  @override
  Future<List<MomChatMessage>> fetchMessages(String conversationId) async {
    final response = await _client.fetchConversationDetail(conversationId);
    final rawMessages = response['messages'] as List<dynamic>? ?? const [];
    final messages = <MomChatMessage>[];
    for (final item in rawMessages) {
      if (item is! Map<String, dynamic>) continue;
      messages.add(
        MomChatMessage(
          id: item['message_id'] as String? ??
              'msg_${DateTime.now().microsecondsSinceEpoch}',
          conversationId: conversationId,
          role: item['role'] == 'assistant'
              ? MomChatRole.assistant
              : MomChatRole.user,
          content: item['content'] as String? ?? '',
          timestamp:
              DateTime.tryParse(item['timestamp'] as String? ?? '') ??
                  DateTime.now(),
          status: MomMessageStatus.sent,
        ),
      );
    }
    return messages;
  }

  @override
  Future<MomConversation> saveConversation(
    MomConversation conversation,
    List<MomChatMessage> messages,
  ) async {
    // Messages are persisted atomically on the backend during POST /api/v1/ai/chat.
    return conversation;
  }

  @override
  Future<MomConversation> renameConversation(
    String conversationId,
    String newTitle,
  ) async {
    final trimmed = newTitle.trim();
    final response = await _client.renameConversation(conversationId, trimmed);
    _localTitleOverrides.remove(conversationId);
    final now = DateTime.now();
    return MomConversation(
      conversationId: response['conversation_id'] as String? ?? conversationId,
      userId: response['uid'] as String? ?? '',
      title: response['title'] as String? ?? trimmed,
      createdAt:
          DateTime.tryParse(response['created_at'] as String? ?? '') ?? now,
      updatedAt:
          DateTime.tryParse(response['updated_at'] as String? ?? '') ?? now,
      lastMessagePreview: response['last_message_preview'] as String? ?? '',
      isCustomTitle: true,
    );
  }

  @override
  Future<void> deleteConversation(String conversationId) async {
    await _client.deleteConversation(conversationId);
    _hiddenDeletedIds.remove(conversationId);
    _localTitleOverrides.remove(conversationId);
  }
}
