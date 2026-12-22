import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/localization/language_controller.dart';
import '../../../app/theme/portal_background_controller.dart';
import '../../../app/theme/theme_controller.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../../../core/widgets/ios_segmented_control.dart';
import '../../authentication/auth_controller.dart';
import '../home/dad_dashboard_palette.dart';
import '../home/widgets/dad_glass_card.dart';
import '../home/widgets/dad_themed_background.dart';
import 'dad_family_sharing_screen.dart';
import 'dad_profile_models.dart';

/// Organized Settings screen for the Dad Portal (Phase 4).
class DadSettingsScreen extends StatefulWidget {
  const DadSettingsScreen({
    super.key,
    required this.initialState,
    this.onStateChanged,
    this.onSignOut,
  });

  final DadProfileState initialState;
  final ValueChanged<DadProfileState>? onStateChanged;
  final Future<void> Function()? onSignOut;

  @override
  State<DadSettingsScreen> createState() => _DadSettingsScreenState();
}

class _DadSettingsScreenState extends State<DadSettingsScreen> {
  late DadProfileState _state;

  @override
  void initState() {
    super.initState();
    _state = widget.initialState;
    if (AuthController.instance.isAuthenticated) {
      final serverPrefs = FamilyContextStore.shared.notificationPreferences;
      if (serverPrefs.isNotEmpty) {
        _state = _state.copyWith(
          notifications: _state.notifications.copyWith(
            pregnancyUpdates:
                serverPrefs['family'] as bool? ??
                _state.notifications.pregnancyUpdates,
            appointmentReminders:
                serverPrefs['appointments'] as bool? ??
                _state.notifications.appointmentReminders,
          ),
        );
      }
    }
  }

  void _updateNotifications(DadNotificationPreferences prefs) {
    final prev = _state;
    final next = _state.copyWith(notifications: prefs);
    setState(() => _state = next);
    widget.onStateChanged?.call(next);
    if (AuthController.instance.isAuthenticated) {
      unawaited(
        AuthenticatedApiClient()
            .patchJson(
              '/notifications/preferences',
              body: {
                'family': prefs.pregnancyUpdates,
                'appointments': prefs.appointmentReminders,
              },
            )
            .then((_) => FamilyContextStore.shared.loadAll(forceRefresh: true))
            .catchError((_) {
              if (!mounted) return;
              setState(() => _state = prev);
              widget.onStateChanged?.call(prev);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Could not save notification preferences.'),
                ),
              );
            }),
      );
    }
  }

  void _showInfoDialog(
    DadDashboardPalette palette,
    String title,
    String message,
  ) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          title,
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          message,
          style: TextStyle(color: palette.subtitleColor, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'OK',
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

  Future<void> _showConfirmationDialog({
    required DadDashboardPalette palette,
    required String title,
    required String message,
    required String confirmLabel,
    bool isDestructive = false,
    Future<void> Function()? onConfirmed,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          title,
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          message,
          style: TextStyle(color: palette.subtitleColor, height: 1.4),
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
              confirmLabel,
              style: TextStyle(
                color: isDestructive
                    ? const Color(0xFFD64550)
                    : palette.accentColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted && onConfirmed != null) {
      await onConfirmed();
      return;
    }

    if (confirmed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            confirmLabel == 'Sign out'
                ? 'Sign out is unavailable on this screen.'
                : '$confirmLabel confirmed (UI preview only)',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
          AppLanguageController.language.value == AppLanguage.tamil
              ? 'அமைப்புகள்'
              : 'Settings',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
      ),
      body: DadThemedBackground(
        palette: palette,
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
                      // Appearance & Language.
                      _sectionTitle(
                        palette,
                        AppLanguageController.language.value ==
                                AppLanguage.tamil
                            ? 'தோற்றம் & மொழி'
                            : 'Appearance & Language',
                      ),
                      const SizedBox(height: 10),
                      DadGlassCard(
                        palette: palette,
                        borderRadius: 24,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            ValueListenableBuilder<ThemeMode>(
                              valueListenable: AppThemeController.themeMode,
                              builder: (context, mode, _) {
                                return Row(
                                  children: [
                                    Icon(
                                      Icons.palette_outlined,
                                      size: 19,
                                      color: palette.subtitleColor,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'Appearance',
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                          color: palette.titleColor,
                                        ),
                                      ),
                                    ),
                                    Flexible(
                                      child: _SegmentedPillRow(
                                        palette: palette,
                                        options: const [
                                          'Light',
                                          'Dark',
                                          'System',
                                        ],
                                        selectedIndex: switch (mode) {
                                          ThemeMode.light => 0,
                                          ThemeMode.dark => 1,
                                          ThemeMode.system => 2,
                                        },
                                        onSelect: (idx) {
                                          AppThemeController.setThemeMode(
                                            switch (idx) {
                                              0 => ThemeMode.light,
                                              1 => ThemeMode.dark,
                                              _ => ThemeMode.system,
                                            },
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 14),
                            ValueListenableBuilder<String>(
                              valueListenable: PortalBackgroundController.dadBg,
                              builder: (context, bgMode, _) {
                                return Row(
                                  children: [
                                    Icon(
                                      Icons.wallpaper_rounded,
                                      size: 19,
                                      color: palette.subtitleColor,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'Background',
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                          color: palette.titleColor,
                                        ),
                                      ),
                                    ),
                                    Flexible(
                                      child: _SegmentedPillRow(
                                        palette: palette,
                                        options: const ['Default', 'Artwork'],
                                        selectedIndex:
                                            bgMode ==
                                                    PortalBackgroundController
                                                        .artworkMode
                                                ? 1
                                                : 0,
                                        onSelect: (idx) =>
                                            PortalBackgroundController.setDadBg(
                                          idx == 1
                                              ? PortalBackgroundController
                                                    .artworkMode
                                              : PortalBackgroundController
                                                    .defaultMode,
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 14),
                            ValueListenableBuilder<AppLanguage>(
                              valueListenable: AppLanguageController.language,
                              builder: (context, lang, _) {
                                return Row(
                                  children: [
                                    Icon(
                                      Icons.translate_rounded,
                                      size: 19,
                                      color: palette.subtitleColor,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'Language',
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                          color: palette.titleColor,
                                        ),
                                      ),
                                    ),
                                    Flexible(
                                      child: _SegmentedPillRow(
                                        palette: palette,
                                        options: const ['English', 'தமிழ்'],
                                        selectedIndex:
                                            lang == AppLanguage.english ? 0 : 1,
                                        onSelect: (idx) {
                                          AppLanguageController.setLanguage(
                                            idx == 0
                                                ? AppLanguage.english
                                                : AppLanguage.tamil,
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Notifications.
                      _sectionTitle(
                        palette,
                        AppLanguageController.language.value ==
                                AppLanguage.tamil
                            ? 'அறிவிப்புகள்'
                            : 'Notifications',
                      ),
                      const SizedBox(height: 10),
                      DadGlassCard(
                        palette: palette,
                        borderRadius: 24,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            _DadSwitchRow(
                              palette: palette,
                              icon: Icons.favorite_outline_rounded,
                              label: 'Pregnancy updates',
                              value: _state.notifications.pregnancyUpdates,
                              onChanged: (v) => _updateNotifications(
                                _state.notifications.copyWith(
                                  pregnancyUpdates: v,
                                ),
                              ),
                            ),
                            _DadSwitchRow(
                              palette: palette,
                              icon: Icons.calendar_month_outlined,
                              label: 'Appointment reminders',
                              value: _state.notifications.appointmentReminders,
                              onChanged: (v) => _updateNotifications(
                                _state.notifications.copyWith(
                                  appointmentReminders: v,
                                ),
                              ),
                            ),
                            _DadSwitchRow(
                              palette: palette,
                              icon: Icons.crib_outlined,
                              label: 'Baby development updates',
                              value:
                                  _state.notifications.babyDevelopmentUpdates,
                              onChanged: (v) => _updateNotifications(
                                _state.notifications.copyWith(
                                  babyDevelopmentUpdates: v,
                                ),
                              ),
                            ),
                            _DadSwitchRow(
                              palette: palette,
                              icon: Icons.auto_awesome_outlined,
                              label: 'AI assistant updates',
                              value: _state.notifications.aiAssistantUpdates,
                              onChanged: (v) => _updateNotifications(
                                _state.notifications.copyWith(
                                  aiAssistantUpdates: v,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Privacy & Security.
                      _sectionTitle(
                        palette,
                        AppLanguageController.language.value ==
                                AppLanguage.tamil
                            ? 'தனியுரிமை & பாதுகாப்பு'
                            : 'Privacy & Security',
                      ),
                      const SizedBox(height: 10),
                      DadGlassCard(
                        palette: palette,
                        borderRadius: 24,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 8,
                        ),
                        child: Column(
                          children: [
                            _DadSettingsRow(
                              palette: palette,
                              icon: Icons.privacy_tip_outlined,
                              label: 'Privacy overview',
                              onTap: () => _showInfoDialog(
                                palette,
                                'Privacy Overview',
                                'Dad Portal displays only information Mom chooses to share with you.',
                              ),
                            ),
                            Divider(
                              height: 1,
                              thickness: 0.7,
                              color: palette.trackColor,
                            ),
                            _DadSettingsRow(
                              palette: palette,
                              icon: Icons.people_outline_rounded,
                              label: 'Sharing permissions',
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (context) =>
                                        DadFamilySharingScreen(
                                          initialState: _state,
                                          onStateChanged: (next) {
                                            setState(() => _state = next);
                                            widget.onStateChanged?.call(next);
                                          },
                                        ),
                                  ),
                                );
                              },
                            ),
                            Divider(
                              height: 1,
                              thickness: 0.7,
                              color: palette.trackColor,
                            ),
                            _DadSettingsRow(
                              palette: palette,
                              icon: Icons.security_rounded,
                              label: 'Security information',
                              onTap: () => _showInfoDialog(
                                palette,
                                'Security Information',
                                'Account authentication and family access controls are managed securely.',
                              ),
                            ),
                            Divider(
                              height: 1,
                              thickness: 0.7,
                              color: palette.trackColor,
                            ),
                            _DadSettingsRow(
                              palette: palette,
                              icon: Icons.badge_outlined,
                              label: 'Account information',
                              onTap: () => _showInfoDialog(
                                palette,
                                'Account Information',
                                '${_state.displayName}\n${_state.email}',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      // About.
                      _sectionTitle(
                        palette,
                        AppLanguageController.language.value ==
                                AppLanguage.tamil
                            ? 'பற்றி'
                            : 'About',
                      ),
                      const SizedBox(height: 10),
                      DadGlassCard(
                        palette: palette,
                        borderRadius: 24,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 8,
                        ),
                        child: Column(
                          children: [
                            _DadSettingsRow(
                              palette: palette,
                              icon: Icons.info_outline_rounded,
                              label: 'About MomCare AI (v1.0.0)',
                              onTap: () => _showInfoDialog(
                                palette,
                                'About MomCare AI',
                                'MomCare AI v1.0.0 — Supporting expectant mothers and fathers together.',
                              ),
                            ),
                            Divider(
                              height: 1,
                              thickness: 0.7,
                              color: palette.trackColor,
                            ),
                            _DadSettingsRow(
                              palette: palette,
                              icon: Icons.help_outline_rounded,
                              label: 'Help & support',
                              onTap: () => _showInfoDialog(
                                palette,
                                'Help & Support',
                                'Contact MomCare AI support or consult your care provider for medical questions.',
                              ),
                            ),
                            Divider(
                              height: 1,
                              thickness: 0.7,
                              color: palette.trackColor,
                            ),
                            _DadSettingsRow(
                              palette: palette,
                              icon: Icons.article_outlined,
                              label: 'Terms & privacy policy',
                              onTap: () => _showInfoDialog(
                                palette,
                                'Terms & Privacy Policy',
                                'MomCare AI provides educational guidance and respects your family\'s privacy.',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Account.
                      _sectionTitle(
                        palette,
                        AppLanguageController.language.value ==
                                AppLanguage.tamil
                            ? 'கணக்கு'
                            : 'Account',
                      ),
                      const SizedBox(height: 10),
                      DadGlassCard(
                        palette: palette,
                        borderRadius: 24,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 8,
                        ),
                        child: Column(
                          children: [
                            _DadSettingsRow(
                              palette: palette,
                              icon: Icons.logout_rounded,
                              label: 'Sign out',
                              onTap: () => _showConfirmationDialog(
                                palette: palette,
                                title: 'Sign out?',
                                message: 'Are you sure you want to sign out of the Dad Portal?',
                                confirmLabel: 'Sign out',
                                onConfirmed: widget.onSignOut,
                              ),
                            ),
                            Divider(
                              height: 1,
                              thickness: 0.7,
                              color: palette.trackColor,
                            ),
                            _DadSettingsRow(
                              palette: palette,
                              icon: Icons.delete_outline_rounded,
                              label: AppLanguageController.language.value ==
                                      AppLanguage.tamil
                                  ? 'கணக்கை நீக்கு'
                                  : 'Delete account',
                              isDestructive: true,
                              onTap: () => _showConfirmationDialog(
                                palette: palette,
                                title: AppLanguageController.language.value ==
                                        AppLanguage.tamil
                                    ? 'கணக்கை நீக்கவா?'
                                    : 'Delete account?',
                                message: AppLanguageController.language.value ==
                                        AppLanguage.tamil
                                    ? 'உங்கள் கணக்கு நிரந்தரமாக நீக்கப்படும். இதை மாற்ற முடியாது.'
                                    : 'This permanently deletes your account and cannot be undone. You may need to sign in again first.',
                                confirmLabel: AppLanguageController.language
                                            .value ==
                                        AppLanguage.tamil
                                    ? 'நீக்கு'
                                    : 'Delete',
                                isDestructive: true,
                                onConfirmed:
                                    AuthController.instance.isAuthenticated
                                    ? () async {
                                        final messenger =
                                            ScaffoldMessenger.of(context);
                                        try {
                                          await AuthenticatedApiClient()
                                              .deleteJson('/users/account');
                                          await widget.onSignOut?.call();
                                        } on BackendApiException catch (e) {
                                          if (!mounted) return;
                                          messenger.showSnackBar(
                                            SnackBar(content: Text(e.message)),
                                          );
                                        } catch (_) {
                                          if (!mounted) return;
                                          messenger.showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Could not delete account right now.',
                                              ),
                                            ),
                                          );
                                        }
                                      }
                                    : null,
                              ),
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

  Widget _sectionTitle(DadDashboardPalette palette, String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: palette.titleColor,
      ),
    );
  }
}

class _SegmentedPillRow extends StatelessWidget {
  const _SegmentedPillRow({
    required this.palette,
    required this.options,
    required this.selectedIndex,
    required this.onSelect,
  });

  final DadDashboardPalette palette;
  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final width = options.length >= 3 ? 186.0 : 136.0;
    return SizedBox(
      width: width,
      child: IosSegmentedControl(
        options: options,
        selectedIndex: selectedIndex,
        accentColor: palette.accentColor,
        subtitleColor: palette.subtitleColor,
        trackColor: palette.trackColor,
        onChanged: onSelect,
      ),
    );
  }
}

class _DadSwitchRow extends StatelessWidget {
  const _DadSwitchRow({
    required this.palette,
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final DadDashboardPalette palette;
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 19, color: palette.subtitleColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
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

class _DadSettingsRow extends StatelessWidget {
  const _DadSettingsRow({
    required this.palette,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  final DadDashboardPalette palette;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? const Color(0xFFD64550) : palette.titleColor;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: isDestructive
                  ? const Color(0xFFD64550)
                  : palette.subtitleColor,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: palette.subtitleColor,
            ),
          ],
        ),
      ),
    );
  }
}
