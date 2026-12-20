import 'package:material_ui/material_ui.dart';

import '../../../core/network/authenticated_api_client.dart';
import '../../authentication/auth_controller.dart';

import '../../../app/localization/app_localizations.dart';
import '../family/family_sharing_screen.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'privacy_security_store.dart';

enum PrivacyInfoTopic { privacyPolicy, termsConditions, dataUsage }

/// Dedicated Privacy Dashboard with Personal Information, Data Privacy,
/// configurable Privacy Controls, and Account Controls.
class PrivacyDashboardScreen extends StatefulWidget {
  const PrivacyDashboardScreen({super.key});

  @override
  State<PrivacyDashboardScreen> createState() => _PrivacyDashboardScreenState();
}

class _PrivacyDashboardScreenState extends State<PrivacyDashboardScreen> {
  final LocalPrivacySecurityStore store = LocalPrivacySecurityStore.instance;

  @override
  void initState() {
    super.initState();
    store.loadPreferences().catchError((Object error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load privacy settings: $error')),
        );
      }
    });
  }

  Future<void> _savePreferences(PrivacyControlPreferences updated) async {
    try {
      await store.updatePreferences(updated);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Privacy setting was not saved: $error')),
      );
    }
  }

  Future<void> _toggleSensitivePersonalVisibility(
    BuildContext context,
    MomDashboardPalette palette,
    LocalPrivacySecurityStore store,
    bool nextValue,
  ) async {
    if (nextValue) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: palette.scaffoldBackground,
          title: Text(
            'Enable Personal Info Visibility?',
            style: TextStyle(
              color: palette.titleColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            'Enable personal information visibility in your privacy preferences?',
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
    await _savePreferences(
      store.preferences.copyWith(personalInfoVisibility: nextValue),
    );
  }

  Future<void> _confirmResetPreferences(
    BuildContext context,
    MomDashboardPalette palette,
    LocalPrivacySecurityStore store,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          'Reset Privacy Preferences?',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Restore all privacy control toggles to their default local settings?',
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
      try {
        await store.resetPreferences();
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not reset privacy settings: $error')),
          );
        }
      }
    }
  }

  Future<void> _confirmSignOut(
    BuildContext context,
    MomDashboardPalette palette,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          'Sign Out?',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'You will be signed out of this device.',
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
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await AuthController.instance.logout();
    }
  }

  void _showSummaryDialog(
    BuildContext context,
    MomDashboardPalette palette,
    String title,
    String message,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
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
          style: TextStyle(color: palette.subtitleColor, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Close', style: TextStyle(color: palette.accentColor)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          l10n.privacySecurityTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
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
          child: AnimatedBuilder(
            animation: store,
            builder: (context, _) {
              final prefs = store.preferences;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.privacyDashboardTitle,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Personal Information
                        _SectionHeader(
                          title: 'Personal Information',
                          palette: palette,
                        ),
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 22,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            child: Column(
                              children: [
                                _DashboardRow(
                                  palette: palette,
                                  icon: Icons.person_outline_rounded,
                                  title: 'Profile Information',
                                  onTap: () => _showSummaryDialog(
                                    context,
                                    palette,
                                    'Profile Information',
                                    'Your name, contact details, and preferences are kept in temporary local state during this UI preview.',
                                  ),
                                ),
                                _DashboardRow(
                                  palette: palette,
                                  icon: Icons.pregnant_woman_rounded,
                                  title: 'Pregnancy Information',
                                  onTap: () => _showSummaryDialog(
                                    context,
                                    palette,
                                    'Pregnancy Information',
                                    'Your pregnancy dates and setup preferences are displayed for local session preview only.',
                                  ),
                                ),
                                _DashboardRow(
                                  palette: palette,
                                  icon: Icons.photo_camera_outlined,
                                  title: 'Profile Photo',
                                  onTap: () => _showSummaryDialog(
                                    context,
                                    palette,
                                    'Profile Photo',
                                    'Any selected profile photo remains local to your device preview and is not uploaded.',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Data Privacy
                        _SectionHeader(title: 'Data Privacy', palette: palette),
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 22,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            child: Column(
                              children: [
                                _DashboardRow(
                                  palette: palette,
                                  icon: Icons.dataset_outlined,
                                  title: 'Data Collection Information',
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const PrivacyInfoScreen(
                                        topic: PrivacyInfoTopic.dataUsage,
                                      ),
                                    ),
                                  ),
                                ),
                                _DashboardRow(
                                  palette: palette,
                                  icon: Icons.info_outline_rounded,
                                  title: 'Information Usage',
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const PrivacyInfoScreen(
                                        topic: PrivacyInfoTopic.dataUsage,
                                      ),
                                    ),
                                  ),
                                ),
                                _DashboardRow(
                                  palette: palette,
                                  icon: Icons.family_restroom_rounded,
                                  title: 'Family Sharing Preferences',
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const FamilySharingScreen(),
                                    ),
                                  ),
                                ),
                                _DashboardRow(
                                  palette: palette,
                                  icon: Icons.privacy_tip_outlined,
                                  title: 'Privacy Policy',
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const PrivacyInfoScreen(
                                        topic: PrivacyInfoTopic.privacyPolicy,
                                      ),
                                    ),
                                  ),
                                ),
                                _DashboardRow(
                                  palette: palette,
                                  icon: Icons.article_outlined,
                                  title: 'Terms and Conditions',
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const PrivacyInfoScreen(
                                        topic: PrivacyInfoTopic.termsConditions,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Privacy Controls
                        Row(
                          children: [
                            Expanded(
                              child: _SectionHeader(
                                title: 'Privacy Controls',
                                palette: palette,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => _confirmResetPreferences(
                                context,
                                palette,
                                store,
                              ),
                              icon: const Icon(Icons.refresh_rounded, size: 17),
                              label: const Text('Reset Preferences'),
                            ),
                          ],
                        ),
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 22,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            child: Column(
                              children: [
                                SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Family Sharing'),
                                  value: prefs.familySharing,
                                  activeTrackColor: palette.accentColor,
                                  onChanged: (v) => _savePreferences(
                                    prefs.copyWith(familySharing: v),
                                  ),
                                ),
                                SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Profile Visibility'),
                                  value: prefs.profileVisibility,
                                  activeTrackColor: palette.accentColor,
                                  onChanged: (v) => _savePreferences(
                                    prefs.copyWith(profileVisibility: v),
                                  ),
                                ),
                                SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Notification Preferences'),
                                  value: prefs.notificationPreferences,
                                  activeTrackColor: palette.accentColor,
                                  onChanged: (v) => _savePreferences(
                                    prefs.copyWith(notificationPreferences: v),
                                  ),
                                ),
                                SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text(
                                    'Personal Information Visibility',
                                  ),
                                  value: prefs.personalInfoVisibility,
                                  activeTrackColor: palette.accentColor,
                                  onChanged: (v) =>
                                      _toggleSensitivePersonalVisibility(
                                        context,
                                        palette,
                                        store,
                                        v,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Account Controls
                        _SectionHeader(
                          title: 'Account Controls',
                          palette: palette,
                        ),
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 22,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            child: Column(
                              children: [
                                _DashboardRow(
                                  palette: palette,
                                  icon: Icons.security_rounded,
                                  title: l10n.securitySettingsTitle,
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const SecuritySettingsScreen(),
                                    ),
                                  ),
                                ),
                                _DashboardRow(
                                  palette: palette,
                                  icon: Icons.logout_rounded,
                                  title: 'Sign Out',
                                  onTap: () =>
                                      _confirmSignOut(context, palette),
                                ),
                                _DashboardRow(
                                  palette: palette,
                                  icon: Icons.delete_outline_rounded,
                                  title: l10n.deleteAccountLabel,
                                  isDestructive: true,
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const DeleteAccountScreen(),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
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

/// Security Settings screen with UI-only Change Password validation,
/// password strength indicator, and mock active session info.
class SecuritySettingsScreen extends StatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  State<SecuritySettingsScreen> createState() => _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState extends State<SecuritySettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String _passwordText = '';

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  ({String label, double progress, Color color}) _strengthInfo(String value) {
    if (value.isEmpty) {
      return (label: 'Enter a password', progress: 0.0, color: Colors.grey);
    }
    int score = 0;
    if (value.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(value)) score++;
    if (RegExp(r'[0-9]').hasMatch(value)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(value)) score++;

    if (score <= 1) {
      return (label: 'Weak', progress: 0.3, color: const Color(0xFFD9385A));
    }
    if (score <= 2) {
      return (label: 'Fair', progress: 0.65, color: const Color(0xFFF59E0B));
    }
    return (label: 'Strong', progress: 1.0, color: const Color(0xFF16A34A));
  }

  void _submitPasswordPreview() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    _passwordController.clear();
    _confirmController.clear();
    setState(() {
      _passwordText = '';
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Password preview validated locally — no password was changed or sent to any server.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);
    final sessions = LocalPrivacySecurityStore.instance.activeSessions;
    final strength = _strengthInfo(_passwordText);

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          l10n.securitySettingsTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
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
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MomGlassCard(
                      palette: palette,
                      borderRadius: 24,
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Change Password (UI Preview)',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                color: palette.titleColor,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              onChanged: (v) =>
                                  setState(() => _passwordText = v),
                              decoration: InputDecoration(
                                labelText: 'New Password *',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                suffixIcon: IconButton(
                                  tooltip: 'Toggle password visibility',
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'Please enter a new password.';
                                }
                                if (v.length < 8) {
                                  return 'Password must be at least 8 characters.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: LinearProgressIndicator(
                                      value: strength.progress,
                                      minHeight: 6,
                                      backgroundColor: palette.trackColor,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        strength.color,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  strength.label,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: strength.color,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _confirmController,
                              obscureText: _obscureConfirm,
                              decoration: InputDecoration(
                                labelText: 'Confirm Password *',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                suffixIcon: IconButton(
                                  tooltip: 'Toggle confirm visibility',
                                  onPressed: () => setState(
                                    () => _obscureConfirm = !_obscureConfirm,
                                  ),
                                  icon: Icon(
                                    _obscureConfirm
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'Please confirm your password.';
                                }
                                if (v != _passwordController.text) {
                                  return 'Passwords do not match.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: _submitPasswordPreview,
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.accentColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: const Text('Update Password Preview'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _SectionHeader(
                      title: AuthController.instance.currentUser != null
                          ? 'Active Session'
                          : 'Active Session Information (Sample)',
                      palette: palette,
                    ),
                    if (AuthController.instance.currentUser != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: MomGlassCard(
                          palette: palette,
                          borderRadius: 18,
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Icon(
                                Icons.smartphone_rounded,
                                color: palette.accentColor,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'This Device',
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    Text(
                                      'Signed in · Multi-device session listing is not yet available.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                    ...sessions.map(
                      (s) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: MomGlassCard(
                          palette: palette,
                          borderRadius: 18,
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Icon(
                                Icons.smartphone_rounded,
                                color: palette.accentColor,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.deviceName,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    Text(
                                      s.lastActiveLabel,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: palette.subtitleColor,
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
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dedicated Delete Account confirmation flow (UI-only preview).
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  bool _confirmed = false;
  bool _deleting = false;
  bool _retryMode = false;
  final _confirmationController = TextEditingController();

  @override
  void dispose() {
    _confirmationController.dispose();
    super.dispose();
  }

  Future<void> _deleteAccount() async {
    if (!_confirmed || _confirmationController.text.trim() != 'DELETE') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Confirm the warning and type DELETE to continue.'),
        ),
      );
      return;
    }
    setState(() => _deleting = true);
    try {
      final api = AuthenticatedApiClient();
      try {
        await api.deleteJson(
          _retryMode ? '/users/account/deletion/retry' : '/users/account',
        );
      } on BackendApiException catch (error) {
        if (error.statusCode != 403 ||
            !error.message.toLowerCase().contains('sign in again')) {
          rethrow;
        }
        final password = await _askForPassword();
        if (password == null || !mounted) {
          setState(() => _deleting = false);
          return;
        }
        await AuthController.instance.reauthenticate(password: password);
        await api.deleteJson(
          _retryMode ? '/users/account/deletion/retry' : '/users/account',
        );
      }
      await AuthController.instance.logout();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _deleting = false;
        if (error is BackendApiException && error.statusCode == 500) {
          _retryMode = true;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Account deletion failed: $error')),
      );
    }
  }

  Future<String?> _askForPassword() async {
    final controller = TextEditingController();
    try {
      return await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Confirm your identity'),
          content: TextField(
            controller: controller,
            obscureText: true,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Account password'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          l10n.deleteAccountLabel,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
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
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: MomGlassCard(
                  palette: palette,
                  borderRadius: 24,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 40,
                        color: Color(0xFFD9385A),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'What Account Deletion Means',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: palette.titleColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Deleting your account is permanent. Your profile and personal health data will be removed, and family access will be updated.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: palette.subtitleColor,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Material(
                        type: MaterialType.transparency,
                        child: CheckboxListTile(
                          value: _confirmed,
                          activeColor: const Color(0xFFD9385A),
                          contentPadding: EdgeInsets.zero,
                          onChanged: (v) =>
                              setState(() => _confirmed = v ?? false),
                          title: Text(
                            'I understand that this permanently deletes my account.',
                            style: TextStyle(
                              fontSize: 13,
                              color: palette.titleColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _confirmationController,
                        decoration: const InputDecoration(
                          labelText: 'Type DELETE to confirm',
                          border: OutlineInputBorder(),
                        ),
                        textCapitalization: TextCapitalization.characters,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: _deleting ? null : _deleteAccount,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFD9385A),
                                foregroundColor: Colors.white,
                              ),
                              child: _deleting
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      _retryMode
                                          ? 'Retry Deletion'
                                          : 'Delete Account',
                                    ),
                            ),
                          ),
                        ],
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
}

/// Informational view for Privacy Policy, Terms and Conditions, and Data Usage.
class PrivacyInfoScreen extends StatelessWidget {
  const PrivacyInfoScreen({super.key, required this.topic});

  final PrivacyInfoTopic topic;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);

    final ({String title, String body}) content = switch (topic) {
      PrivacyInfoTopic.privacyPolicy => (
        title: 'Privacy Policy',
        body: 'Sample Informational Summary:\n\nMomCare AI respects your personal pregnancy journey. In this UI-only phase, entries you create stay in temporary local session memory on your device and are not transmitted to external servers.',
      ),
      PrivacyInfoTopic.termsConditions => (
        title: 'Terms and Conditions',
        body: 'Sample Informational Summary:\n\nMomCare AI provides educational pregnancy wellness tools and does not replace professional medical advice, diagnosis, or care from your maternity team.',
      ),
      PrivacyInfoTopic.dataUsage => (
        title: 'Data Usage Information',
        body: 'Sample Informational Summary:\n\nPersonal profile details, health logs, appointments, and sharing toggles shown in this preview are stored temporarily in local app memory for UI testing only.',
      ),
    };

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          content.title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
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
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: MomGlassCard(
                  palette: palette,
                  borderRadius: 24,
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    content.body,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.55,
                      color: palette.subtitleColor,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.palette});

  final String title;
  final MomDashboardPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
          color: palette.titleColor,
        ),
      ),
    );
  }
}

class _DashboardRow extends StatelessWidget {
  const _DashboardRow({
    required this.palette,
    required this.icon,
    required this.title,
    required this.onTap,
    this.isDestructive = false,
  });

  final MomDashboardPalette palette;
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? const Color(0xFFD9385A) : palette.titleColor;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: isDestructive ? color : palette.accentColor),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: palette.subtitleColor),
      onTap: onTap,
    );
  }
}
