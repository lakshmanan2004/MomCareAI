import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/network/ai_chat_api_client.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'health_tracking_store.dart';

/// Baby Kick Counter screen with tap-to-count animation, Start/End/Reset
/// controls, session history, and maternity care safety reminder.
class KickCounterScreen extends StatefulWidget {
  const KickCounterScreen({
    super.key,
    this.store,
  });

  final LocalHealthTrackingStore? store;

  @override
  State<KickCounterScreen> createState() => _KickCounterScreenState();
}

class _KickCounterScreenState extends State<KickCounterScreen> {
  double _buttonScale = 1.0;

  LocalHealthTrackingStore get _store =>
      widget.store ?? LocalHealthTrackingStore.instance;

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/'
        '${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  String _formatDuration(Duration duration) {
    final mins = duration.inMinutes;
    final secs = duration.inSeconds % 60;
    return '${mins}m ${secs.toString().padLeft(2, '0')}s';
  }

  Future<void> _handleKickTap() async {
    setState(() => _buttonScale = 0.93);
    _store.recordKick();
    await Future<void>.delayed(const Duration(milliseconds: 110));
    if (mounted) {
      setState(() => _buttonScale = 1.0);
    }
  }

  Future<void> _confirmReset(MomDashboardPalette palette) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          'Reset Session?',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'This will clear the current active kick count.',
          style: TextStyle(color: palette.subtitleColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: TextStyle(color: palette.subtitleColor),
            ),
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
      _store.resetActiveKickSession();
    }
  }

  void _showSessionDetails(
    MomDashboardPalette palette,
    KickSessionRecord session,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          '${session.kickCount} Kicks · ${_formatDate(session.startedAt)}',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Started: ${_formatTime(session.startedAt)}\n'
          'Ended: ${_formatTime(session.endedAt)}\n'
          'Duration: ${_formatDuration(session.duration)}\n'
          'Kicks recorded: ${session.kickTimestamps.map(_formatTime).join(', ')}',
          style: TextStyle(color: palette.subtitleColor, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Close',
              style: TextStyle(color: palette.accentColor),
            ),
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
          l10n.kickCounterTitle,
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
            animation: _store,
            builder: (context, _) {
              final hasActive = _store.hasActiveKickSession;
              final startTime = _store.activeKickSessionStart;
              final elapsed = startTime != null
                  ? DateTime.now().difference(startTime)
                  : Duration.zero;
              final sessions = _store.kickSessions;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.kickCounterTitle,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.kickCounterSubtitle,
                          style: TextStyle(
                            fontSize: 14,
                            color: palette.subtitleColor,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Safety Reminder Card
                        MomGlassCard(
                          palette: palette,
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.health_and_safety_outlined,
                                size: 20,
                                color: palette.accentColor,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  l10n.kickSafetyNote,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.4,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Main Kick Counter Card
                        MomGlassCard(
                          palette: palette,
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            children: [
                              Text(
                                '${_store.activeKickCount}',
                                style: TextStyle(
                                  fontSize: 48,
                                  fontWeight: FontWeight.w800,
                                  color: palette.accentColor,
                                ),
                              ),
                              Text(
                                hasActive
                                    ? 'Started ${_formatTime(startTime!)} · ${_formatDuration(elapsed)}'
                                    : 'Tap below to begin counting',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: palette.subtitleColor,
                                ),
                              ),
                              const SizedBox(height: 22),
                              AnimatedScale(
                                scale: _buttonScale,
                                duration: const Duration(milliseconds: 110),
                                child: Material(
                                  color: palette.accentColor,
                                  shape: const CircleBorder(),
                                  elevation: 8,
                                  shadowColor:
                                      palette.accentColor.withValues(alpha: 0.4),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: _handleKickTap,
                                    child: SizedBox(
                                      width: 156,
                                      height: 156,
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const Icon(
                                            Icons.touch_app_rounded,
                                            size: 36,
                                            color: Colors.white,
                                          ),
                                          const SizedBox(height: 8),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            child: Text(
                                              l10n.iFeltAKick,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 22),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  if (!hasActive)
                                    FilledButton.icon(
                                      onPressed: _store.startKickSession,
                                      icon: const Icon(Icons.play_arrow_rounded),
                                      label: Text(l10n.startSessionLabel),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: palette.accentColor,
                                      ),
                                    ),
                                  if (hasActive) ...[
                                    FilledButton.icon(
                                      onPressed: _store.endKickSession,
                                      icon: const Icon(Icons.stop_rounded),
                                      label: Text(l10n.endSessionLabel),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: palette.accentColor,
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => _confirmReset(palette),
                                      icon: const Icon(Icons.refresh_rounded),
                                      label: Text(l10n.resetSessionLabel),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),

                        // Session History
                        Text(
                          l10n.sessionHistoryLabel,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (sessions.isEmpty)
                          MomGlassCard(
                            palette: palette,
                            padding: const EdgeInsets.all(18),
                            child: Text(
                              'No kick counting sessions recorded yet.',
                              style: TextStyle(color: palette.subtitleColor),
                            ),
                          )
                        else
                          MomGlassCard(
                            palette: palette,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            child: Column(
                              children: sessions.map((s) {
                                return Material(
                                  type: MaterialType.transparency,
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: CircleAvatar(
                                      backgroundColor: palette.badgeFill,
                                      child: Text(
                                        '${s.kickCount}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: palette.accentColor,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      '${s.kickCount} kicks · ${_formatDuration(s.duration)}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${_formatDate(s.startedAt)} · ${_formatTime(s.startedAt)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                    trailing: Icon(
                                      Icons.chevron_right_rounded,
                                      color: palette.subtitleColor,
                                    ),
                                    onTap: () => _showSessionDetails(palette, s),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        const SizedBox(height: 14),
                        _AiVitalsTrendCard(
                          palette: palette,
                          store: _store,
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

class _AiVitalsTrendCard extends StatefulWidget {
  const _AiVitalsTrendCard({
    required this.palette,
    required this.store,
  });

  final MomDashboardPalette palette;
  final LocalHealthTrackingStore store;

  @override
  State<_AiVitalsTrendCard> createState() => _AiVitalsTrendCardState();
}

class _AiVitalsTrendCardState extends State<_AiVitalsTrendCard> {
  bool _loading = false;
  String? _summary;
  String? _disclaimer;
  String? _error;

  Future<void> _generate() async {
    final isTamil = AppLocalizations.of(context).isTamil;
    final vitals = widget.store.vitalReadings
        .take(10)
        .map((v) => '${v.kind.name}: ${v.value} ${v.unit} (${v.recordedAt.day}/${v.recordedAt.month})')
        .toList();
    final kicks = widget.store.kickSessions
        .take(10)
        .map((k) => '${k.kickCount} kicks in ${k.duration.inMinutes}m (${k.startedAt.day}/${k.startedAt.month})')
        .toList();
    if (vitals.isEmpty && kicks.isEmpty) {
      setState(() {
        _error = isTamil
            ? 'முதலில் அசைவு அல்லது உடல் அளவு பதிவுகளைச் சேர்க்கவும்.'
            : 'Log at least one kick session or vital reading first.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await AiChatApiClient().generateVitalsTrend(
        language: isTamil ? 'ta' : 'en',
        recentVitals: vitals,
        kickSessions: kicks,
      );
      if (!mounted) return;
      setState(() {
        _summary = res['summary'] as String? ?? '';
        _disclaimer = res['disclaimer'] as String?;
      });
    } on AiChatApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = isTamil
            ? 'போக்குச் சுருக்கத்தை உருவாக்க முடியவில்லை.'
            : 'Unable to generate trend summary right now.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final isTamil = AppLocalizations.of(context).isTamil;
    return MomGlassCard(
      palette: palette,
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: palette.accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isTamil ? 'AI போக்குச் சுருக்கம்' : 'AI Trend Summary',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _loading ? null : _generate,
                icon: _loading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 16),
                label: Text(isTamil ? 'பார்' : 'Summarize'),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFFD9385A)),
            ),
          ],
          if (_summary != null && _summary!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              _summary!,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: palette.titleColor,
              ),
            ),
            if (_disclaimer != null) ...[
              const SizedBox(height: 8),
              Text(
                _disclaimer!,
                style: TextStyle(fontSize: 11.5, color: palette.subtitleColor),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
