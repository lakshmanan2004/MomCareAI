import '../../authentication/auth_controller.dart';
import '../../mom/family/connected_family_view.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../home/dad_dashboard_palette.dart';
import '../home/widgets/dad_glass_card.dart';
import 'dad_profile_models.dart';

/// Dedicated Family Sharing & Permissions screen for the Dad Portal (Phase 4).
class DadFamilySharingScreen extends StatefulWidget {
  const DadFamilySharingScreen({
    super.key,
    required this.initialState,
    this.onStateChanged,
  });

  final DadProfileState initialState;
  final ValueChanged<DadProfileState>? onStateChanged;

  @override
  State<DadFamilySharingScreen> createState() => _DadFamilySharingScreenState();
}

class _DadFamilySharingScreenState extends State<DadFamilySharingScreen> {
  late DadProfileState _state;

  @override
  void initState() {
    super.initState();
    _state = widget.initialState;
  }

  void _updateState(DadProfileState next) {
    setState(() {
      _state = next;
    });
    widget.onStateChanged?.call(next);
  }

  Future<void> _copyText(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied to clipboard'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _togglePermission(
    DadDashboardPalette palette,
    DadSharingPermission permission,
    bool newValue,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          newValue ? 'Enable ${permission.title}?' : 'Disable ${permission.title}?',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          newValue
              ? 'Display "${permission.title}" updates shared by Mom in your Dad Portal?'
              : 'Hide "${permission.title}" updates from your Dad Portal view?',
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
              'Confirm',
              style: TextStyle(
                color: palette.accentColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final updatedList = _state.permissions
          .map(
            (p) => p.id == permission.id ? p.copyWith(isEnabled: newValue) : p,
          )
          .toList();
      _updateState(_state.copyWith(permissions: updatedList));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (AuthController.instance.isAuthenticated) {
      return const ConnectedFamilyView(dad: true);
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = DadDashboardPalette.fromBrightness(isDark);

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          'Family Sharing',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
      ),
      body: SizedBox.expand(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: palette.backgroundGradient,
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Demo state switcher (Connected / Pending / Empty).
                      DadGlassCard(
                        palette: palette,
                        borderRadius: 20,
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            _StatusChip(
                              palette: palette,
                              label: 'Connected',
                              isSelected: _state.connectionStatus ==
                                  DadConnectionStatus.connected,
                              onTap: () => _updateState(
                                _state.copyWith(
                                  connectionStatus:
                                      DadConnectionStatus.connected,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _StatusChip(
                              palette: palette,
                              label: 'Pending',
                              isSelected: _state.connectionStatus ==
                                  DadConnectionStatus.pending,
                              onTap: () => _updateState(
                                _state.copyWith(
                                  connectionStatus: DadConnectionStatus.pending,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _StatusChip(
                              palette: palette,
                              label: 'Empty',
                              isSelected: _state.connectionStatus ==
                                  DadConnectionStatus.empty,
                              onTap: () => _updateState(
                                _state.copyWith(
                                  connectionStatus: DadConnectionStatus.empty,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildConnectionCard(palette, isDark),
                      const SizedBox(height: 16),
                      _buildInvitationCard(palette),
                      const SizedBox(height: 20),
                      Text(
                        'Sharing Permissions (Demo)',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: palette.titleColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ..._state.permissions.map(
                        (perm) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: DadGlassCard(
                            palette: palette,
                            borderRadius: 22,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: palette.badgeFill,
                                      ),
                                      child: Icon(
                                        perm.icon,
                                        size: 18,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            perm.title,
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                          Text(
                                            perm.description,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: palette.subtitleColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch.adaptive(
                                      value: perm.isEnabled,
                                      activeTrackColor: palette.accentColor,
                                      onChanged: (v) =>
                                          _togglePermission(palette, perm, v),
                                    ),
                                  ],
                                ),
                                if (perm.isEnabled) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.trackColor,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      'Preview: ${perm.previewSummary}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConnectionCard(DadDashboardPalette palette, bool isDark) {
    if (_state.connectionStatus == DadConnectionStatus.empty) {
      return DadGlassCard(
        palette: palette,
        borderRadius: 24,
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            Icon(Icons.link_off_rounded, size: 34, color: palette.accentColor),
            const SizedBox(height: 10),
            Text(
              'No Family Connection Yet',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: palette.titleColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Share your invitation code with Mom to connect your portals.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: palette.subtitleColor),
            ),
          ],
        ),
      );
    }

    if (_state.connectionStatus == DadConnectionStatus.pending) {
      return DadGlassCard(
        palette: palette,
        borderRadius: 24,
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.badgeFill,
              ),
              child: Icon(Icons.hourglass_top_rounded,
                  color: palette.accentColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Invitation Pending',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: palette.titleColor,
                    ),
                  ),
                  Text(
                    'Waiting for Mom to accept your family invite (Demo).',
                    style:
                        TextStyle(fontSize: 12.5, color: palette.subtitleColor),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final badgeBg = isDark
        ? const Color(0xFF1F9D63).withValues(alpha: 0.22)
        : const Color(0xFFE1F5EC);
    final badgeFg =
        isDark ? const Color(0xFF6EE7B7) : const Color(0xFF1C8F5B);

    return DadGlassCard(
      palette: palette,
      borderRadius: 24,
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFD95D8A),
            ),
            child: const Center(
              child: Icon(Icons.favorite_rounded, color: Colors.white, size: 22),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _state.partnerName,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
                Text(
                  'Connected Mom & Dad Portals (Demo)',
                  style:
                      TextStyle(fontSize: 12.5, color: palette.subtitleColor),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'Connected',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: badgeFg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInvitationCard(DadDashboardPalette palette) {
    return DadGlassCard(
      palette: palette,
      borderRadius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Invitation Code (Demo)',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: palette.titleColor,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: palette.trackColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _state.invitationCode,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: palette.accentColor,
                        ),
                      ),
                      Text(
                        _state.invitationLink,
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
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: palette.accentColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () =>
                      _copyText('Invitation code', _state.invitationCode),
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text('Copy'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.palette,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final DadDashboardPalette palette;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: isSelected ? palette.accentColor : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : palette.titleColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
