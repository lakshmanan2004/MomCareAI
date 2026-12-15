import 'package:material_ui/material_ui.dart';

/// Adaptive soft-pink Liquid Glass color palette for the Onboarding flow.
class OnboardingPalette {
  const OnboardingPalette({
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
    required this.descriptionColor,
    required this.accentColor,
    required this.secondaryAccent,
    required this.indicatorActive,
    required this.indicatorInactive,
    required this.primaryButtonGradient,
    required this.primaryButtonText,
    required this.subtleButtonFill,
    required this.subtleButtonText,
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
  final Color descriptionColor;
  final Color accentColor;
  final Color secondaryAccent;
  final Color indicatorActive;
  final Color indicatorInactive;
  final List<Color> primaryButtonGradient;
  final Color primaryButtonText;
  final Color subtleButtonFill;
  final Color subtleButtonText;

  factory OnboardingPalette.fromBrightness(bool isDark) {
    if (isDark) {
      return OnboardingPalette(
        scaffoldBackground: const Color(0xFF1A1016),
        backgroundGradient: const [
          Color(0xFF2B1622),
          Color(0xFF21121B),
          Color(0xFF140B10),
        ],
        topGlow: const Color(0xFFD95D8A).withValues(alpha: 0.24),
        bottomGlow: const Color(0xFF9C3E68).withValues(alpha: 0.22),
        highlightGlow: const Color(0xFFFFB6D0).withValues(alpha: 0.14),
        glassFillGradient: [
          Colors.white.withValues(alpha: 0.15),
          const Color(0xFFFFB6D0).withValues(alpha: 0.06),
        ],
        glassBorder: Colors.white.withValues(alpha: 0.24),
        specularHighlight: Colors.white.withValues(alpha: 0.20),
        glassShadow: Colors.black.withValues(alpha: 0.42),
        titleColor: const Color(0xFFFFE7F0),
        descriptionColor: const Color(0xFFD5A9BC),
        accentColor: const Color(0xFFFF7AA8),
        secondaryAccent: const Color(0xFFFFB6D0),
        indicatorActive: const Color(0xFFFF7AA8),
        indicatorInactive: const Color(0xFFFF7AA8).withValues(alpha: 0.24),
        primaryButtonGradient: const [
          Color(0xFFFF7AA8),
          Color(0xFFD95D8A),
        ],
        primaryButtonText: Colors.white,
        subtleButtonFill: Colors.white.withValues(alpha: 0.10),
        subtleButtonText: const Color(0xFFFFD4E5),
      );
    }

    return OnboardingPalette(
      scaffoldBackground: const Color(0xFFFFF5F9),
      backgroundGradient: const [
        Color(0xFFFFDDE9),
        Color(0xFFFAD0E1),
        Color(0xFFFFF7FA),
      ],
      topGlow: const Color(0xFFFF8FB7).withValues(alpha: 0.42),
      bottomGlow: const Color(0xFFE99EC0).withValues(alpha: 0.38),
      highlightGlow: Colors.white.withValues(alpha: 0.50),
      glassFillGradient: [
        Colors.white.withValues(alpha: 0.58),
        const Color(0xFFFFEAF2).withValues(alpha: 0.28),
      ],
      glassBorder: Colors.white.withValues(alpha: 0.82),
      specularHighlight: Colors.white.withValues(alpha: 0.48),
      glassShadow: const Color(0xFFB94D79).withValues(alpha: 0.14),
      titleColor: const Color(0xFF793D59),
      descriptionColor: const Color(0xFF95647A),
      accentColor: const Color(0xFFD95D8A),
      secondaryAccent: const Color(0xFFF08BB0),
      indicatorActive: const Color(0xFFD95D8A),
      indicatorInactive: const Color(0xFFD95D8A).withValues(alpha: 0.22),
      primaryButtonGradient: const [
        Color(0xFFE46D98),
        Color(0xFFC94B78),
      ],
      primaryButtonText: Colors.white,
      subtleButtonFill: Colors.white.withValues(alpha: 0.46),
      subtleButtonText: const Color(0xFF793D59),
    );
  }
}
