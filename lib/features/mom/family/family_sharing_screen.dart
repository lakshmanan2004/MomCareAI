import '../../authentication/auth_controller.dart';
import '../../mom/family/connected_family_view.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../health/mom_health_view.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'family_linking_models.dart';
import 'family_linking_screen.dart';
import 'family_sharing_store.dart';

/// Dedicated Family Sharing Dashboard with connected partner status,
/// 8 local preview permission toggles, reset confirmation, and Mom/Partner View.
class FamilySharingScreen extends StatefulWidget {
  const FamilySharingScreen({
    super.key,
    this.momName = 'Kavitha',
    this.momEmail = 'mom@example.com',
  });

  final String momName;
  final String momEmail;

  @override
  State<FamilySharingScreen> createState() => _FamilySharingScreenState();
}

class _FamilySharingScreenState extends State<FamilySharingScreen> {
  final LocalFamilySharingStore _store = LocalFamilySharingStore.instance;
  bool _partnerView = false;

  Future<void> _openFamilyLinking() async {
    final result = await Navigator.of(context).push<FamilyInvitationState>(
      MaterialPageRoute<FamilyInvitationState>(
        builder: (_) => FamilyLinkingScreen(
          momName: widget.momName,
          momEmail: widget.momEmail,
          initialInvitation: _store.invitation,
        ),
      ),
    );
    if (result != null) {
      _store.setInvitation(result);
    }
  }

  Future<void> _toggleSensitiveHealthRecords(
    MomDashboardPalette palette,
    bool nextValue,
  ) async {
    if (nextValue) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: palette.scaffoldBackground,
          title: Text(
            'Enable Health Records Preview?',
            style: TextStyle(
              color: palette.titleColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            'Health Records may contain sensitive medical details. Enable this category in the local Partner View preview?',
            style: TextStyle(color: palette.subtitleColor),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: palette.accentColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Enable'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    _store.updatePermissions(
      _store.permissions.copyWith(healthRecords: nextValue),
    );
  }

  Future<void> _confirmReset(MomDashboardPalette palette) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          'Reset Sharing Preferences?',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Restore all 8 sharing preview toggles to their default settings?',
          style: TextStyle(color: palette.subtitleColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Reset',
              style: TextStyle(
                color: Color(0xFFD9385A),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      _store.resetPermissions();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (AuthController.instance.isAuthenticated) {
      return const ConnectedFamilyView(dad: false);
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);
    final partnerAccent =
        isDark ? const Color(0xFF7CB8FF) : const Color(0xFF2D7FF9);

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          l10n.familySharingTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
      ),
      body: Container(
        constraints: const BoxConstraints.expand(),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _partnerView
                ? (isDark
                    ? const [Color(0xFF0E1B2B), Color(0xFF14283F)]
                    : const [Color(0xFFEEF6FF), Color(0xFFDCEBFF)])
                : palette.backgroundGradient,
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _store,
            builder: (context, _) {
              final invitation = _store.invitation;
              final perms = _store.permissions;
              final isConnected = invitation.isConnected;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.familySharingTitle,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Partner Status Card / Empty State
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 24,
                          padding: const EdgeInsets.all(18),
                          child: isConnected
                              ? Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 24,
                                      backgroundColor: partnerAccent.withValues(
                                        alpha: 0.16,
                                      ),
                                      child: Text(
                                        (invitation.partnerName?.isNotEmpty ??
                                                false)
                                            ? invitation.partnerName![0]
                                                .toUpperCase()
                                            : 'P',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: partnerAccent,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            invitation.partnerName ?? 'Partner',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                          Text(
                                            'Connected · ${invitation.partnerEmail ?? 'Partner Portal'}',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: palette.subtitleColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _openFamilyLinking,
                                      child: const Text('Manage'),
                                    ),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.noPartnerConnectedLabel,
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Link your partner in Family Linking to preview how your shared pregnancy updates look.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    FilledButton.icon(
                                      onPressed: _openFamilyLinking,
                                      icon: const Icon(
                                        Icons.person_add_alt_1_rounded,
                                        size: 18,
                                      ),
                                      label: Text(l10n.connectPartnerLabel),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: palette.accentColor,
                                        foregroundColor: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 14),

                        // Mom View / Partner View Draggable Liquid Glass Switcher
                        LiquidGlassSlidingBar(
                          itemCount: 2,
                          selectedIndex: _partnerView ? 1 : 0,
                          height: 48,
                          borderRadius: 999,
                          pillBorderRadius: 999,
                          padding: const EdgeInsets.all(4.5),
                          palette: palette,
                          isDark: isDark,
                          onSelected: (index) {
                            setState(() {
                              _partnerView = index == 1;
                            });
                          },
                          itemBuilder: (context, index, isSelected) {
                            final isPartnerTab = index == 1;
                            final activeColor = isPartnerTab
                                ? partnerAccent
                                : palette.accentColor;
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  isPartnerTab
                                      ? Icons.visibility_outlined
                                      : Icons.favorite_rounded,
                                  size: 17,
                                  color: isSelected
                                      ? activeColor
                                      : palette.subtitleColor,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  isPartnerTab
                                      ? l10n.partnerViewLabel
                                      : l10n.momViewLabel,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? activeColor
                                        : palette.titleColor,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 14),

                        // Preview Notice
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 18,
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                size: 19,
                                color: _partnerView
                                    ? partnerAccent
                                    : palette.accentColor,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'These are preview preferences. Your information is not actually shared or synchronized.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        if (!_partnerView) ...[
                          // Summary & Reset
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${perms.enabledCount} of ${perms.totalCount} categories enabled',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.titleColor,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => _confirmReset(palette),
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  size: 17,
                                ),
                                label: Text(l10n.resetPreferencesLabel),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          MomGlassCard(
                            palette: palette,
                            borderRadius: 24,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Material(
                              type: MaterialType.transparency,
                              child: Column(
                              children: [
                                _PermissionToggleRow(
                                  palette: palette,
                                  icon: Icons.child_care_rounded,
                                  title: 'Baby Development',
                                  value: perms.babyDevelopment,
                                  onChanged: (v) => _store.updatePermissions(
                                    perms.copyWith(babyDevelopment: v),
                                  ),
                                ),
                                _PermissionToggleRow(
                                  palette: palette,
                                  icon: Icons.timeline_rounded,
                                  title: 'Pregnancy Progress',
                                  value: perms.pregnancyProgress,
                                  onChanged: (v) => _store.updatePermissions(
                                    perms.copyWith(pregnancyProgress: v),
                                  ),
                                ),
                                _PermissionToggleRow(
                                  palette: palette,
                                  icon: Icons.calendar_month_rounded,
                                  title: 'Appointments',
                                  value: perms.appointments,
                                  onChanged: (v) => _store.updatePermissions(
                                    perms.copyWith(appointments: v),
                                  ),
                                ),
                                _PermissionToggleRow(
                                  palette: palette,
                                  icon: Icons.description_outlined,
                                  title: 'Health Records',
                                  subtitle: 'Sensitive medical documents',
                                  value: perms.healthRecords,
                                  onChanged: (v) =>
                                      _toggleSensitiveHealthRecords(
                                    palette,
                                    v,
                                  ),
                                ),
                                _PermissionToggleRow(
                                  palette: palette,
                                  icon: Icons.mood_rounded,
                                  title: 'Mood Updates',
                                  value: perms.moodUpdates,
                                  onChanged: (v) => _store.updatePermissions(
                                    perms.copyWith(moodUpdates: v),
                                  ),
                                ),
                                _PermissionToggleRow(
                                  palette: palette,
                                  icon: Icons.touch_app_rounded,
                                  title: 'Kick Counter',
                                  value: perms.kickCounter,
                                  onChanged: (v) => _store.updatePermissions(
                                    perms.copyWith(kickCounter: v),
                                  ),
                                ),
                                _PermissionToggleRow(
                                  palette: palette,
                                  icon: Icons.restaurant_rounded,
                                  title: 'Nutrition Updates',
                                  value: perms.nutritionUpdates,
                                  onChanged: (v) => _store.updatePermissions(
                                    perms.copyWith(nutritionUpdates: v),
                                  ),
                                ),
                                _PermissionToggleRow(
                                  palette: palette,
                                  icon: Icons.directions_walk_rounded,
                                  title: 'Wellness Activities',
                                  value: perms.wellnessActivities,
                                  onChanged: (v) => _store.updatePermissions(
                                    perms.copyWith(wellnessActivities: v),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ),
                        ] else ...[
                          // Partner View Preview (only enabled categories shown!)
                          Text(
                            'Partner View Preview',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (perms.enabledCount == 0)
                            MomGlassCard(
                              palette: palette,
                              borderRadius: 22,
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'No categories are currently enabled for Partner View.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: palette.subtitleColor,
                                ),
                              ),
                            )
                          else ...[
                            if (perms.babyDevelopment)
                              _PartnerPreviewCard(
                                palette: palette,
                                accent: partnerAccent,
                                icon: Icons.child_care_rounded,
                                title: 'Baby Development',
                                summary:
                                    'Weekly baby growth milestones preview is visible.',
                              ),
                            if (perms.pregnancyProgress)
                              _PartnerPreviewCard(
                                palette: palette,
                                accent: partnerAccent,
                                icon: Icons.timeline_rounded,
                                title: 'Pregnancy Progress',
                                summary:
                                    'Current week and trimester overview preview is visible.',
                              ),
                            if (perms.appointments)
                              _PartnerPreviewCard(
                                palette: palette,
                                accent: partnerAccent,
                                icon: Icons.calendar_month_rounded,
                                title: 'Appointments',
                                summary:
                                    'Upcoming doctor visit dates preview is visible.',
                              ),
                            if (perms.healthRecords)
                              _PartnerPreviewCard(
                                palette: palette,
                                accent: partnerAccent,
                                icon: Icons.description_outlined,
                                title: 'Health Records',
                                summary:
                                    'Shared medical document summaries preview is visible.',
                              ),
                            if (perms.moodUpdates)
                              _PartnerPreviewCard(
                                palette: palette,
                                accent: partnerAccent,
                                icon: Icons.mood_rounded,
                                title: 'Mood Updates',
                                summary:
                                    'Recent emotional check-in preview is visible.',
                              ),
                            if (perms.kickCounter)
                              _PartnerPreviewCard(
                                palette: palette,
                                accent: partnerAccent,
                                icon: Icons.touch_app_rounded,
                                title: 'Kick Counter',
                                summary:
                                    'Recent movement session count preview is visible.',
                              ),
                            if (perms.nutritionUpdates)
                              _PartnerPreviewCard(
                                palette: palette,
                                accent: partnerAccent,
                                icon: Icons.restaurant_rounded,
                                title: 'Nutrition Updates',
                                summary:
                                    'Daily meal & water glass progress preview is visible.',
                              ),
                            if (perms.wellnessActivities)
                              _PartnerPreviewCard(
                                palette: palette,
                                accent: partnerAccent,
                                icon: Icons.directions_walk_rounded,
                                title: 'Wellness Activities',
                                summary:
                                    'Recent gentle movement session preview is visible.',
                              ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PermissionToggleRow extends StatelessWidget {
  const _PermissionToggleRow({
    required this.palette,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final MomDashboardPalette palette;
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      secondary: Icon(icon, color: palette.accentColor, size: 21),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: palette.titleColor,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              style: TextStyle(fontSize: 12, color: palette.subtitleColor),
            )
          : null,
      value: value,
      activeTrackColor: palette.accentColor,
      onChanged: onChanged,
    );
  }
}

class _PartnerPreviewCard extends StatelessWidget {
  const _PartnerPreviewCard({
    required this.palette,
    required this.accent,
    required this.icon,
    required this.title,
    required this.summary,
  });

  final MomDashboardPalette palette;
  final Color accent;
  final IconData icon;
  final String title;
  final String summary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MomGlassCard(
        palette: palette,
        borderRadius: 20,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: accent.withValues(alpha: 0.14),
              ),
              child: Icon(icon, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: palette.titleColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    summary,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: palette.subtitleColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
