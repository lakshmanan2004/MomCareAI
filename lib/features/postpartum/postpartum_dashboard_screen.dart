import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../core/network/ai_chat_api_client.dart';
import '../../core/widgets/mom_ai_response_view.dart';
import '../mom/home/mom_dashboard_palette.dart';
import '../mom/home/mom_glass_card.dart';
import 'baby_care/baby_care_screen.dart';
import 'mom_recovery/mom_recovery_screen.dart';
import 'postpartum_store.dart';
import 'vaccination/vaccination_tracker_screen.dart';

/// Dedicated Postpartum Dashboard with navigation to Mom Recovery, Baby Care,
/// and Vaccination Tracker.
class PostpartumDashboardScreen extends StatelessWidget {
  const PostpartumDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);
    final store = LocalPostpartumStore.instance;

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          l10n.postpartumDashboardTitle,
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
              final recoveryDay = store.recoveryDay;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.postpartumDashboardTitle,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          recoveryDay != null
                              ? (l10n.isTamil
                                    ? 'குணமடையும் நாள் $recoveryDay · பிரசவத்திற்குப் பிந்தைய பராமரிப்பு'
                                    : 'Recovery Day $recoveryDay · Postpartum care')
                              : (l10n.isTamil
                                    ? 'நலச் சரிபார்ப்பு, குழந்தை பராமரிப்பு மற்றும் தடுப்பூசிகளை நிர்வகிக்கவும்.'
                                    : 'Organize recovery check-ins, baby care logs, and vaccinations.'),
                          style: TextStyle(
                            fontSize: 13.5,
                            color: palette.subtitleColor,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _PostpartumSectionCard(
                          palette: palette,
                          icon: Icons.favorite_outline_rounded,
                          title: l10n.momRecoveryTitle,
                          subtitle: l10n.isTamil
                              ? '${store.checkIns.length} சரிபார்ப்புகள் · ${store.journalEntries.length} குறிப்புகள்'
                              : '${store.checkIns.length} check-ins · ${store.journalEntries.length} journal entries',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const MomRecoveryScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _PostpartumSectionCard(
                          palette: palette,
                          icon: Icons.child_friendly_outlined,
                          title: l10n.babyCareTitle,
                          subtitle: l10n.isTamil
                              ? '${store.babyCareRecords.length} பராமரிப்புப் பதிவுகள்'
                              : '${store.babyCareRecords.length} care records logged',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const BabyCareScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _PostpartumSectionCard(
                          palette: palette,
                          icon: Icons.vaccines_outlined,
                          title: l10n.vaccinationTrackerTitle,
                          subtitle: l10n.isTamil
                              ? '${store.vaccinations.length} தடுப்பூசிப் பதிவுகள்'
                              : '${store.vaccinations.length} vaccination entries',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const VaccinationTrackerScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _AiPostpartumSummaryCard(
                          palette: palette,
                          store: store,
                          recoveryDay: recoveryDay,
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

class _AiPostpartumSummaryCard extends StatefulWidget {
  const _AiPostpartumSummaryCard({
    required this.palette,
    required this.store,
    required this.recoveryDay,
  });

  final MomDashboardPalette palette;
  final LocalPostpartumStore store;
  final int? recoveryDay;

  @override
  State<_AiPostpartumSummaryCard> createState() =>
      _AiPostpartumSummaryCardState();
}

class _AiPostpartumSummaryCardState extends State<_AiPostpartumSummaryCard> {
  bool _loading = false;
  String? _summary;
  String? _disclaimer;
  String? _error;

  Future<void> _generate() async {
    final isTamil = AppLocalizations.of(context).isTamil;
    final store = widget.store;
    final feedingCount = store.babyCareRecords
        .where((r) => r.type == BabyCareType.feeding)
        .length;
    final sleepCount = store.babyCareRecords
        .where((r) => r.type == BabyCareType.sleep)
        .length;
    final diaperCount = store.babyCareRecords
        .where((r) => r.type == BabyCareType.diaper)
        .length;
    final completedVaccines = store.vaccinations
        .where((v) => v.status == VaccinationStatus.completed)
        .length;
    final notes = <String>[
      ...store.checkIns
          .take(5)
          .map((c) => c.notes)
          .where((n) => n.trim().isNotEmpty),
      ...store.babyCareRecords
          .take(5)
          .map((b) => '${b.type.name}: ${b.details}'.trim())
          .where((n) => n.isNotEmpty),
    ];

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await AiChatApiClient().generatePostpartumSummary(
        language: isTamil ? 'ta' : 'en',
        recoveryDay: widget.recoveryDay,
        checkinsCount: store.checkIns.length,
        feedingLogsCount: feedingCount,
        sleepLogsCount: sleepCount,
        diaperLogsCount: diaperCount,
        completedVaccinesCount: completedVaccines,
        recentNotes: notes,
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
            ? 'சுருக்கத்தை உருவாக்க முடியவில்லை. மீண்டும் முயற்சிக்கவும்.'
            : 'Unable to generate summary right now.';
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
                  isTamil ? 'AI மருத்துவர் சந்திப்பு சுருக்கம்' : 'AI Pediatrician & Recovery Summary',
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
                label: Text(isTamil ? 'உருவாக்கு' : 'Summary'),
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
            const SizedBox(height: 12),
            MomAiResponseView(
              content: _summary!,
              disclaimer: _disclaimer,
              textColor: palette.titleColor,
              subtitleColor: palette.subtitleColor,
              accentColor: palette.accentColor,
              baseFontSize: 13.5,
            ),
          ],
        ],
      ),
    );
  }
}

class _PostpartumSectionCard extends StatelessWidget {
  const _PostpartumSectionCard({
    required this.palette,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final MomDashboardPalette palette;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MomGlassCard(
      palette: palette,
      borderRadius: 22,
      padding: const EdgeInsets.all(18),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: palette.badgeFill,
            ),
            child: Icon(icon, color: palette.accentColor, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: palette.subtitleColor,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: palette.subtitleColor),
        ],
      ),
    );
  }
}
