import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../dad_dashboard_palette.dart';

/// Persistent, edge-to-edge iOS-inspired Liquid Glass AppBar for Dad Portal.
class DadPortalHeader extends StatelessWidget implements PreferredSizeWidget {
  const DadPortalHeader({
    super.key,
    required this.palette,
    required this.onNotificationsTap,
    required this.onProfileTap,
    required this.onThemeToggleTap,
  });

  final DadDashboardPalette palette;
  final VoidCallback onNotificationsTap;
  final VoidCallback onProfileTap;
  final VoidCallback onThemeToggleTap;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final appBarSurface = isDark
        ? Colors.black.withValues(alpha: 0.20)
        : Colors.white.withValues(alpha: 0.34);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: appBarSurface,
            border: Border(
              bottom: BorderSide(
                color: palette.glassBorder.withValues(alpha: isDark ? 0.28 : 0.55),
                width: 0.6,
              ),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: palette.badgeFill,
                          border: Border.all(
                            color: palette.glassBorder,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.family_restroom_rounded,
                          size: 16,
                          color: palette.accentColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'MomCare AI',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: palette.titleColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _CompactDadHeaderIcon(
                        palette: palette,
                        tooltip: isDark
                            ? 'Switch to Light Mode'
                            : 'Switch to Dark Mode',
                        icon: isDark
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                        onTap: onThemeToggleTap,
                      ),
                      const SizedBox(width: 6),
                      _CompactDadHeaderIcon(
                        palette: palette,
                        tooltip: 'Notifications',
                        icon: Icons.notifications_none_rounded,
                        onTap: onNotificationsTap,
                      ),
                      const SizedBox(width: 6),
                      Semantics(
                        button: true,
                        label: 'Dad Profile',
                        child: GestureDetector(
                          onTap: onProfileTap,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: palette.badgeFill,
                              border: Border.all(
                                color: palette.glassBorder,
                                width: 1.1,
                              ),
                            ),
                            child: Icon(
                              Icons.person_rounded,
                              size: 18,
                              color: palette.accentColor,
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
}

class _CompactDadHeaderIcon extends StatelessWidget {
  const _CompactDadHeaderIcon({
    required this.palette,
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final DadDashboardPalette palette;
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.trackColor,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(
              icon,
              size: 18,
              color: palette.titleColor,
            ),
          ),
        ),
      ),
    );
  }
}
