import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../../authentication/auth_controller.dart';
import '../../dad/home/dad_dashboard_palette.dart';
import '../../dad/home/widgets/dad_themed_background.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/widgets/mom_themed_background.dart';
import 'invite_partner_screen.dart';

/// Both parents see the same server permissions. Only Mom can change them.
class ConnectedFamilyView extends StatefulWidget {
  const ConnectedFamilyView({super.key, required this.dad});
  final bool dad;

  @override
  State<ConnectedFamilyView> createState() => _ConnectedFamilyViewState();
}

class _ConnectedFamilyViewState extends State<ConnectedFamilyView> {
  final store = FamilyContextStore.shared;
  final api = AuthenticatedApiClient();
  final account = AuthController.instance.currentUser;
  bool busy = true;
  bool failed = false;
  Map<String, dynamic> invitation = {};

  bool get active =>
      mounted &&
      account != null &&
      AuthController.instance.currentUser == account;
  String label(String en, String ta) =>
      AppLocalizations.of(context).isTamil ? ta : en;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh([Future<void> Function()? action]) async {
    if (!active) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      if (action != null) {
        await action();
        if (!active) return;
        store.reset();
      }
      await store.loadAll(forceRefresh: true);
      if (!active) return;
      if (store.errorMessage != null ||
          store.userProfile?.uid != account?.uid) {
        throw StateError('Family unavailable');
      }
      invitation = store.family?.dadUid == null
          ? await api.getJson('/families/invitations/current')
          : {};
    } catch (_) {
      failed = true;
    } finally {
      if (active) setState(() => busy = false);
    }
  }

  Future<void> _confirm(
    String prompt,
    Future<void> Function() action, {
    required Color accentColor,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(prompt),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(label('Cancel', 'ரத்து')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: accentColor),
            child: Text(label('Confirm', 'உறுதி செய்')),
          ),
        ],
      ),
    );
    if (confirmed == true && active) await _refresh(action);
  }

  Future<void> _invite() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const InvitePartnerScreen()));
    if (active) await _refresh();
  }

  IconData _permissionIcon(String key) => switch (key) {
        'pregnancy_profile' => Icons.calendar_today_rounded,
        'health_records' => Icons.description_outlined,
        'appointments' => Icons.event_available_rounded,
        'baby_development' => Icons.child_care_rounded,
        'kick_count' => Icons.touch_app_rounded,
        'nutrition_updates' => Icons.restaurant_rounded,
        'mood_updates' => Icons.mood_rounded,
        _ => Icons.verified_user_outlined,
      };

  Widget _glassCard({
    required bool isDark,
    required Color accent,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(18),
  }) {
    final topColor = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.white.withValues(alpha: 0.42);
    final midColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.24);
    final bottomColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.32);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.26)
        : Colors.white.withValues(alpha: 0.78);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.36)
                : accent.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [topColor, midColor, bottomColor],
              ),
              border: Border.all(color: borderColor, width: 1.15),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final momP = MomDashboardPalette.fromBrightness(isDark);
    final dadP = DadDashboardPalette.fromBrightness(isDark);

    final scaffoldBg =
        widget.dad ? dadP.scaffoldBackground : momP.scaffoldBackground;
    final titleColor = widget.dad ? dadP.titleColor : momP.titleColor;
    final subtitleColor = widget.dad ? dadP.subtitleColor : momP.subtitleColor;
    final accentColor = widget.dad ? dadP.accentColor : momP.accentColor;
    final badgeFill = widget.dad ? dadP.badgeFill : momP.badgeFill;
    final trackColor = widget.dad ? dadP.trackColor : momP.trackColor;

    final family = store.family;
    final permissions = store.sharingPermissions;
    final id = invitation['invitation_id'];
    final sender = invitation['sender'] ?? label('Mom', 'அம்மா');
    final labels = {
      'pregnancy_profile': label('Pregnancy dates', 'கர்ப்பக் கால தேதிகள்'),
      'health_records': label('Health records', 'மருத்துவப் பதிவுகள்'),
      'appointments': label('Appointments', 'சந்திப்புகள்'),
      'baby_development': label('Baby development', 'குழந்தை வளர்ச்சி'),
      'kick_count': label('Baby movements', 'குழந்தை அசைவுகள்'),
      'nutrition_updates': label('Nutrition', 'ஊட்டச்சத்து'),
      'mood_updates': label('Mood', 'மனநிலை'),
    };

    return Scaffold(
      backgroundColor: scaffoldBg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: titleColor),
        title: Text(
          label('Family sharing', 'குடும்பப் பகிர்வு'),
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: titleColor,
          ),
        ),
        actions: [
          IconButton(
            onPressed: busy ? null : () => _refresh(),
            icon: Icon(Icons.refresh_rounded, color: titleColor),
            tooltip: label('Refresh', 'புதுப்பி'),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          final inner = SafeArea(
          child: busy
              ? Center(child: CircularProgressIndicator(color: accentColor))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: [
                    if (failed || !active)
                      _glassCard(
                        isDark: isDark,
                        accent: accentColor,
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: const Color(0xFFD9385A)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: const Icon(
                                Icons.wifi_off_rounded,
                                size: 26,
                                color: Color(0xFFD9385A),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              label(
                                'Couldn’t load family sharing',
                                'பகிர்வைப் புதுப்பிக்க முடியவில்லை',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: titleColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              label(
                                'Check your connection and verify your email, then try again.',
                                'இணைய இணைப்பையும் மின்னஞ்சல் சரிபார்ப்பையும் பார்த்து மீண்டும் முயலவும்.',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: subtitleColor,
                              ),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: () => _refresh(),
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: Text(label('Try again', 'மீண்டும் முயற்சி')),
                              style: FilledButton.styleFrom(
                                backgroundColor: accentColor,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (family?.dadUid != null && permissions != null) ...[
                      _glassCard(
                        isDark: isDark,
                        accent: accentColor,
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: badgeFill,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Icon(
                                Icons.family_restroom_rounded,
                                color: accentColor,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    label('Family connected', 'குடும்பம் இணைக்கப்பட்டுள்ளது'),
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: titleColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    label(
                                      'Dad can only view what Mom shares.',
                                      'அம்மா பகிர்வதை மட்டும் அப்பா பார்க்கலாம்.',
                                    ),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: subtitleColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _glassCard(
                        isDark: isDark,
                        accent: accentColor,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < labels.length; i++) ...[
                              Builder(
                                builder: (_) {
                                  final entry = labels.entries.elementAt(i);
                                  return SwitchListTile(
                                    activeThumbColor: accentColor,
                                    secondary: Icon(
                                      _permissionIcon(entry.key),
                                      size: 20,
                                      color: accentColor,
                                    ),
                                    title: Text(
                                      entry.value,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                        color: titleColor,
                                      ),
                                    ),
                                    value: permissions.toJson()[entry.key] == true,
                                    onChanged: widget.dad
                                        ? null
                                        : (value) => _confirm(
                                            value
                                                ? label(
                                                    'Share ${entry.value} with Dad?',
                                                    '${entry.value} பகிரவா?',
                                                  )
                                                : label(
                                                    'Stop sharing ${entry.value}?',
                                                    '${entry.value} பகிர்வை நிறுத்தவா?',
                                                  ),
                                            () async {
                                              await api.patchJson(
                                                '/families/${family!.familyId}/sharing',
                                                body: {entry.key: value},
                                              );
                                            },
                                            accentColor: accentColor,
                                          ),
                                  );
                                },
                              ),
                              if (i != labels.length - 1)
                                Divider(
                                  height: 1,
                                  thickness: 0.7,
                                  indent: 16,
                                  endIndent: 16,
                                  color: trackColor,
                                ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                          child: OutlinedButton.icon(
                            onPressed: () => _confirm(
                              widget.dad
                                  ? label(
                                      'Disconnect from Mom?',
                                      'அம்மாவுடன் உள்ள இணைப்பை நீக்கவா?',
                                    )
                                  : label(
                                      'Disconnect and stop sharing with Dad?',
                                      'இணைப்பையும் பகிர்வையும் நிறுத்தவா?',
                                    ),
                              () async {
                                await api.postJson(
                                  '/families/${family!.familyId}/unlink',
                                );
                              },
                              accentColor: const Color(0xFFD9385A),
                            ),
                            icon: const Icon(
                              Icons.link_off_rounded,
                              size: 18,
                              color: Color(0xFFD9385A),
                            ),
                            label: Text(
                              label('Disconnect family', 'இணைப்பை நீக்கு'),
                              style: const TextStyle(
                                color: Color(0xFFD9385A),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: isDark
                                  ? const Color(0xFFD9385A)
                                      .withValues(alpha: 0.16)
                                  : Colors.white.withValues(alpha: 0.62),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: BorderSide(
                                color: const Color(0xFFD9385A)
                                    .withValues(alpha: 0.55),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ] else if (!widget.dad) ...[
                      if (invitation['partner_email'] != null)
                        _glassCard(
                          isDark: isDark,
                          accent: accentColor,
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: badgeFill,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Icon(
                                  Icons.schedule_send_rounded,
                                  size: 28,
                                  color: accentColor,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                label('Invitation sent', 'அழைப்பு அனுப்பப்பட்டது'),
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: titleColor,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                label(
                                  'Waiting for ${invitation['partner_email']} to respond. Invitations stay valid for 7 days.',
                                  '${invitation['partner_email']} பதிலுக்குக் காத்திருக்கிறோம். அழைப்பு 7 நாட்கள் செல்லும்.',
                                ),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.45,
                                  color: subtitleColor,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        final messenger =
                                            ScaffoldMessenger.of(context);
                                        final sentMsg = label(
                                          'Invitation email resent.',
                                          'அழைப்பு மின்னஞ்சல் மீண்டும் அனுப்பப்பட்டது.',
                                        );
                                        final failMsg = label(
                                          'Could not resend email right now.',
                                          'இப்போது மின்னஞ்சல் அனுப்ப முடியவில்லை.',
                                        );
                                        _refresh(() async {
                                          final res = await api.postJson(
                                            '/families/invitations/resend',
                                          );
                                          if (!mounted) return;
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                res['email_sent'] == true
                                                    ? sentMsg
                                                    : failMsg,
                                              ),
                                            ),
                                          );
                                        });
                                      },
                                      icon: Icon(
                                        Icons.send_rounded,
                                        size: 16,
                                        color: accentColor,
                                      ),
                                      label: Text(
                                        label('Resend', 'மீண்டும் அனுப்பு'),
                                        style: TextStyle(
                                          color: accentColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: BorderSide(
                                          color: accentColor.withValues(
                                            alpha: 0.45,
                                          ),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _confirm(
                                        label(
                                          'Cancel this pending invitation?',
                                          'இந்த அழைப்பை ரத்து செய்யவா?',
                                        ),
                                        () async {
                                          await api.deleteJson(
                                            '/families/invitations/current',
                                          );
                                        },
                                        accentColor: const Color(0xFFD9385A),
                                      ),
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: Color(0xFFD9385A),
                                      ),
                                      label: Text(
                                        label('Cancel', 'ரத்து'),
                                        style: const TextStyle(
                                          color: Color(0xFFD9385A),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: BorderSide(
                                          color: const Color(0xFFD9385A)
                                              .withValues(alpha: 0.45),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        )
                      else
                        _glassCard(
                          isDark: isDark,
                          accent: accentColor,
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    color: badgeFill,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Icon(
                                    Icons.family_restroom_rounded,
                                    size: 30,
                                    color: accentColor,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                label(
                                  'Share this journey with Dad',
                                  'அப்பாவுடன் இந்தப் பயணத்தைப் பகிரவும்',
                                ),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: titleColor,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                label(
                                  'Invite your partner so he can stay updated on pregnancy dates, appointments, and shared tasks. You stay in complete control of what is shared.',
                                  'கர்ப்பக் கால தேதிகள், சந்திப்புகள் மற்றும் பணிகளைப் பகிர உங்கள் துணையை அழையுங்கள். எதைப் பகிர்வது என்பது முழுமையாக உங்கள் கட்டுப்பாட்டில் இருக்கும்.',
                                ),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.2,
                                  height: 1.48,
                                  color: subtitleColor,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: badgeFill.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.verified_user_outlined,
                                      size: 18,
                                      color: accentColor,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        label(
                                          'Every category can be turned ON or OFF anytime.',
                                          'ஒவ்வொரு பிரிவையும் எப்போது வேண்டுமானாலும் இயக்கலாம் அல்லது நிறுத்தலாம்.',
                                        ),
                                        style: TextStyle(
                                          fontSize: 12.2,
                                          color: titleColor,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              FilledButton.icon(
                                onPressed: _invite,
                                icon: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  size: 19,
                                ),
                                label: Text(
                                  label('Invite Dad', 'அப்பாவை அழை'),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: accentColor,
                                  foregroundColor: Colors.white,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ] else if (id != null)
                      _glassCard(
                        isDark: isDark,
                        accent: accentColor,
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  color: badgeFill,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Icon(
                                  Icons.mail_outline_rounded,
                                  size: 28,
                                  color: accentColor,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              label(
                                'Invitation from $sender',
                                '$sender அனுப்பிய அழைப்பு',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: titleColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              label(
                                'Connect to view updates and shared tasks from Mom.',
                                'அம்மாவின் தகவல்களையும் பகிரப்பட்ட பணிகளையும் பார்க்க இணைக்கவும்.',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.2,
                                color: subtitleColor,
                              ),
                            ),
                            const SizedBox(height: 18),
                            FilledButton.icon(
                              onPressed: () => _confirm(
                                label(
                                  'Connect with $sender?',
                                  '$sender உடன் இணையவா?',
                                ),
                                () async {
                                  await api.postJson(
                                    '/families/invitations/accept?invitation_id=${Uri.encodeQueryComponent(id as String)}',
                                  );
                                },
                                accentColor: accentColor,
                              ),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(label('Accept', 'ஏற்கவும்')),
                              style: FilledButton.styleFrom(
                                backgroundColor: accentColor,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: () => _confirm(
                                label(
                                  'Decline this invitation?',
                                  'அழைப்பை நிராகரிக்கவா?',
                                ),
                                () async {
                                  await api.postJson(
                                    '/families/invitations/reject?invitation_id=${Uri.encodeQueryComponent(id as String)}',
                                  );
                                },
                                accentColor: accentColor,
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: titleColor,
                                side: BorderSide(
                                  color: subtitleColor.withValues(alpha: 0.40),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(label('Decline', 'நிராகரி')),
                            ),
                          ],
                        ),
                      )
                    else
                      _glassCard(
                        isDark: isDark,
                        accent: accentColor,
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: badgeFill,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Icon(
                                Icons.family_restroom_rounded,
                                size: 28,
                                color: accentColor,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              label('No invitations yet', 'இன்னும் அழைப்பு இல்லை'),
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                color: titleColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              label(
                                'Ask Mom to invite you using your verified email address.',
                                'சரிபார்த்த மின்னஞ்சல் முகவரிக்கு அம்மாவிடம் அழைப்பு அனுப்பச் சொல்லுங்கள்.',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.2,
                                height: 1.45,
                                color: subtitleColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
          );
          return widget.dad
              ? DadThemedBackground(palette: dadP, child: inner)
              : MomThemedBackground(palette: momP, child: inner);
        },
      ),
    );
  }
}
