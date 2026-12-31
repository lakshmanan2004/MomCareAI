import 'dart:io';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/localization/language_controller.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../../authentication/auth_controller.dart';
import '../../mom/ai_assistant/mom_markdown_text.dart';
import '../home/dad_dashboard_palette.dart';
import '../home/widgets/dad_glass_card.dart';
import 'dad_assistant_models.dart';
import 'dad_assistant_service.dart';

/// Complete Dad-focused AI Care Assistant experience (Phase 3).
class DadAiAssistantView extends StatefulWidget {
  const DadAiAssistantView({
    super.key,
    this.service = const BackendDadAssistantService(),
    this.pregnancyWeek = 24,
    this.expectedDeliveryDate,
    this.dadDisplayName = 'Dad',
  });

  final DadAssistantService service;
  final int? pregnancyWeek;
  final String? expectedDeliveryDate;
  final String? dadDisplayName;

  @override
  State<DadAiAssistantView> createState() => _DadAiAssistantViewState();
}

class _DadAiAssistantViewState extends State<DadAiAssistantView>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _inputController;
  late final ScrollController _scrollController;
  late final AnimationController _typingController;

  final List<DadConversation> _history = [];
  DadConversation? _activeConversation;
  final List<DadChatMessage> _messages = [];
  final ImagePicker _imagePicker = ImagePicker();
  ({String fileName, String fileType, String path, String contentType})?
      _pendingAttachment;

  bool _isSending = false;
  bool _showUrgentNotice = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _inputController = TextEditingController();
    _scrollController = ScrollController();
    _typingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.service is BackendDadAssistantService) {
      _loadBackendConversations();
    }
  }

  Future<void> _loadBackendConversations() async {
    final service = widget.service;
    if (service is! BackendDadAssistantService) return;
    final lang =
        AppLanguageController.language.value == AppLanguage.tamil ? 'ta' : 'en';
    try {
      final list = await service.fetchConversations(language: lang);
      if (!mounted) return;
      setState(() {
        _history
          ..clear()
          ..addAll(list);
      });
    } catch (_) {
      // Keep local view clean when offline or unauthenticated.
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    _typingController.dispose();
    super.dispose();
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

  void _startNewConversation() {
    if (_activeConversation == null && _messages.isEmpty) return;
    _typingController.stop();
    setState(() {
      _activeConversation = null;
      _messages.clear();
      _isSending = false;
      _showUrgentNotice = false;
      _errorMessage = null;
    });
  }

  Future<void> _selectConversation(DadConversation conv) async {
    List<DadChatMessage> loadedMessages = conv.messages;
    final service = widget.service;
    if (service is BackendDadAssistantService && loadedMessages.isEmpty) {
      final lang = AppLanguageController.language.value == AppLanguage.tamil
          ? 'ta'
          : 'en';
      try {
        loadedMessages = await service.fetchConversationMessages(
          conv.id,
          language: lang,
        );
      } catch (_) {}
      if (!mounted) return;
    }

    final resolvedConv = conv.copyWith(messages: loadedMessages);
    _typingController.stop();
    setState(() {
      _activeConversation = resolvedConv;
      _messages
        ..clear()
        ..addAll(loadedMessages);
      _isSending = false;
      _errorMessage = null;
      _showUrgentNotice = _messages.any(
        (m) => m.isUser && DadAssistantStrings.containsUrgentSymptom(m.content),
      );
    });
    _scrollToBottom();
  }

  void _saveActiveConversation(String firstOrLatestText) {
    final now = DateTime.now();
    if (_activeConversation == null) {
      final normalized =
          firstOrLatestText.trim().replaceAll(RegExp(r'\s+'), ' ');
      final title = normalized.length <= 34
          ? normalized
          : '${normalized.substring(0, 31).trimRight()}...';
      final created = DadConversation(
        id: 'dad_conv_${now.microsecondsSinceEpoch}',
        title: title,
        updatedAt: now,
        messages: List<DadChatMessage>.from(_messages),
      );
      _activeConversation = created;
      _history.insert(0, created);
    } else {
      final updated = _activeConversation!.copyWith(
        updatedAt: now,
        messages: List<DadChatMessage>.from(_messages),
      );
      _activeConversation = updated;
      _history.removeWhere((c) => c.id == updated.id);
      _history.insert(0, updated);
    }
  }

  Future<void> _sendMessage([String? presetText]) async {
    final attachment = presetText == null ? _pendingAttachment : null;
    final typed = (presetText ?? _inputController.text).trim();
    if (typed.isEmpty && attachment == null) return;
    if (_isSending) return;

    final lang = AppLanguageController.language.value;
    final isTamil = lang == AppLanguage.tamil;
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

    final userMsg = DadChatMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      isUser: true,
      content: displayContent,
      timestamp: DateTime.now(),
    );

    _typingController.repeat();
    setState(() {
      _messages.add(userMsg);
      _isSending = true;
      _errorMessage = null;
      if (DadAssistantStrings.containsUrgentSymptom(text)) {
        _showUrgentNotice = true;
      }
      _saveActiveConversation(displayContent);
    });
    _scrollToBottom();

    if (attachment != null) {
      await _analyzeAndSaveAttachment(
        attachment: attachment,
        userText: displayContent,
        promptText: text,
        isTamil: isTamil,
      );
      return;
    }

    await _fetchAssistantReply();
  }

  Future<bool> _askMediaPermissionDialog({
    required String prefKey,
    required DadDashboardPalette palette,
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
    final isTamil = AppLanguageController.language.value == AppLanguage.tamil;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            isDark ? const Color(0xFF101D2D) : const Color(0xFFF3F8FF),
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

  Future<void> _showAttachmentPicker(DadDashboardPalette palette) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isTamil = AppLanguageController.language.value == AppLanguage.tamil;
    final sheetFill = isDark
        ? const Color(0xFF0E1824).withValues(alpha: 0.94)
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
                    ? 'இது இந்த அரட்டைக்கு மட்டுமே — மருத்துவப் பதிவுகளில் சேமிக்கப்படாது.'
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
                        'MomCare AI needs camera access so you can capture a photo of a report or prescription.',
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
                        'MomCare AI needs file access so you can pick a PDF medical report to explain.',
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

  Future<void> _pickImageForChat(ImageSource source) async {
    final isTamil = AppLanguageController.language.value == AppLanguage.tamil;
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final lower = picked.name.toLowerCase();
      final contentType = lower.endsWith('.png')
          ? 'image/png'
          : (lower.endsWith('.webp') ? 'image/webp' : 'image/jpeg');
      setState(() {
        _pendingAttachment = (
          fileName: picked.name,
          fileType: 'IMAGE',
          path: picked.path,
          contentType: contentType,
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
    final isTamil = AppLanguageController.language.value == AppLanguage.tamil;
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (result.isEmpty || !mounted) return;
      final file = result.first;
      final path = file.path;
      if (path == null || path.isEmpty) return;
      setState(() {
        _pendingAttachment = (
          fileName: file.name,
          fileType: 'PDF',
          path: path,
          contentType: 'application/pdf',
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

  Future<void> _analyzeAndSaveAttachment({
    required ({
      String fileName,
      String fileType,
      String path,
      String contentType,
    }) attachment,
    required String userText,
    required String promptText,
    required bool isTamil,
  }) async {
    if (AuthController.instance.currentUser == null) {
      _typingController.stop();
      setState(() {
        _isSending = false;
        _errorMessage = isTamil
            ? 'கோப்பைப் பகுப்பாய்வு செய்ய உள்நுழையவும்.'
            : 'Please sign in to upload and analyze reports.';
      });
      _scrollToBottom();
      return;
    }

    final langCode = isTamil ? 'ta' : 'en';
    final baseName = attachment.fileName
        .replaceAll(RegExp(r'\.[^.]+$'), '')
        .replaceAll(RegExp(r'[_-]+'), ' ')
        .trim();
    final recordTitle = baseName.isEmpty
        ? (isTamil ? 'பகிரப்பட்ட அறிக்கை' : 'Shared Report')
        : (baseName.length > 120 ? baseName.substring(0, 120) : baseName);

    final api = AuthenticatedApiClient();
    String formatted;
    var hasUrgent = false;

    try {
      final bytes = await File(attachment.path).readAsBytes();
      final res = await api.postMultipart(
        path:
            '/ai/analyze-upload?language=${Uri.encodeQueryComponent(langCode)}&prompt=${Uri.encodeQueryComponent(promptText)}',
        fieldName: 'file',
        fileName: attachment.fileName,
        contentType: attachment.contentType,
        bytes: bytes,
      );
      final analysis = res['analysis'];
      if (analysis is Map<String, dynamic>) {
        hasUrgent = analysis['has_urgent_warning'] == true;
        formatted = _formatAnalysisMap(analysis, attachment.fileName, isTamil);
      } else {
        formatted = isTamil
            ? 'இந்த அறிக்கைக்குச் சுருக்கத்தை உருவாக்க முடியவில்லை (${attachment.fileName}).'
            : 'Could not generate a summary for this report (${attachment.fileName}).';
      }
    } catch (e) {
      debugPrint('Dad analyze-upload failed: $e');
      formatted = isTamil
          ? 'AI சேவை இப்போது பிசியாக உள்ளது. தயவுசெய்து சில வினாடிகளில் மீண்டும் முயற்சிக்கவும்.'
          : 'AI service is busy right now. Please try attaching and sending again in a few seconds.';
    }

    DadConversation? persistedConv;
    try {
      final existingId = _activeConversation?.id;
      final persistRes = await api.postJson(
        '/ai/conversations/record-summary',
        body: {
          if (existingId != null &&
              existingId.isNotEmpty &&
              !existingId.startsWith('dad_conv_'))
            'conversation_id': existingId,
          'user_message': userText.length > 2000
              ? userText.substring(0, 2000)
              : userText,
          'assistant_message': formatted.length > 8000
              ? formatted.substring(0, 8000)
              : formatted,
          'language': langCode,
          'title': recordTitle,
        },
      );
      final convJson = persistRes['conversation'];
      if (convJson is Map<String, dynamic>) {
        persistedConv = DadConversation(
          id: convJson['conversation_id'] as String? ?? '',
          title: convJson['title'] as String? ?? recordTitle,
          updatedAt:
              DateTime.tryParse(convJson['updated_at'] as String? ?? '') ??
                  DateTime.now(),
          messages: List<DadChatMessage>.from(_messages),
        );
      }
    } catch (e) {
      debugPrint('Dad record-summary persist failed: $e');
    }

    if (!mounted) return;
    _typingController.stop();
    setState(() {
      if (hasUrgent) _showUrgentNotice = true;
      _messages.add(
        DadChatMessage(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          isUser: false,
          content: formatted,
          timestamp: DateTime.now(),
        ),
      );
      if (persistedConv != null) {
        final next = persistedConv.copyWith(
          messages: List<DadChatMessage>.from(_messages),
        );
        _activeConversation = next;
        _history.removeWhere((c) => c.id == next.id);
        _history.insert(0, next);
      } else {
        _saveActiveConversation(formatted);
      }
      _isSending = false;
    });
    _scrollToBottom();
  }

  String _formatAnalysisMap(
    Map<String, dynamic> ai,
    String fileName,
    bool isTamil,
  ) {
    final buf = StringBuffer();
    buf.writeln(
      isTamil
          ? '### 📄 அறிக்கை சுருக்கம் ($fileName)'
          : '### 📄 Report Summary ($fileName)',
    );
    final summary = (ai['summary'] as String? ?? '').trim();
    if (summary.isNotEmpty) buf.writeln(summary);
    final keyValues = ai['key_values'];
    if (keyValues is List && keyValues.isNotEmpty) {
      buf.writeln();
      buf.writeln(isTamil ? '**முக்கிய மதிப்புகள்:**' : '**Key values:**');
      for (final raw in keyValues.take(6)) {
        if (raw is! Map) continue;
        final label = (raw['label'] as String? ?? '').trim();
        final value = (raw['value'] as String? ?? '').trim();
        final unit = (raw['unit'] as String? ?? '').trim();
        if (label.isEmpty) continue;
        buf.writeln('- **$label:** $value${unit.isNotEmpty ? ' $unit' : ''}');
      }
    }
    final flags = ai['flags_to_discuss'];
    if (flags is List && flags.isNotEmpty) {
      buf.writeln();
      buf.writeln(
        isTamil
            ? '**மருத்துவரிடம் பேச வேண்டியவை:**'
            : '**Points to discuss with your doctor:**',
      );
      for (final flag in flags.take(4)) {
        buf.writeln('- $flag');
      }
    }
    final qs = ai['suggested_questions'];
    if (qs is List && qs.isNotEmpty) {
      buf.writeln();
      buf.writeln(
        isTamil ? '**கேட்க வேண்டிய கேள்விகள்:**' : '**Suggested questions:**',
      );
      for (final q in qs.take(3)) {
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

  Future<void> _fetchAssistantReply() async {
    final lang = AppLanguageController.language.value;
    final ctx = DadAssistantContext(
      pregnancyWeek: widget.pregnancyWeek,
      // Do not fill an authenticated context with preview/sample dates. The
      // backend derives the authorized date from the family pregnancy profile.
      expectedDeliveryDate: widget.expectedDeliveryDate,
      language: lang,
      dadDisplayName: widget.dadDisplayName,
    );

    try {
      final service = widget.service;
      final reply = service is BackendDadAssistantService
          ? await service.sendMessage(
              history: List<DadChatMessage>.unmodifiable(_messages),
              context: ctx,
              conversationId: _activeConversation?.id,
            )
          : await service.sendMessage(
              history: List<DadChatMessage>.unmodifiable(_messages),
              context: ctx,
            );
      if (!mounted) return;

      _typingController.stop();
      setState(() {
        if (reply.conversation != null) {
          _activeConversation = reply.conversation!.copyWith(
            messages: List<DadChatMessage>.from(_messages),
          );
        }
        _messages.add(
          DadChatMessage(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            isUser: false,
            content: reply.content,
            timestamp: reply.timestamp,
            followUps: reply.followUps,
          ),
        );
        _isSending = false;
        _saveActiveConversation(reply.content);
      });
      _scrollToBottom();
    } on DadAssistantException catch (e) {
      if (!mounted) return;
      _typingController.stop();
      setState(() {
        _isSending = false;
        _errorMessage = e.message;
      });
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      _typingController.stop();
      setState(() {
        _isSending = false;
        _errorMessage = lang == AppLanguage.tamil
            ? 'பதில் பெற முடியவில்லை. மீண்டும் முயற்சிக்கவும்.'
            : 'Unable to generate response. Please try again.';
      });
      _scrollToBottom();
    }
  }

  Future<void> _regenerateLastResponse() async {
    if (_isSending || _messages.isEmpty) return;
    if (!_messages.last.isUser) {
      _typingController.repeat();
      setState(() {
        _messages.removeLast();
        _isSending = true;
        _errorMessage = null;
      });
      await _fetchAssistantReply();
    }
  }

  Future<void> _retryLastRequest() async {
    if (_isSending || _messages.isEmpty) return;
    _typingController.repeat();
    setState(() {
      _isSending = true;
      _errorMessage = null;
    });
    await _fetchAssistantReply();
  }

  Future<void> _copyMessage(String content) async {
    await Clipboard.setData(ClipboardData(text: content));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _openHistorySheet(DadDashboardPalette palette) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        var didRefresh = false;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            if (!didRefresh && widget.service is BackendDadAssistantService) {
              didRefresh = true;
              Future.microtask(() async {
                await _loadBackendConversations();
                if (sheetContext.mounted) setSheetState(() {});
              });
            }
            return FractionallySizedBox(
              heightFactor: 0.70,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                child: DadGlassCard(
                  palette: palette,
                  borderRadius: 28,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Chat History',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: palette.titleColor,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                              _startNewConversation();
                            },
                            icon: Icon(
                              Icons.add_rounded,
                              size: 18,
                              color: palette.accentColor,
                            ),
                            label: Text(
                              'New Chat',
                              style: TextStyle(
                                color: palette.accentColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: _history.isEmpty
                            ? Center(
                                child: Text(
                                  'No saved conversations yet.',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                physics: const BouncingScrollPhysics(),
                                itemCount: _history.length,
                                separatorBuilder: (_, _) => Divider(
                                  height: 10,
                                  thickness: 0.6,
                                  color: palette.trackColor,
                                ),
                                itemBuilder: (context, index) {
                                  final conv = _history[index];
                                  final isSelected =
                                      conv.id == _activeConversation?.id;
                                  return Material(
                                    color: Colors.transparent,
                                    child: ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      tileColor: isSelected
                                          ? palette.badgeFill
                                          : Colors.transparent,
                                      title: Text(
                                        conv.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: isSelected
                                              ? palette.accentColor
                                              : palette.titleColor,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${conv.messages.length} messages',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: palette.subtitleColor,
                                        ),
                                      ),
                                      trailing: IconButton(
                                        tooltip: 'Delete chat',
                                        icon: Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: palette.subtitleColor,
                                        ),
                                        onPressed: () {
                                          setState(() {
                                            _history.removeWhere(
                                                (c) => c.id == conv.id);
                                            if (_activeConversation?.id ==
                                                conv.id) {
                                              _startNewConversation();
                                            }
                                          });
                                          setSheetState(() {});
                                        },
                                      ),
                                      onTap: () {
                                        Navigator.of(sheetContext).pop();
                                        _selectConversation(conv);
                                      },
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _formatTime(DateTime t) {
    final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final min = t.minute.toString().padLeft(2, '0');
    final suffix = t.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $suffix';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = DadDashboardPalette.fromBrightness(isDark);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final navClearance = bottomInset > 0 ? 12.0 : 114.0;

    return ValueListenableBuilder<AppLanguage>(
      valueListenable: AppLanguageController.language,
      builder: (context, lang, _) {
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                // Header: Avatar, Name, Subtitle, Language, New Chat, History.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.badgeFill,
                          border: Border.all(color: palette.glassBorder),
                        ),
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          size: 19,
                          color: palette.accentColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DadAssistantStrings.title(lang),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: palette.titleColor,
                              ),
                            ),
                            Text(
                              DadAssistantStrings.subtitle(lang),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: palette.subtitleColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      _LanguagePill(
                        palette: palette,
                        language: lang,
                        onToggle: () {
                          AppLanguageController.setLanguage(
                            lang == AppLanguage.english
                                ? AppLanguage.tamil
                                : AppLanguage.english,
                          );
                        },
                      ),
                      const SizedBox(width: 6),
                      _DadHeaderActionButton(
                        palette: palette,
                        tooltip: 'New conversation',
                        icon: Icons.add_comment_outlined,
                        onTap: _startNewConversation,
                      ),
                      const SizedBox(width: 6),
                      _DadHeaderActionButton(
                        palette: palette,
                        tooltip: 'Chat history',
                        icon: Icons.history_rounded,
                        onTap: () => _openHistorySheet(palette),
                      ),
                    ],
                  ),
                ),
                // Contextual pregnancy info & medical safety notice.
                if (widget.pregnancyWeek != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.trackColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Context: Week ${widget.pregnancyWeek} · ${lang == AppLanguage.tamil ? 'தமிழ்' : 'English'} (Demo)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: palette.subtitleColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_showUrgentNotice)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                    child: Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD64550).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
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
                            size: 17,
                            color: Color(0xFFD64550),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              DadAssistantStrings.urgentCareNotice(lang),
                              style: TextStyle(
                                fontSize: 11.5,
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
                        ? _buildWelcomeScreen(palette, lang)
                        : _buildChatList(palette, isDark, lang),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 6, 16, navClearance),
                  child: _buildInputBar(palette, lang),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _chatGlassCard({
    required DadDashboardPalette palette,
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

  Widget _buildWelcomeScreen(
    DadDashboardPalette palette,
    AppLanguage lang,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final categories = DadAssistantStrings.categories(lang);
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
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  DadAssistantStrings.welcomeMessage(lang),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    height: 1.42,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: innerTint,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: innerBorder, width: 0.8),
                  ),
                  child: Text(
                    DadAssistantStrings.disclaimer(lang),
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
          ...categories.map(
            (cat) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(cat.icon, size: 16, color: palette.accentColor),
                      const SizedBox(width: 6),
                      Text(
                        cat.title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: palette.titleColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  ...cat.prompts.map(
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
                            Expanded(
                              child: Text(
                                prompt,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  height: 1.35,
                                  color: palette.titleColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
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
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatList(
    DadDashboardPalette palette,
    bool isDark,
    AppLanguage lang,
  ) {
    final lastAiIndex = _messages.lastIndexWhere((m) => !m.isUser);
    final extraCount = (_isSending ? 1 : 0) + (_errorMessage != null ? 1 : 0);

    return ListView.builder(
      controller: _scrollController,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      itemCount: _messages.length + extraCount,
      itemBuilder: (context, index) {
        if (index < _messages.length) {
          final msg = _messages[index];
          final isLastAi = !msg.isUser && index == lastAiIndex && !_isSending;

          return Column(
            crossAxisAlignment:
                msg.isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              _buildMessageBubble(
                palette: palette,
                isDark: isDark,
                msg: msg,
                canRegenerate: isLastAi,
              ),
              if (isLastAi && msg.followUps.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    DadAssistantStrings.followUpLabel(lang),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: palette.subtitleColor,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: msg.followUps
                        .map(
                          (f) => ActionChip(
                            label: Text(
                              f,
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.titleColor,
                              ),
                            ),
                            backgroundColor: palette.trackColor,
                            side: BorderSide(color: palette.glassBorder),
                            onPressed: () => _sendMessage(f),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ],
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
    required DadDashboardPalette palette,
    required bool isDark,
    required DadChatMessage msg,
    required bool canRegenerate,
  }) {
    final bubbleColor = msg.isUser
        ? palette.accentColor.withValues(alpha: isDark ? 0.32 : 0.20)
        : (isDark
              ? const Color(0xFF132236).withValues(alpha: 0.84)
              : Colors.white.withValues(alpha: 0.86));

    return Align(
      alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(20),
              topRight: const Radius.circular(20),
              bottomLeft: Radius.circular(msg.isUser ? 20 : 6),
              bottomRight: Radius.circular(msg.isUser ? 6 : 20),
            ),
            border: Border.all(color: palette.glassBorder, width: 1.1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (msg.isUser)
                Text(
                  msg.content,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.42,
                    color: palette.titleColor,
                  ),
                )
              else
                MomMarkdownText(
                  data: msg.content,
                  textColor: palette.titleColor,
                  accentColor: palette.accentColor,
                  codeBackground: palette.trackColor,
                ),
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _formatTime(msg.timestamp),
                    style: TextStyle(
                      fontSize: 10.5,
                      color: palette.subtitleColor,
                    ),
                  ),
                  if (!msg.isUser) ...[
                    const SizedBox(width: 10),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _copyMessage(msg.content),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.copy_rounded,
                          size: 14,
                          color: palette.subtitleColor,
                        ),
                      ),
                    ),
                    if (canRegenerate) ...[
                      const SizedBox(width: 6),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: _regenerateLastResponse,
                        child: Padding(
                          padding: const EdgeInsets.all(2),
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

  Widget _buildTypingBubble(DadDashboardPalette palette) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: palette.glassFill,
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

  Widget _buildErrorCard(DadDashboardPalette palette) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.glassFill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.accentColor.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _errorMessage ?? 'Unable to connect.',
              style: TextStyle(fontSize: 13, color: palette.titleColor),
            ),
          ),
          TextButton(
            onPressed: _retryLastRequest,
            child: Text(
              'Retry',
              style: TextStyle(
                color: palette.accentColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar(DadDashboardPalette palette, AppLanguage lang) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
                    attachment.fileType == 'PDF'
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
                tooltip: lang == AppLanguage.tamil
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
                    hintText: DadAssistantStrings.inputHint(lang),
                    hintStyle: TextStyle(
                      fontSize: 13.5,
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

class _DadHeaderActionButton extends StatelessWidget {
  const _DadHeaderActionButton({
    required this.palette,
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final DadDashboardPalette palette;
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
            ? Colors.black.withValues(alpha: 0.28)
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
            width: 34,
            height: 34,
            child: Icon(icon, size: 17, color: palette.titleColor),
          ),
        ),
      ),
    );
  }
}

class _LanguagePill extends StatelessWidget {
  const _LanguagePill({
    required this.palette,
    required this.language,
    required this.onToggle,
  });

  final DadDashboardPalette palette;
  final AppLanguage language;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.badgeFill,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            language == AppLanguage.tamil ? 'தமிழ்' : 'EN',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: palette.accentColor,
            ),
          ),
        ),
      ),
    );
  }
}
