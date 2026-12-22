import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'mom_assistant_models.dart';
import 'mom_assistant_service.dart';
import 'mom_chat_history_panel.dart';
import 'mom_conversation_repository.dart';
import 'mom_markdown_text.dart';

/// AI Pregnancy Care Assistant view for the Mom Portal's AI tab with full
/// conversation management (New Chat, History Drawer/Side Panel, Search,
/// Rename, Delete, and isolated conversation context).
class MomAssistantView extends StatefulWidget {
  const MomAssistantView({
    super.key,
    this.service = const BackendMomAssistantService(),
    this.conversationRepository,
    this.pregnancyContext,
    this.currentUserId = 'local_mom',
  });

  final MomAssistantService service;
  final MomConversationRepository? conversationRepository;
  final MomPregnancyContext? pregnancyContext;
  final String currentUserId;

  @override
  State<MomAssistantView> createState() => _MomAssistantViewState();
}

class _MomAssistantViewState extends State<MomAssistantView>
    with SingleTickerProviderStateMixin {
  late final MomConversationRepository _repository;
  late final TextEditingController _inputController;
  late final ScrollController _scrollController;
  late final AnimationController _typingController;

  List<MomConversation> _conversations = [];
  MomConversation? _activeConversation;
  late String _draftConversationId;
  final List<MomChatMessage> _messages = [];

  bool _isSending = false;
  bool _isHistoryLoading = true;
  String? _historyError;
  bool _showUrgentCareNotice = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _repository = widget.conversationRepository ??
        (widget.service is BackendMomAssistantService
            ? BackendMomConversationRepository()
            : InMemoryMomConversationRepository());
    _draftConversationId = _generateConversationId();
    _inputController = TextEditingController();
    _scrollController = ScrollController();
    _typingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _loadConversations();
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    _typingController.dispose();
    super.dispose();
  }

  String _generateConversationId() =>
      'conv_${DateTime.now().microsecondsSinceEpoch}';

  String get _currentConversationId =>
      _activeConversation?.conversationId ?? _draftConversationId;

  Future<void> _loadConversations() async {
    setState(() {
      _isHistoryLoading = true;
      _historyError = null;
    });

    try {
      final list = await _repository.fetchConversations();
      if (!mounted) return;
      setState(() {
        _conversations = list;
        _isHistoryLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _historyError = 'Unable to load chat history.';
        _isHistoryLoading = false;
      });
    }
  }

  void _startNewChat() {
    if (_activeConversation == null && _messages.isEmpty) {
      return;
    }
    _typingController.stop();
    setState(() {
      _activeConversation = null;
      _draftConversationId = _generateConversationId();
      _messages.clear();
      _isSending = false;
      _errorMessage = null;
      _showUrgentCareNotice = false;
    });
  }

  Future<void> _selectConversation(MomConversation conversation) async {
    final loadedMessages =
        await _repository.fetchMessages(conversation.conversationId);
    if (!mounted) return;

    _typingController.stop();
    setState(() {
      _activeConversation = conversation;
      _messages
        ..clear()
        ..addAll(loadedMessages);
      _isSending = false;
      _errorMessage = null;
      _showUrgentCareNotice = _messages.any(
        (m) =>
            m.role == MomChatRole.user &&
            MomAssistantSafety.containsUrgentSymptom(m.content),
      );
    });
    _scrollToBottom();
  }

  Future<void> _persistConversationState(String latestContent) async {
    final now = DateTime.now();
    final existing = _activeConversation;

    final updated = existing == null
        ? MomConversation(
            conversationId: _draftConversationId,
            userId: widget.currentUserId,
            title: MomConversation.titleFromMessage(latestContent),
            createdAt: now,
            updatedAt: now,
            lastMessagePreview: latestContent,
          )
        : existing.copyWith(
            updatedAt: now,
            lastMessagePreview: latestContent,
          );

    try {
      await _repository.saveConversation(
        updated,
        List<MomChatMessage>.unmodifiable(_messages),
      );
      final refreshed = await _repository.fetchConversations();
      if (!mounted) return;
      setState(() {
        _activeConversation = updated;
        _conversations = refreshed;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _activeConversation = updated;
      });
    }
  }

  Future<void> _renameConversation(
    MomConversation conversation,
    String newTitle,
  ) async {
    final updated = await _repository.renameConversation(
      conversation.conversationId,
      newTitle,
    );
    final refreshed = await _repository.fetchConversations();
    if (!mounted) return;
    setState(() {
      _conversations = refreshed;
      if (_activeConversation?.conversationId == updated.conversationId) {
        _activeConversation = updated;
      }
    });
  }

  Future<void> _deleteConversation(MomConversation conversation) async {
    await _repository.deleteConversation(conversation.conversationId);
    final refreshed = await _repository.fetchConversations();
    if (!mounted) return;

    final deletedActive =
        _activeConversation?.conversationId == conversation.conversationId;
    setState(() {
      _conversations = refreshed;
      if (deletedActive) {
        _activeConversation = null;
        _draftConversationId = _generateConversationId();
        _messages.clear();
        _errorMessage = null;
        _showUrgentCareNotice = false;
      }
    });
  }

  void _openHistoryDrawer(MomDashboardPalette palette) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return FractionallySizedBox(
              heightFactor: 0.78,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                child: MomChatHistoryPanel(
                  palette: palette,
                  conversations: _conversations,
                  activeConversationId: _activeConversation?.conversationId,
                  isLoading: _isHistoryLoading,
                  errorMessage: _historyError,
                  onRetry: () async {
                    await _loadConversations();
                    setSheetState(() {});
                  },
                  onNewChat: () {
                    Navigator.of(sheetContext).pop();
                    _startNewChat();
                  },
                  onSelectConversation: (conv) async {
                    Navigator.of(sheetContext).pop();
                    await _selectConversation(conv);
                  },
                  onRenameConversation: (conv, newTitle) async {
                    await _renameConversation(conv, newTitle);
                    setSheetState(() {});
                  },
                  onDeleteConversation: (conv) async {
                    await _deleteConversation(conv);
                    setSheetState(() {});
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _sendMessage([String? presetText]) async {
    final text = (presetText ?? _inputController.text).trim();
    if (text.isEmpty || _isSending) return;

    if (presetText == null) {
      _inputController.clear();
    }

    final convId = _currentConversationId;
    final userMessage = MomChatMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      conversationId: convId,
      role: MomChatRole.user,
      content: text,
      timestamp: DateTime.now(),
      status: MomMessageStatus.sent,
    );

    _typingController.repeat();
    setState(() {
      _messages.add(userMessage);
      _isSending = true;
      _errorMessage = null;
      if (MomAssistantSafety.containsUrgentSymptom(text)) {
        _showUrgentCareNotice = true;
      }
    });
    _scrollToBottom();

    if (_repository is! BackendMomConversationRepository) {
      await _persistConversationState(text);
    }
    await _requestAssistantReply();
  }

  Future<void> _requestAssistantReply() async {
    final langCode = AppLocalizations.of(context).locale.languageCode;
    final baseContext = widget.pregnancyContext;
    final contextualized = MomPregnancyContext(
      week: baseContext?.week,
      trimester: baseContext?.trimester,
      additionalContext: baseContext?.additionalContext,
      preferredLanguage: langCode,
    );
    try {
      final service = widget.service;
      final reply = service is BackendMomAssistantService
          ? await service.sendMessage(
              history: List<MomChatMessage>.unmodifiable(_messages),
              pregnancyContext: contextualized,
              conversationId: _activeConversation?.conversationId,
            )
          : await service.sendMessage(
              history: List<MomChatMessage>.unmodifiable(_messages),
              pregnancyContext: contextualized,
            );
      if (!mounted) return;

      _typingController.stop();
      final resolvedConvId =
          reply.conversation?.conversationId ?? _currentConversationId;
      setState(() {
        if (reply.conversation != null) {
          _activeConversation = reply.conversation;
        }
        _messages.add(
          MomChatMessage(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            conversationId: resolvedConvId,
            role: MomChatRole.assistant,
            content: reply.content,
            timestamp: reply.timestamp,
            status: MomMessageStatus.sent,
          ),
        );
        _isSending = false;
      });
      await _persistConversationState(reply.content);
      _scrollToBottom();
    } on MomAssistantException catch (e) {
      if (!mounted) return;
      _typingController.stop();
      setState(() {
        _errorMessage = e.message;
        _isSending = false;
      });
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      _typingController.stop();
      setState(() {
        _errorMessage =
            'Something went wrong while connecting to MomCare AI. Please try again.';
        _isSending = false;
      });
      _scrollToBottom();
    }
  }

  Future<void> _regenerateLastResponse() async {
    if (_isSending || _messages.isEmpty) return;

    if (_messages.last.role == MomChatRole.assistant) {
      _typingController.repeat();
      setState(() {
        _messages.removeLast();
        _isSending = true;
        _errorMessage = null;
      });
      await _requestAssistantReply();
    }
  }

  Future<void> _retryLastRequest() async {
    if (_isSending || _messages.isEmpty) return;
    _typingController.repeat();
    setState(() {
      _isSending = true;
      _errorMessage = null;
    });
    await _requestAssistantReply();
  }

  Future<void> _confirmClearConversation(MomDashboardPalette palette) async {
    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: palette.scaffoldBackground,
          title: Text(
            'Clear conversation?',
            style: TextStyle(
              color: palette.titleColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            'This will remove all messages from your current chat.',
            style: TextStyle(color: palette.subtitleColor),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Cancel',
                style: TextStyle(color: palette.subtitleColor),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                'Clear',
                style: TextStyle(
                  color: palette.accentColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (shouldClear == true && mounted) {
      final active = _activeConversation;
      if (active != null) {
        await _deleteConversation(active);
      } else {
        setState(() {
          _messages.clear();
          _errorMessage = null;
          _showUrgentCareNotice = false;
        });
      }
    }
  }

  Future<void> _copyMessage(String content) async {
    await Clipboard.setData(ClipboardData(text: content));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Response copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  String _formatTime(DateTime time) {
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final navClearance = bottomInset > 0 ? 12.0 : 114.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final showSidePanel = constraints.maxWidth >= 720;

        final chatArea = Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                // Contextual title + History + New Chat bar.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    children: [
                      if (!showSidePanel) ...[
                        _HeaderActionButton(
                          palette: palette,
                          tooltip: 'Chat history',
                          icon: Icons.history_rounded,
                          onTap: () => _openHistoryDrawer(palette),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _activeConversation?.title ??
                                  'MomCare AI Assistant',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.35,
                                color: palette.titleColor,
                              ),
                            ),
                            Text(
                              'Your pregnancy companion',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.subtitleColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _HeaderActionButton(
                        palette: palette,
                        tooltip: 'New chat',
                        icon: Icons.add_comment_outlined,
                        onTap: _startNewChat,
                      ),
                      if (_messages.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        _HeaderActionButton(
                          palette: palette,
                          tooltip: 'Clear conversation',
                          icon: Icons.delete_outline_rounded,
                          onTap: () => _confirmClearConversation(palette),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_showUrgentCareNotice)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD64550).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color:
                              const Color(0xFFD64550).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.health_and_safety_rounded,
                            size: 18,
                            color: Color(0xFFD64550),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              AppLocalizations.of(context).aiUrgentCareNotice,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.38,
                                color: palette.titleColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: _messages.isEmpty &&
                          !_isSending &&
                          _errorMessage == null
                      ? _buildWelcomeScreen(palette)
                      : _buildChatList(palette, isDark),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 6, 16, navClearance),
                  child: _buildInputBar(palette, isDark),
                ),
              ],
            ),
          ),
        );

        if (!showSidePanel) return chatArea;

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Row(
            children: [
              SizedBox(
                width: 280,
                child: Padding(
                  padding: EdgeInsets.only(bottom: navClearance),
                  child: MomChatHistoryPanel(
                    palette: palette,
                    conversations: _conversations,
                    activeConversationId: _activeConversation?.conversationId,
                    isLoading: _isHistoryLoading,
                    errorMessage: _historyError,
                    onRetry: _loadConversations,
                    onNewChat: _startNewChat,
                    onSelectConversation: _selectConversation,
                    onRenameConversation: _renameConversation,
                    onDeleteConversation: _deleteConversation,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(child: chatArea),
            ],
          ),
        );
      },
    );
  }

  Widget _buildWelcomeScreen(MomDashboardPalette palette) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MomGlassCard(
            palette: palette,
            borderRadius: 26,
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.badgeFill,
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 28,
                    color: palette.accentColor,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Hello, Mom! 💗',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'How can I support you today?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: palette.subtitleColor,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: palette.trackColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    AppLocalizations.of(context).aiEducationalDisclaimer,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: palette.subtitleColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Suggested prompts',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: palette.titleColor,
            ),
          ),
          const SizedBox(height: 10),
          ...AppLocalizations.of(context).aiSuggestedPrompts.map(
            (prompt) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: MomGlassCard(
                palette: palette,
                borderRadius: 18,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                onTap: () => _sendMessage(prompt),
                child: Row(
                  children: [
                    Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 16,
                      color: palette.accentColor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        prompt,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: palette.titleColor,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: palette.subtitleColor,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatList(MomDashboardPalette palette, bool isDark) {
    final lastAssistantIndex = _messages.lastIndexWhere(
      (m) => m.role == MomChatRole.assistant,
    );

    final extraCount = (_isSending ? 1 : 0) + (_errorMessage != null ? 1 : 0);

    return ListView.builder(
      controller: _scrollController,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      itemCount: _messages.length + extraCount,
      itemBuilder: (context, index) {
        if (index < _messages.length) {
          final message = _messages[index];
          final isUser = message.role == MomChatRole.user;

          return _buildMessageBubble(
            palette: palette,
            isDark: isDark,
            message: message,
            isUser: isUser,
            canRegenerate: !isUser && index == lastAssistantIndex && !_isSending,
          );
        }

        if (_isSending && index == _messages.length) {
          return _buildTypingBubble(palette);
        }

        return _buildErrorCard(palette);
      },
    );
  }

  Widget _buildMessageBubble({
    required MomDashboardPalette palette,
    required bool isDark,
    required MomChatMessage message,
    required bool isUser,
    required bool canRegenerate,
  }) {
    final bubbleColor = isUser
        ? palette.accentColor.withValues(alpha: isDark ? 0.34 : 0.22)
        : (isDark
            ? const Color(0xFF23131D).withValues(alpha: 0.82)
            : Colors.white.withValues(alpha: 0.86));

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(20),
              topRight: const Radius.circular(20),
              bottomLeft: Radius.circular(isUser ? 20 : 6),
              bottomRight: Radius.circular(isUser ? 6 : 20),
            ),
            border: Border.all(color: palette.glassBorder, width: 1.1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isUser)
                Text(
                  message.content,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.42,
                    color: palette.titleColor,
                  ),
                )
              else
                MomMarkdownText(
                  data: message.content,
                  textColor: palette.titleColor,
                  accentColor: palette.accentColor,
                  codeBackground: palette.trackColor,
                ),
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _formatTime(message.timestamp),
                    style: TextStyle(
                      fontSize: 10.5,
                      color: palette.subtitleColor,
                    ),
                  ),
                  if (!isUser) ...[
                    const SizedBox(width: 10),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _copyMessage(message.content),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Icon(
                          Icons.copy_rounded,
                          size: 14,
                          color: palette.subtitleColor,
                        ),
                      ),
                    ),
                    if (canRegenerate) ...[
                      const SizedBox(width: 4),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: _regenerateLastResponse,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Icon(
                            Icons.refresh_rounded,
                            size: 15,
                            color: palette.accentColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypingBubble(MomDashboardPalette palette) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: palette.glassFillGradient.first,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomRight: Radius.circular(20),
            bottomLeft: Radius.circular(6),
          ),
          border: Border.all(color: palette.glassBorder, width: 1.1),
        ),
        child: AnimatedBuilder(
          animation: _typingController,
          builder: (context, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (index) {
                final phase =
                    (_typingController.value - (index * 0.2)).clamp(0.0, 1.0);
                final opacity =
                    0.35 + (0.65 * (1.0 - (phase - 0.5).abs() * 2.0));
                return Container(
                  width: 7,
                  height: 7,
                  margin: EdgeInsets.only(right: index < 2 ? 5 : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.accentColor.withValues(alpha: opacity),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }

  Widget _buildErrorCard(MomDashboardPalette palette) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.glassFillGradient.first,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: palette.accentColor.withValues(alpha: 0.45),
          width: 1.1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 18,
                color: palette.accentColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _errorMessage ?? 'Unable to reach assistant.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.38,
                    color: palette.titleColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _retryLastRequest,
              icon: Icon(
                Icons.refresh_rounded,
                size: 16,
                color: palette.accentColor,
              ),
              label: Text(
                'Retry',
                style: TextStyle(
                  color: palette.accentColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar(MomDashboardPalette palette, bool isDark) {
    return MomGlassCard(
      palette: palette,
      borderRadius: 26,
      padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _inputController,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(
                fontSize: 14.5,
                color: palette.titleColor,
              ),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).aiInputHint,
                hintStyle: TextStyle(
                  fontSize: 14,
                  color: palette.subtitleColor,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: _isSending ? palette.trackColor : palette.accentColor,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _isSending ? null : () => _sendMessage(),
              child: const SizedBox(
                width: 38,
                height: 38,
                child: Icon(
                  Icons.arrow_upward_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderActionButton extends StatelessWidget {
  const _HeaderActionButton({
    required this.palette,
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final MomDashboardPalette palette;
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.trackColor,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(
              icon,
              size: 18,
              color: palette.titleColor,
            ),
          ),
        ),
      ),
    );
  }
}
