import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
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
                              ? 'Recovery Day $recoveryDay · Session-local postpartum care'
                              : 'Organize recovery check-ins, baby care logs, and vaccinations.',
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
                          subtitle:
                              '${store.checkIns.length} check-ins · ${store.journalEntries.length} journal entries',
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
                          subtitle:
                              '${store.babyCareRecords.length} care records logged',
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
                          subtitle:
                              '${store.vaccinations.length} vaccination entries',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const VaccinationTrackerScreen(),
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
