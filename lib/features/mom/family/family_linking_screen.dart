import '../../authentication/auth_controller.dart';
import '../../mom/family/connected_family_view.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'family_linking_models.dart';
import 'invite_partner_screen.dart';

/// UI-only Family Linking & Partner Invitation overview screen.
class FamilyLinkingScreen extends StatefulWidget {
  const FamilyLinkingScreen({
    super.key,
    required this.momName,
    required this.momEmail,
    this.initialInvitation,
  });

  final String momName;
  final String momEmail;
  final FamilyInvitationState? initialInvitation;

  @override
  State<FamilyLinkingScreen> createState() => _FamilyLinkingScreenState();
}

class _FamilyLinkingScreenState extends State<FamilyLinkingScreen> {
  late FamilyInvitationState _invitation;
  FamilySharingPreviewSettings _sharing = const FamilySharingPreviewSettings();

  @override
  void initState() {
    super.initState();
    _invitation = widget.initialInvitation ?? const FamilyInvitationState();
  }

  Future<void> _openInvitePartner() async {
    final result = await Navigator.of(context).push<FamilyInvitationState>(
      MaterialPageRoute<FamilyInvitationState>(
        builder: (_) => const InvitePartnerScreen(),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _invitation = result;
      });
    }
  }

  void _showInvitationDetails(
    MomDashboardPalette palette,
    AppLocalizations l10n,
  ) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          l10n.viewDetailsLabel,
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          '${l10n.partnerNameLabel}: ${_invitation.partnerName ?? '-'}\n'
          '${l10n.partnerEmailLabel}: ${_invitation.partnerEmail ?? '-'}\n'
          '${l10n.relationshipLabel}: ${_relationshipLabel(_invitation.relationship, l10n)}',
          style: TextStyle(color: palette.subtitleColor, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              l10n.closeLabel,
              style: TextStyle(color: palette.accentColor),
            ),
          ),
        ],
      ),
    );
  }

  String _relationshipLabel(
    PartnerRelationship? rel,
    AppLocalizations l10n,
  ) {
    return switch (rel) {
      PartnerRelationship.husband => l10n.relHusband,
      PartnerRelationship.partner => l10n.relPartner,
      PartnerRelationship.other => l10n.relOther,
      null => l10n.relPartner,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (AuthController.instance.isAuthenticated) {
      return const ConnectedFamilyView(dad: false);
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);
    final isConnected = _invitation.isConnected;
    const dadBlue = Color(0xFF5794D6);

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          l10n.isTamil ? 'குடும்ப இணைப்பு' : 'Family Linking',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
          onPressed: () => Navigator.of(context).pop(_invitation),
        ),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: palette.backgroundGradient,
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.familyLinkingTitle,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.familyLinkingSubtitle,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: palette.subtitleColor,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Connection Status Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isConnected
                            ? const Color(0xFF1F9D63).withValues(alpha: 0.16)
                            : palette.badgeFill,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isConnected
                                ? Icons.link_rounded
                                : Icons.link_off_rounded,
                            size: 16,
                            color: isConnected
                                ? const Color(0xFF1C8F5B)
                                : palette.accentColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isConnected
                                ? l10n.connectedLabel
                                : l10n.notConnectedLabel,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isConnected
                                  ? const Color(0xFF1C8F5B)
                                  : palette.accentColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Mom Profile Card
                    MomGlassCard(
                      palette: palette,
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: palette.accentColor,
                            child: Text(
                              widget.momName.isNotEmpty
                                  ? widget.momName[0].toUpperCase()
                                  : 'M',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.momName,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: palette.titleColor,
                                  ),
                                ),
                                Text(
                                  widget.momEmail,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: palette.badgeFill,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              l10n.momPortalTitle,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: palette.accentColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Partner Profile Card (Soft Blue accent)
                    MomGlassCard(
                      palette: palette,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: dadBlue,
                                child: Text(
                                  (_invitation.partnerName?.isNotEmpty ?? false)
                                      ? _invitation.partnerName![0].toUpperCase()
                                      : 'P',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _invitation.partnerName ??
                                          l10n.dadPortalTitle,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    Text(
                                      _invitation.partnerEmail ??
                                          l10n.notConnectedLabel,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: dadBlue.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  l10n.dadPortalTitle,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: dadBlue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (!isConnected &&
                              _invitation.status == MockInvitationStatus.none) ...[
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              height: 46,
                              child: FilledButton.icon(
                                onPressed: _openInvitePartner,
                                icon: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  size: 18,
                                ),
                                label: Text(l10n.invitePartnerButton),
                                style: FilledButton.styleFrom(
                                  backgroundColor: palette.accentColor,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                          if (_invitation.status != MockInvitationStatus.none) ...[
                            const SizedBox(height: 14),
                            _buildInvitationStatusSection(palette, l10n),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Family Sharing Preview Section
                    Text(
                      l10n.familySharingPreviewTitle,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.familySharingPreviewNotice,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.subtitleColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    MomGlassCard(
                      palette: palette,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Column(
                        children: [
                          _SharingPreviewRow(
                            palette: palette,
                            icon: Icons.child_friendly_rounded,
                            label: l10n.shareBabyDev,
                            value: _sharing.babyDevelopment,
                            onChanged: (v) => setState(() => _sharing =
                                _sharing.copyWith(babyDevelopment: v)),
                          ),
                          _SharingPreviewRow(
                            palette: palette,
                            icon: Icons.calendar_month_rounded,
                            label: l10n.shareAppointments,
                            value: _sharing.appointments,
                            onChanged: (v) => setState(() =>
                                _sharing = _sharing.copyWith(appointments: v)),
                          ),
                          _SharingPreviewRow(
                            palette: palette,
                            icon: Icons.medical_information_rounded,
                            label: l10n.shareHealthRecords,
                            value: _sharing.healthRecords,
                            onChanged: (v) => setState(() =>
                                _sharing = _sharing.copyWith(healthRecords: v)),
                          ),
                          _SharingPreviewRow(
                            palette: palette,
                            icon: Icons.mood_rounded,
                            label: l10n.shareMoodUpdates,
                            value: _sharing.moodUpdates,
                            onChanged: (v) => setState(() =>
                                _sharing = _sharing.copyWith(moodUpdates: v)),
                          ),
                          _SharingPreviewRow(
                            palette: palette,
                            icon: Icons.touch_app_rounded,
                            label: l10n.shareKickCounter,
                            value: _sharing.kickCounter,
                            onChanged: (v) => setState(() =>
                                _sharing = _sharing.copyWith(kickCounter: v)),
                          ),
                          _SharingPreviewRow(
                            palette: palette,
                            icon: Icons.restaurant_rounded,
                            label: l10n.shareNutritionUpdates,
                            value: _sharing.nutritionUpdates,
                            onChanged: (v) => setState(() => _sharing =
                                _sharing.copyWith(nutritionUpdates: v)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInvitationStatusSection(
    MomDashboardPalette palette,
    AppLocalizations l10n,
  ) {
    final status = _invitation.status;
    final (label, color) = switch (status) {
      MockInvitationStatus.pending => (
          l10n.invitationPendingLabel,
          const Color(0xFFD97706),
        ),
      MockInvitationStatus.accepted => (
          l10n.invitationAcceptedLabel,
          const Color(0xFF1C8F5B),
        ),
      MockInvitationStatus.expired => (
          l10n.invitationExpiredLabel,
          const Color(0xFFD9385A),
        ),
      MockInvitationStatus.none => ('', palette.subtitleColor),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => _showInvitationDetails(palette, l10n),
                child: Text(l10n.viewDetailsLabel),
              ),
              if (status == MockInvitationStatus.pending) ...[
                FilledButton(
                  onPressed: () => setState(() {
                    _invitation = _invitation.copyWith(
                      status: MockInvitationStatus.accepted,
                    );
                  }),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1C8F5B),
                  ),
                  child: Text(l10n.simulateAcceptLabel),
                ),
                OutlinedButton(
                  onPressed: () => setState(() {
                    _invitation = _invitation.copyWith(
                      status: MockInvitationStatus.expired,
                    );
                  }),
                  child: Text(l10n.simulateExpireLabel),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _invitation = const FamilyInvitationState();
                  }),
                  child: Text(
                    l10n.cancelInvitationLabel,
                    style: const TextStyle(color: Color(0xFFD9385A)),
                  ),
                ),
              ],
              if (status == MockInvitationStatus.expired)
                FilledButton(
                  onPressed: _openInvitePartner,
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accentColor,
                  ),
                  child: Text(l10n.invitePartnerButton),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SharingPreviewRow extends StatelessWidget {
  const _SharingPreviewRow({
    required this.palette,
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final MomDashboardPalette palette;
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 19, color: palette.accentColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: palette.titleColor,
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: palette.accentColor,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
