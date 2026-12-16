/// Roles for messages in the MomCare AI Assistant conversation.
enum MomChatRole { user, assistant }

/// Delivery/lifecycle status of a chat message.
enum MomMessageStatus { sending, sent, error }

/// Date buckets for grouping conversation history.
enum MomConversationGroup { today, yesterday, previous7Days, older }

/// Typed error categories for AI Assistant backend communication.
enum MomAssistantErrorKind {
  backendNotConfigured,
  network,
  timeout,
  server,
  unauthorized,
  forbidden,
  rateLimited,
}

class MomAssistantException implements Exception {
  const MomAssistantException({
    required this.kind,
    required this.message,
  });

  final MomAssistantErrorKind kind;
  final String message;

  @override
  String toString() => message;
}

class MomChatMessage {
  const MomChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.timestamp,
    this.conversationId = '',
    this.status = MomMessageStatus.sent,
  });

  final String id;
  final MomChatRole role;
  final String content;
  final DateTime timestamp;
  final String conversationId;
  final MomMessageStatus status;
}

class MomConversation {
  const MomConversation({
    required this.conversationId,
    required this.userId,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.lastMessagePreview,
    this.isCustomTitle = false,
  });

  final String conversationId;
  final String userId;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String lastMessagePreview;
  final bool isCustomTitle;

  MomConversation copyWith({
    String? title,
    DateTime? updatedAt,
    String? lastMessagePreview,
    bool? isCustomTitle,
  }) {
    return MomConversation(
      conversationId: conversationId,
      userId: userId,
      title: title ?? this.title,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      isCustomTitle: isCustomTitle ?? this.isCustomTitle,
    );
  }

  /// Generates a concise title from the first user message.
  static String titleFromMessage(String message) {
    final normalized = message.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (normalized.length <= 36) return normalized;
    return '${normalized.substring(0, 33).trimRight()}...';
  }
}

/// Groups conversations into Today, Yesterday, Previous 7 Days, and Older.
Map<MomConversationGroup, List<MomConversation>> groupConversationsByDate(
  List<MomConversation> conversations, {
  DateTime? now,
}) {
  final reference = now ?? DateTime.now();
  final todayStart = DateTime(reference.year, reference.month, reference.day);
  final yesterdayStart = todayStart.subtract(const Duration(days: 1));
  final weekStart = todayStart.subtract(const Duration(days: 7));

  final grouped = <MomConversationGroup, List<MomConversation>>{
    MomConversationGroup.today: [],
    MomConversationGroup.yesterday: [],
    MomConversationGroup.previous7Days: [],
    MomConversationGroup.older: [],
  };

  for (final conv in conversations) {
    final updated = conv.updatedAt;
    if (!updated.isBefore(todayStart)) {
      grouped[MomConversationGroup.today]!.add(conv);
    } else if (!updated.isBefore(yesterdayStart)) {
      grouped[MomConversationGroup.yesterday]!.add(conv);
    } else if (!updated.isBefore(weekStart)) {
      grouped[MomConversationGroup.previous7Days]!.add(conv);
    } else {
      grouped[MomConversationGroup.older]!.add(conv);
    }
  }

  return grouped;
}

/// Optional pregnancy context passed only when authorized user data exists.
class MomPregnancyContext {
  const MomPregnancyContext({
    this.week,
    this.trimester,
    this.additionalContext,
    this.preferredLanguage = 'en',
  });

  final int? week;
  final String? trimester;
  final String? additionalContext;
  final String preferredLanguage;

  bool get hasAny =>
      week != null ||
      (trimester != null && trimester!.isNotEmpty) ||
      (additionalContext != null && additionalContext!.isNotEmpty);
}

class MomAssistantReply {
  const MomAssistantReply({
    required this.content,
    required this.timestamp,
    this.conversation,
  });

  final String content;
  final DateTime timestamp;
  final MomConversation? conversation;
}

/// Safety helper for educational disclaimers and urgent symptom recognition.
class MomAssistantSafety {
  MomAssistantSafety._();

  static const String educationalDisclaimer =
      'Educational pregnancy guidance only. MomCare AI does not diagnose, prescribe, or replace your doctor.';

  static const String urgentCareNotice =
      'If you are experiencing urgent symptoms (such as heavy bleeding, severe abdominal pain, high fever, vision changes, or decreased fetal movement), please contact your doctor or emergency medical services right away.';

  static const List<String> _urgentKeywords = [
    'bleeding',
    'hemorrhage',
    'severe pain',
    'chest pain',
    'blurred vision',
    'fainting',
    'seizure',
    'high fever',
    'not moving',
    'decreased movement',
    'reduced movement',
    'water broke',
  ];

  static bool containsUrgentSymptom(String text) {
    final lower = text.toLowerCase();
    return _urgentKeywords.any(lower.contains);
  }
}
