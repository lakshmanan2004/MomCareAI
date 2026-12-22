import 'package:material_ui/material_ui.dart';

/// Soft-blue Liquid Glass color palette for the Dad Portal.
class DadDashboardPalette {
  const DadDashboardPalette({
    required this.scaffoldBackground,
    required this.backgroundGradient,
    required this.topGlow,
    required this.bottomGlow,
    required this.highlightGlow,
    required this.glassFill,
    required this.glassBorder,
    required this.glassShadow,
    required this.titleColor,
    required this.subtitleColor,
    required this.accentColor,
    required this.secondaryAccent,
    required this.trackColor,
    required this.badgeFill,
  });

  final Color scaffoldBackground;
  final List<Color> backgroundGradient;
  final Color topGlow;
  final Color bottomGlow;
  final Color highlightGlow;
  final Color glassFill;
  final Color glassBorder;
  final Color glassShadow;
  final Color titleColor;
  final Color subtitleColor;
  final Color accentColor;
  final Color secondaryAccent;
  final Color trackColor;
  final Color badgeFill;

  factory DadDashboardPalette.fromBrightness(bool isDark) {
    if (isDark) {
      return DadDashboardPalette(
        scaffoldBackground: const Color(0xFF0E1722),
        backgroundGradient: const [
          Color(0xFF132235),
          Color(0xFF101C2B),
          Color(0xFF0A121C),
        ],
        topGlow: const Color(0xFF5794D6).withValues(alpha: 0.24),
        bottomGlow: const Color(0xFF3A6EA8).withValues(alpha: 0.20),
        highlightGlow: const Color(0xFFA7CFF9).withValues(alpha: 0.12),
        glassFill: Colors.white.withValues(alpha: 0.11),
        glassBorder: Colors.white.withValues(alpha: 0.22),
        glassShadow: Colors.black.withValues(alpha: 0.40),
        titleColor: const Color(0xFFF2F7FF),
        subtitleColor: const Color(0xFFC8DDF4),
        accentColor: const Color(0xFF8CC3FF),
        secondaryAccent: const Color(0xFFB5D8FF),
        trackColor: const Color(0xFF7AB3F0).withValues(alpha: 0.20),
        badgeFill: const Color(0xFF7AB3F0).withValues(alpha: 0.16),
      );
    }

    return DadDashboardPalette(
      scaffoldBackground: const Color(0xFFF3F8FE),
      backgroundGradient: const [
        Color(0xFFCDE2FA),
        Color(0xFFE4F0FE),
        Color(0xFFD3E6FA),
      ],
      topGlow: const Color(0xFF7AB3F0).withValues(alpha: 0.34),
      bottomGlow: const Color(0xFF9AC5F4).withValues(alpha: 0.30),
      highlightGlow: Colors.white.withValues(alpha: 0.56),
      glassFill: Colors.white.withValues(alpha: 0.72),
      glassBorder: Colors.white.withValues(alpha: 0.88),
      glassShadow: const Color(0xFF3A6EA8).withValues(alpha: 0.12),
      titleColor: const Color(0xFF102338),
      subtitleColor: const Color(0xFF324E6E),
      accentColor: const Color(0xFF2B6CB0),
      secondaryAccent: const Color(0xFF5794D6),
      trackColor: const Color(0xFF5794D6).withValues(alpha: 0.15),
      badgeFill: const Color(0xFF5794D6).withValues(alpha: 0.12),
    );
  }
}
