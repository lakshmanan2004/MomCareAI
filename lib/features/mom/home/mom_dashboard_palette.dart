import 'package:material_ui/material_ui.dart';

/// Soft-pink Liquid Glass color palette for the Mom Portal Dashboard.
class MomDashboardPalette {
  const MomDashboardPalette({
    required this.scaffoldBackground,
    required this.backgroundGradient,
    required this.topGlow,
    required this.bottomGlow,
    required this.highlightGlow,
    required this.glassFillGradient,
    required this.glassBorder,
    required this.specularHighlight,
    required this.glassShadow,
    required this.titleColor,
    required this.subtitleColor,
    required this.accentColor,
    required this.secondaryAccent,
    required this.trackColor,
    required this.badgeFill,
    required this.navBarFill,
    required this.navActivePill,
  });

  final Color scaffoldBackground;
  final List<Color> backgroundGradient;
  final Color topGlow;
  final Color bottomGlow;
  final Color highlightGlow;
  final List<Color> glassFillGradient;
  final Color glassBorder;
  final Color specularHighlight;
  final Color glassShadow;
  final Color titleColor;
  final Color subtitleColor;
  final Color accentColor;
  final Color secondaryAccent;
  final Color trackColor;
  final Color badgeFill;
  final Color navBarFill;
  final Color navActivePill;

  factory MomDashboardPalette.fromBrightness(bool isDark) {
    if (isDark) {
      return MomDashboardPalette(
        scaffoldBackground: const Color(0xFF190F15),
        backgroundGradient: const [
          Color(0xFF2B1622),
          Color(0xFF20111A),
          Color(0xFF140B10),
        ],
        topGlow: const Color(0xFFD95D8A).withValues(alpha: 0.24),
        bottomGlow: const Color(0xFF9C3E68).withValues(alpha: 0.20),
        highlightGlow: const Color(0xFFFFB6D0).withValues(alpha: 0.12),
        glassFillGradient: [
          Colors.white.withValues(alpha: 0.11),
          Colors.white.withValues(alpha: 0.11),
        ],
        glassBorder: Colors.white.withValues(alpha: 0.22),
        specularHighlight: Colors.white.withValues(alpha: 0.18),
        glassShadow: Colors.black.withValues(alpha: 0.40),
        titleColor: const Color(0xFFFFE7F0),
        subtitleColor: const Color(0xFFD5A9BC),
        accentColor: const Color(0xFFFF689D),
        secondaryAccent: const Color(0xFFFFA8C8),
        trackColor: const Color(0xFFFF689D).withValues(alpha: 0.24),
        badgeFill: const Color(0xFFFF689D).withValues(alpha: 0.22),
        navBarFill: const Color(0xFF281520).withValues(alpha: 0.84),
        navActivePill: const Color(0xFFFF689D).withValues(alpha: 0.26),
      );
    }

    return MomDashboardPalette(
      scaffoldBackground: const Color(0xFFFFF5F9),
      backgroundGradient: const [
        Color(0xFFFFDDE9),
        Color(0xFFFFEEF4),
        Color(0xFFFFFFFF),
      ],
      topGlow: const Color(0xFFFF8FB7).withValues(alpha: 0.36),
      bottomGlow: const Color(0xFFE99EC0).withValues(alpha: 0.32),
      highlightGlow: Colors.white.withValues(alpha: 0.54),
      glassFillGradient: [
        Colors.white.withValues(alpha: 0.72),
        Colors.white.withValues(alpha: 0.72),
      ],
      glassBorder: Colors.white.withValues(alpha: 0.86),
      specularHighlight: Colors.white.withValues(alpha: 0.50),
      glassShadow: const Color(0xFFB94D79).withValues(alpha: 0.12),
      titleColor: const Color(0xFF6B354E),
      subtitleColor: const Color(0xFF8C5E73),
      accentColor: const Color(0xFFE2477D),
      secondaryAccent: const Color(0xFFF47DA8),
      trackColor: const Color(0xFFE2477D).withValues(alpha: 0.18),
      badgeFill: const Color(0xFFE2477D).withValues(alpha: 0.16),
      navBarFill: Colors.white.withValues(alpha: 0.82),
      navActivePill: const Color(0xFFE2477D).withValues(alpha: 0.18),
    );
  }
}
