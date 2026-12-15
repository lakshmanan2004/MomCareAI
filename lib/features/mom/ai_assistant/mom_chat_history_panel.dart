import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../home/mom_dashboard_palette.dart';
import 'mom_assistant_models.dart';

/// Liquid Glass conversation history panel used as a docked side panel on
/// wider screens and inside a modal drawer/sheet on compact Android screens.
class MomChatHistoryPanel extends StatefulWidget {
  const MomChatHistoryPanel({
    super.key,
    required this.palette,
    required this.conversations,
    required this.activeConversationId,
    required this.isLoading,
    required this.onNewChat,
    required this.onSelectConversation,
    required this.onRenameConversation,
    required this.onDeleteConversation,
    this.errorMessage,
    this.onRetry,
    this.hasMore = false,
    this.onLoadMore,
  });

  final MomDashboardPalette palette;
  final List<MomConversation> conversations;
  final String? activeConversationId;
  final bool isLoading;
  final VoidCallback onNewChat;
  final ValueChanged<MomConversation> onSelectConversation;
  final Future<void> Function(MomConversation conversation, String newTitle)
      onRenameConversation;
  final Future<void> Function(MomConversation conversation)
      onDeleteConversation;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final bool hasMore;
  final VoidCallback? onLoadMore;

  @override
  State<MomChatHistoryPanel> createState() => _MomChatHistoryPanelState();
}

class _MomChatHistoryPanelState extends State<MomChatHistoryPanel> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<MomConversation> get _filteredConversations {
    if (_query.isEmpty) return widget.conversations;
    final lower = _query.toLowerCase();
    return widget.conversations.where((c) {
      return c.title.toLowerCase().contains(lower) ||
          c.lastMessagePreview.toLowerCase().contains(lower);
    }).toList();
  }

  Future<void> _showRenameDialog(MomConversation conversation) async {
    final result = await showDialog<String>(
      context: context,
      builder: (context) => _RenameConversationDialog(
        palette: widget.palette,
        initialTitle: conversation.title,
      ),
    );

    if (result != null && result.isNotEmpty) {
      await widget.onRenameConversation(conversation, result);
    }
  }

  Future<void> _confirmDelete(MomConversation conversation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: widget.palette.scaffoldBackground,
          title: Text(
            'Delete conversation?',
            style: TextStyle(
              color: widget.palette.titleColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            'Delete "${conversation.title}"? This action cannot be undone.',
            style: TextStyle(color: widget.palette.subtitleColor),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Cancel',
                style: TextStyle(color: widget.palette.subtitleColor),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                'Delete',
                style: TextStyle(
                  color: widget.palette.accentColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await widget.onDeleteConversation(conversation);
    }
  }

  String _groupLabel(MomConversationGroup group) {
    return switch (group) {
      MomConversationGroup.today => 'Today',
      MomConversationGroup.yesterday => 'Yesterday',
      MomConversationGroup.previous7Days => 'Previous 7 Days',
      MomConversationGroup.older => 'Older',
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final filtered = _filteredConversations;
    final grouped = groupConversationsByDate(filtered);

    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          decoration: BoxDecoration(
            color: palette.glassFillGradient.first,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: palette.glassBorder, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header + New Chat button.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Chat History',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: palette.titleColor,
                        ),
                      ),
                    ),
                    Material(
                      color: palette.accentColor,
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: widget.onNewChat,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_rounded,
                                  size: 16, color: Colors.white),
                              SizedBox(width: 4),
                              Text(
                                'New Chat',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Search input.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: palette.trackColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() {
                        _query = value.trim();
                      });
                    },
                    style: TextStyle(fontSize: 13.5, color: palette.titleColor),
                    decoration: InputDecoration(
                      icon: Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: palette.subtitleColor,
                      ),
                      hintText: 'Search conversations...',
                      hintStyle: TextStyle(
                        fontSize: 13,
                        color: palette.subtitleColor,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _buildListBody(palette, filtered, grouped),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListBody(
    MomDashboardPalette palette,
    List<MomConversation> filtered,
    Map<MomConversationGroup, List<MomConversation>> grouped,
  ) {
    if (widget.isLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 140,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    minHeight: 5,
                    backgroundColor: palette.trackColor,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(palette.accentColor),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Loading chats...',
                style: TextStyle(fontSize: 13, color: palette.subtitleColor),
              ),
            ],
          ),
        ),
      );
    }

    if (widget.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: palette.subtitleColor),
              ),
              if (widget.onRetry != null) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: widget.onRetry,
                  child: Text(
                    'Retry',
                    style: TextStyle(color: palette.accentColor),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 32,
                color: palette.accentColor,
              ),
              const SizedBox(height: 10),
              Text(
                _query.isEmpty
                    ? 'No conversations yet'
                    : 'No matching conversations',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _query.isEmpty
                    ? 'Start a new chat to save your pregnancy Q&A history.'
                    : 'Try a different search keyword.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: palette.subtitleColor),
              ),
            ],
          ),
        ),
      );
    }

    final children = <Widget>[];
    for (final group in MomConversationGroup.values) {
      final items = grouped[group] ?? const [];
      if (items.isEmpty) continue;

      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Text(
            _groupLabel(group),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: palette.subtitleColor,
            ),
          ),
        ),
      );

      for (final conv in items) {
        final isSelected = conv.conversationId == widget.activeConversationId;
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Material(
              color: isSelected ? palette.badgeFill : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => widget.onSelectConversation(conv),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              conv.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: isSelected
                                    ? palette.accentColor
                                    : palette.titleColor,
                              ),
                            ),
                            if (conv.lastMessagePreview.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                conv.lastMessagePreview,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: palette.subtitleColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Conversation options',
                        icon: Icon(
                          Icons.more_horiz_rounded,
                          size: 18,
                          color: palette.subtitleColor,
                        ),
                        onSelected: (action) {
                          if (action == 'rename') {
                            _showRenameDialog(conv);
                          } else if (action == 'delete') {
                            _confirmDelete(conv);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'rename',
                            child: Text('Rename'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    if (widget.hasMore && widget.onLoadMore != null) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: TextButton(
              onPressed: widget.onLoadMore,
              child: Text(
                'Load older chats',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: palette.accentColor,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 12),
      children: children,
    );
  }
}

class _RenameConversationDialog extends StatefulWidget {
  const _RenameConversationDialog({
    required this.palette,
    required this.initialTitle,
  });

  final MomDashboardPalette palette;
  final String initialTitle;

  @override
  State<_RenameConversationDialog> createState() =>
      _RenameConversationDialogState();
}

class _RenameConversationDialogState extends State<_RenameConversationDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialTitle);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.palette.scaffoldBackground,
      title: Text(
        'Rename chat',
        style: TextStyle(
          color: widget.palette.titleColor,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        style: TextStyle(color: widget.palette.titleColor),
        decoration: InputDecoration(
          hintText: 'Conversation title',
          hintStyle: TextStyle(color: widget.palette.subtitleColor),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancel',
            style: TextStyle(color: widget.palette.subtitleColor),
          ),
        ),
        TextButton(
          onPressed: () {
            final trimmed = _controller.text.trim();
            if (trimmed.isNotEmpty) {
              Navigator.of(context).pop(trimmed);
            }
          },
          child: Text(
            'Save',
            style: TextStyle(
              color: widget.palette.accentColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
