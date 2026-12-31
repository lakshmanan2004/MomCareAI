import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../../authentication/auth_controller.dart';
import '../health/health_repositories.dart';
import '../health/health_tracking_store.dart';
import '../home/mom_dashboard_palette.dart';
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
  final ImagePicker _imagePicker = ImagePicker();
  RecordAttachment? _pendingAttachment;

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

  void _upsertConversation(MomConversation conv) {
    if (conv.conversationId.isEmpty) return;
    _conversations = [
      conv,
      ..._conversations
          .where((c) => c.conversationId != conv.conversationId),
    ];
  }

  void _openHistoryDrawer(MomDashboardPalette palette) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        var didTriggerRefresh = false;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            if (!didTriggerRefresh) {
              didTriggerRefresh = true;
              Future.microtask(() async {
                await _loadConversations();
                if (sheetContext.mounted) setSheetState(() {});
              });
            }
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
    final attachment = presetText == null ? _pendingAttachment : null;
    final typed = (presetText ?? _inputController.text).trim();
    if (typed.isEmpty && attachment == null) return;
    if (_isSending) return;

    final langCode = AppLocalizations.of(context).locale.languageCode;
    final isTamil = langCode == 'ta';
    final text = typed.isNotEmpty
        ? typed
        : (isTamil
            ? 'இந்த அறிக்கையைப் படித்து விளக்கவும்.'
            : 'Please read and explain this report.');

    if (presetText == null) {
      _inputController.clear();
      if (attachment != null) {
        setState(() => _pendingAttachment = null);
      }
    }

    final displayContent = attachment != null
        ? '📎 ${attachment.fileName}\n$text'
        : text;

    final convId = _currentConversationId;
    final userMessage = MomChatMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      conversationId: convId,
      role: MomChatRole.user,
      content: displayContent,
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

    if (attachment != null) {
      await _uploadAndAnalyzeAttachment(
        attachment: attachment,
        userText: displayContent,
        langCode: langCode,
        convId: convId,
      );
      return;
    }

    if (_repository is! BackendMomConversationRepository) {
      await _persistConversationState(text);
    }
    await _requestAssistantReply();
  }

  Future<void> _showAttachmentPicker(MomDashboardPalette palette) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isTamil = AppLocalizations.of(context).isTamil;
    final sheetFill = isDark
        ? const Color(0xFF1A1016).withValues(alpha: 0.94)
        : Colors.white.withValues(alpha: 0.96);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: sheetFill,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: palette.glassBorder, width: 0.9),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isTamil ? 'அறிக்கை / கோப்பை இணை' : 'Attach a report or file',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isTamil
                    ? 'இது மருத்துவப் பதிவுகளில் தானாகச் சேமிக்கப்படாது.'
                    : 'Used only for this chat — not saved to Health Records.',
                style: TextStyle(fontSize: 12, color: palette.subtitleColor),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(Icons.photo_library_outlined,
                    color: palette.accentColor),
                title: Text(
                  isTamil ? 'கேலரியிலிருந்து படம்' : 'Photo from Gallery',
                  style: TextStyle(
                    color: palette.titleColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  final allowed = await _askMediaPermissionDialog(
                    prefKey: 'chat_perm_ack_gallery',
                    palette: palette,
                    icon: Icons.photo_library_outlined,
                    titleEn: 'Allow Photo Access',
                    titleTa: 'புகைப்பட அணுகலை அனுமதிக்கவும்',
                    bodyEn:
                        'MomCare AI needs access to your photos so you can select scan images or lab reports to analyze.',
                    bodyTa:
                        'ஸ்கேன் படங்கள் அல்லது மருத்துவ அறிக்கைகளைத் தேர்ந்தெடுத்துப் பகுப்பாய்வு செய்ய புகைப்பட அணுகல் தேவை.',
                  );
                  if (allowed && mounted) {
                    await _pickImageForChat(ImageSource.gallery);
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.photo_camera_outlined,
                    color: palette.accentColor),
                title: Text(
                  isTamil ? 'புகைப்படம் எடு' : 'Take a Photo',
                  style: TextStyle(
                    color: palette.titleColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  final allowed = await _askMediaPermissionDialog(
                    prefKey: 'chat_perm_ack_camera',
                    palette: palette,
                    icon: Icons.photo_camera_outlined,
                    titleEn: 'Allow Camera Access',
                    titleTa: 'கேமரா அணுகலை அனுமதிக்கவும்',
                    bodyEn:
                        'MomCare AI needs camera access so you can capture a photo of your report or prescription.',
                    bodyTa:
                        'மருத்துவ அறிக்கை அல்லது மருந்துச் சீட்டைப் புகைப்படம் எடுக்க கேமரா அணுகல் தேவை.',
                  );
                  if (allowed && mounted) {
                    await _pickImageForChat(ImageSource.camera);
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.picture_as_pdf_outlined,
                    color: palette.accentColor),
                title: Text(
                  isTamil ? 'PDF அறிக்கை' : 'PDF Report',
                  style: TextStyle(
                    color: palette.titleColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  final allowed = await _askMediaPermissionDialog(
                    prefKey: 'chat_perm_ack_files',
                    palette: palette,
                    icon: Icons.folder_open_outlined,
                    titleEn: 'Allow File Access',
                    titleTa: 'கோப்பு அணுகலை அனுமதிக்கவும்',
                    bodyEn:
                        'MomCare AI needs file access so you can pick a PDF medical report to analyze and save.',
                    bodyTa:
                        'PDF மருத்துவ அறிக்கையைத் தேர்ந்தெடுத்துப் பகுப்பாய்வு செய்ய கோப்பு அணுகல் தேவை.',
                  );
                  if (allowed && mounted) {
                    await _pickPdfForChat();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> _askMediaPermissionDialog({
    required String prefKey,
    required MomDashboardPalette palette,
    required IconData icon,
    required String titleEn,
    required String titleTa,
    required String bodyEn,
    required String bodyTa,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(prefKey) == true) return true;
    } catch (_) {}
    if (!mounted) return false;
    final isTamil = AppLocalizations.of(context).isTamil;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            isDark ? const Color(0xFF1F121A) : const Color(0xFFFFF7FA),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        icon: Icon(icon, size: 30, color: palette.accentColor),
        title: Text(
          isTamil ? titleTa : titleEn,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
            fontSize: 17,
          ),
        ),
        content: Text(
          isTamil ? bodyTa : bodyEn,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: palette.subtitleColor,
            fontSize: 13.5,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              isTamil ? 'வேண்டாம்' : 'Not now',
              style: TextStyle(color: palette.subtitleColor),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette.accentColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(isTamil ? 'அனுமதி' : 'Allow'),
          ),
        ],
      ),
    );
    if (result == true) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(prefKey, true);
      } catch (_) {}
      return true;
    }
    return false;
  }

  Future<void> _pickImageForChat(ImageSource source) async {
    final isTamil = AppLocalizations.of(context).isTamil;
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final ext = picked.name.split('.').last.toUpperCase();
      setState(() {
        _pendingAttachment = RecordAttachment(
          fileName: picked.name,
          fileType: ext.isEmpty ? 'IMAGE' : ext,
          localPath: picked.path,
        );
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isTamil
                ? 'புகைப்படத்தைத் தேர்ந்தெடுக்க முடியவில்லை.'
                : 'Unable to pick an image on this device.',
          ),
        ),
      );
    }
  }

  Future<void> _pickPdfForChat() async {
    final isTamil = AppLocalizations.of(context).isTamil;
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (result.isEmpty || !mounted) return;
      final file = result.first;
      setState(() {
        _pendingAttachment = RecordAttachment(
          fileName: file.name,
          fileType: 'PDF',
          localPath: file.path,
        );
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isTamil
                ? 'PDF கோப்பைத் தேர்ந்தெடுக்க முடியவில்லை.'
                : 'Unable to pick a PDF file on this device.',
          ),
        ),
      );
    }
  }

  Future<void> _uploadAndAnalyzeAttachment({
    required RecordAttachment attachment,
    required String userText,
    required String langCode,
    required String convId,
  }) async {
    final isTamil = langCode == 'ta';
    if (AuthController.instance.currentUser == null) {
      _typingController.stop();
      setState(() {
        _isSending = false;
        _errorMessage = isTamil
            ? 'கோப்பைப் பகுப்பாய்வு செய்ய உள்நுழையவும்.'
            : 'Please sign in to upload and analyze medical reports.';
      });
      _scrollToBottom();
      return;
    }

    try {
      final repo = BackendHealthRecordRepository();
      final baseName = attachment.fileName
          .replaceAll(RegExp(r'\.[^.]+$'), '')
          .replaceAll(RegExp(r'[_-]+'), ' ')
          .trim();
      final recordTitle = baseName.isEmpty
          ? (isTamil ? 'பகிரப்பட்ட அறிக்கை' : 'Shared Report')
          : baseName;

      final draftRecord = MedicalRecordItem(
        id: 'chat_${DateTime.now().microsecondsSinceEpoch}',
        title: recordTitle,
        category: HealthRecordCategory.labReports,
        recordDate: DateTime.now(),
        description: isTamil
            ? 'AI அரட்டையில் இருந்து பதிவேற்றப்பட்டது.'
            : 'Uploaded from AI Assistant chat.',
        attachment: attachment,
      );

      final saved = await repo.createRecord(draftRecord);
      HealthRecordAIAnalysis? ai;
      String? analyzeError;
      try {
        final analyzed = await repo.analyzeRecord(saved.id, language: langCode);
        ai = analyzed.aiAnalysis;
      } catch (e) {
        debugPrint('analyzeRecord failed (still saving to chat): $e');
        analyzeError = isTamil
            ? 'AI சேவை இப்போது பிசியாக உள்ளது. தயவுசெய்து சில வினாடிகளில் மீண்டும் முயற்சிக்கவும்.'
            : 'AI service is busy right now. Please try attaching and sending again in a few seconds.';
      } finally {
        try {
          await repo.deleteRecord(saved.id);
        } catch (e) {
          debugPrint('Temp chat record cleanup failed: $e');
        }
      }

      final formatted = ai != null
          ? _formatAnalysisMarkdown(ai, attachment.fileName, isTamil)
          : (analyzeError ??
              (isTamil
                  ? 'இந்த அறிக்கைக்குச் சுருக்கத்தை உருவாக்க முடியவில்லை (${attachment.fileName}).'
                  : 'Could not generate a summary for this report (${attachment.fileName}).'));

      MomConversation? persistedConv;
      try {
        final serverConvId = _activeConversation?.conversationId;
        final safeTitle =
            recordTitle.length > 120 ? recordTitle.substring(0, 120) : recordTitle;
        final safeUserMsg = userText.trim().isNotEmpty
            ? userText.trim()
            : '📎 ${attachment.fileName}';
        final safeAssistantMsg = formatted.length > 8000
            ? formatted.substring(0, 8000)
            : formatted;
        final persistRes = await AuthenticatedApiClient().postJson(
          '/ai/conversations/record-summary',
          body: {
            if (serverConvId != null &&
                serverConvId.isNotEmpty &&
                !serverConvId.startsWith('conv_'))
              'conversation_id': serverConvId,
            'user_message': safeUserMsg.length > 2000
                ? safeUserMsg.substring(0, 2000)
                : safeUserMsg,
            'assistant_message': safeAssistantMsg,
            'language': isTamil ? 'ta' : 'en',
            'title': safeTitle,
          },
        );
        final convJson = persistRes['conversation'];
        if (convJson is Map<String, dynamic>) {
          persistedConv = MomConversation(
            conversationId: convJson['conversation_id'] as String? ?? '',
            userId: convJson['uid'] as String? ?? '',
            title: convJson['title'] as String? ?? safeTitle,
            createdAt:
                DateTime.tryParse(convJson['created_at'] as String? ?? '') ??
                    DateTime.now(),
            updatedAt:
                DateTime.tryParse(convJson['updated_at'] as String? ?? '') ??
                    DateTime.now(),
            lastMessagePreview:
                convJson['last_message_preview'] as String? ?? formatted,
          );
        }
      } catch (e) {
        debugPrint('record-summary persist failed: $e');
        if (mounted) {
          final reason = e is BackendApiException
              ? '(${e.statusCode ?? e.kind.name}: ${e.message})'
              : '($e)';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isTamil
                    ? 'அரட்டை வரலாற்றில் சேமிக்க முடியவில்லை. $reason'
                    : 'Could not save this message to chat history. $reason',
              ),
            ),
          );
        }
      }

      if (!mounted) return;
      _typingController.stop();
      setState(() {
        if (persistedConv != null) {
          _activeConversation = persistedConv;
          _upsertConversation(persistedConv);
        }
        if (ai?.hasUrgentWarning == true) {
          _showUrgentCareNotice = true;
        }
        _messages.add(
          MomChatMessage(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            conversationId: persistedConv?.conversationId ?? convId,
            role: MomChatRole.assistant,
            content: formatted,
            timestamp: DateTime.now(),
            status: MomMessageStatus.sent,
          ),
        );
        _isSending = false;
      });
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      _typingController.stop();
      setState(() {
        _isSending = false;
        _errorMessage = isTamil
            ? 'அறிக்கையைப் பகுப்பாய்வு செய்ய முடியவில்லை. மீண்டும் முயற்சிக்கவும்.'
            : 'Could not upload or analyze this file right now. Please try again.';
      });
      _scrollToBottom();
    }
  }

  String _formatAnalysisMarkdown(
    HealthRecordAIAnalysis ai,
    String fileName,
    bool isTamil,
  ) {
    final buf = StringBuffer();
    buf.writeln(
      isTamil
          ? '### 📄 அறிக்கை சுருக்கம் ($fileName)'
          : '### 📄 Report Summary ($fileName)',
    );
    buf.writeln(ai.summary);
    if (ai.keyValues.isNotEmpty) {
      buf.writeln();
      buf.writeln(isTamil ? '**முக்கிய மதிப்புகள்:**' : '**Key values:**');
      for (final kv in ai.keyValues.take(6)) {
        final unit = kv.unit.isNotEmpty ? ' ${kv.unit}' : '';
        buf.writeln('- **${kv.label}:** ${kv.value}$unit');
      }
    }
    if (ai.flagsToDiscuss.isNotEmpty) {
      buf.writeln();
      buf.writeln(
        isTamil
            ? '**மருத்துவரிடம் பேச வேண்டியவை:**'
            : '**Points to discuss with your doctor:**',
      );
      for (final flag in ai.flagsToDiscuss.take(4)) {
        buf.writeln('- $flag');
      }
    }
    if (ai.suggestedQuestions.isNotEmpty) {
      buf.writeln();
      buf.writeln(
        isTamil ? '**கேட்க வேண்டிய கேள்விகள்:**' : '**Suggested questions:**',
      );
      for (final q in ai.suggestedQuestions.take(3)) {
        buf.writeln('- $q');
      }
    }
    buf.writeln();
    buf.writeln(
      isTamil
          ? '*கல்வித் தகவலுக்காக மட்டுமே — மருத்துவரிடம் கலந்து ஆலோசிக்கவும்.*'
          : '*For educational guidance only — please confirm with your doctor.*',
    );
    return buf.toString().trim();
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
          _upsertConversation(reply.conversation!);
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
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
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
                  child: ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.white,
                        Colors.white,
                        Colors.transparent,
                      ],
                      stops: [0.0, 0.035, 0.96, 1.0],
                    ).createShader(bounds),
                    blendMode: BlendMode.dstIn,
                    child: _messages.isEmpty &&
                            !_isSending &&
                            _errorMessage == null
                        ? _buildWelcomeScreen(palette, isDark)
                        : _buildChatList(palette, isDark),
                  ),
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

  Widget _chatGlassCard({
    required MomDashboardPalette palette,
    required bool isDark,
    required double borderRadius,
    required EdgeInsetsGeometry padding,
    required Widget child,
    VoidCallback? onTap,
  }) {
    final radius = BorderRadius.circular(borderRadius);
    final fill = isDark
        ? Colors.black.withValues(alpha: 0.54)
        : Colors.white.withValues(alpha: 0.78);
    final border = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.white.withValues(alpha: 0.88);
    final content = ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: radius,
            border: Border.all(color: border, width: 0.9),
          ),
          child: child,
        ),
      ),
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: content,
      ),
    );
  }

  Widget _buildWelcomeScreen(MomDashboardPalette palette, bool isDark) {
    final prompts = AppLocalizations.of(context).aiSuggestedPrompts.take(4);
    final innerTint = isDark
        ? Colors.black.withValues(alpha: 0.36)
        : palette.trackColor;
    final innerBorder = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.transparent;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _chatGlassCard(
            palette: palette,
            isDark: isDark,
            borderRadius: 24,
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.badgeFill,
                    border: Border.all(
                      color: palette.accentColor.withValues(alpha: 0.25),
                      width: 0.9,
                    ),
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 22,
                    color: palette.accentColor,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Hello, Mom! 💗',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'How can I support you today?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: palette.subtitleColor,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: innerTint,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: innerBorder, width: 0.8),
                  ),
                  child: Text(
                    AppLocalizations.of(context).aiEducationalDisclaimer,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.32,
                      color: palette.subtitleColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Text(
              'Suggested prompts',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: palette.titleColor,
              ),
            ),
          ),
          const SizedBox(height: 8),
          ...prompts.map(
            (prompt) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: _chatGlassCard(
                palette: palette,
                isDark: isDark,
                borderRadius: 16,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                onTap: () => _sendMessage(prompt),
                child: Row(
                  children: [
                    Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 15,
                      color: palette.accentColor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        prompt,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: palette.titleColor,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 12,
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
        ? palette.accentColor.withValues(alpha: isDark ? 0.38 : 0.24)
        : (isDark
            ? Colors.black.withValues(alpha: 0.62)
            : Colors.white.withValues(alpha: 0.92));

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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.black.withValues(alpha: 0.56)
              : Colors.white.withValues(alpha: 0.88),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withValues(alpha: 0.56)
            : Colors.white.withValues(alpha: 0.88),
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
    final attachment = _pendingAttachment;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (attachment != null) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.60)
                    : Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: palette.accentColor.withValues(alpha: 0.4),
                  width: 0.9,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    attachment.fileType.toUpperCase() == 'PDF'
                        ? Icons.picture_as_pdf_rounded
                        : Icons.image_rounded,
                    size: 16,
                    color: palette.accentColor,
                  ),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 210),
                    child: Text(
                      attachment.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: palette.titleColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: _isSending
                        ? null
                        : () => setState(() => _pendingAttachment = null),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Icon(
                        Icons.close_rounded,
                        size: 15,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        _chatGlassCard(
          palette: palette,
          isDark: isDark,
          borderRadius: 26,
          padding: const EdgeInsets.fromLTRB(6, 6, 8, 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                tooltip: AppLocalizations.of(context).isTamil
                    ? 'கோப்பு இணை'
                    : 'Attach file',
                onPressed:
                    _isSending ? null : () => _showAttachmentPicker(palette),
                icon: Icon(
                  Icons.attach_file_rounded,
                  size: 20,
                  color: attachment != null
                      ? palette.accentColor
                      : palette.subtitleColor,
                ),
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                padding: EdgeInsets.zero,
              ),
              Expanded(
                child: TextField(
                  controller: _inputController,
                  minLines: 1,
                  maxLines: 4,
                  textAlignVertical: TextAlignVertical.center,
                  textCapitalization: TextCapitalization.sentences,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.25,
                    color: palette.titleColor,
                  ),
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(context).aiInputHint,
                    hintStyle: TextStyle(
                      fontSize: 14,
                      height: 1.25,
                      color: palette.subtitleColor,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    constraints: const BoxConstraints(minHeight: 38),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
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
        ),
      ],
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isDark
            ? Colors.black.withValues(alpha: 0.26)
            : palette.trackColor,
        shape: CircleBorder(
          side: BorderSide(
            color: palette.glassBorder.withValues(alpha: isDark ? 0.32 : 0.45),
            width: 0.7,
          ),
        ),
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
