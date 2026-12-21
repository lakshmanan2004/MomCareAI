import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'onboarding_palette.dart';

/// Reusable Apple-inspired Liquid Glass container with blur, specular sheen,
/// translucent border, and soft depth shadow.
class LiquidGlassCard extends StatelessWidget {
  const LiquidGlassCard({
    super.key,
    required this.palette,
    required this.child,
    this.borderRadius = 28,
    this.padding = EdgeInsets.zero,
    this.width,
    this.height,
  });

  final OnboardingPalette palette;
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: palette.glassShadow,
            blurRadius: 32,
            spreadRadius: 1,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Stack(
            children: [
              Container(
                width: width,
                height: height,
                padding: padding,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(borderRadius),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: palette.glassFillGradient,
                  ),
                  border: Border.all(
                    color: palette.glassBorder,
                    width: 1.4,
                  ),
                ),
                child: child,
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(borderRadius),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.center,
                        colors: [
                          palette.specularHighlight,
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Page 1: Abstract Flutter-native illustration for "Your Journey, Our Care".
class YourJourneyVisual extends StatelessWidget {
  const YourJourneyVisual({
    super.key,
    required this.palette,
    required this.size,
  });

  final OnboardingPalette palette;
  final double size;

  @override
  Widget build(BuildContext context) {
    final outerRing = size * 0.88;
    final middleRing = size * 0.66;
    final coreSize = size * 0.44;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Outer soft halo ring.
          Container(
            width: outerRing,
            height: outerRing,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: palette.accentColor.withValues(alpha: 0.16),
                width: 1.5,
              ),
              gradient: RadialGradient(
                colors: [
                  palette.accentColor.withValues(alpha: 0.08),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          // Middle frosted ring.
          Container(
            width: middleRing,
            height: middleRing,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.secondaryAccent.withValues(alpha: 0.12),
              border: Border.all(
                color: palette.glassBorder.withValues(alpha: 0.55),
                width: 1.2,
              ),
            ),
          ),
          // Decorative floating glass pills.
          Positioned(
            top: size * 0.10,
            right: size * 0.14,
            child: LiquidGlassCard(
              palette: palette,
              borderRadius: 16,
              padding: const EdgeInsets.all(10),
              child: Icon(
                Icons.auto_awesome_rounded,
                size: size * 0.085,
                color: palette.accentColor,
              ),
            ),
          ),
          Positioned(
            bottom: size * 0.14,
            left: size * 0.12,
            child: LiquidGlassCard(
              palette: palette,
              borderRadius: 16,
              padding: const EdgeInsets.all(10),
              child: Icon(
                Icons.shield_moon_rounded,
                size: size * 0.085,
                color: palette.accentColor,
              ),
            ),
          ),
          // Central Liquid Glass emblem.
          LiquidGlassCard(
            palette: palette,
            width: coreSize,
            height: coreSize,
            borderRadius: coreSize * 0.32,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(coreSize * 0.32),
              child: Image.asset(
                'assets/images/momcare_logo.png',
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Center(
                  child: Icon(
                    Icons.favorite_rounded,
                    size: coreSize * 0.48,
                    color: palette.accentColor,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Page 2: UI-native glass cards for "Care for Every Little Moment".
class EveryMomentVisual extends StatelessWidget {
  const EveryMomentVisual({
    super.key,
    required this.palette,
    required this.size,
  });

  final OnboardingPalette palette;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cardWidth = size * 0.84;
    final tileSize = size * 0.25;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft backdrop glow.
          Container(
            width: size * 0.72,
            height: size * 0.72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  palette.accentColor.withValues(alpha: 0.18),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          // Main milestone glass card.
          Positioned(
            top: size * 0.14,
            child: LiquidGlassCard(
              palette: palette,
              width: cardWidth,
              borderRadius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  Container(
                    width: size * 0.16,
                    height: size * 0.16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.accentColor.withValues(alpha: 0.16),
                    ),
                    child: Icon(
                      Icons.child_friendly_rounded,
                      color: palette.accentColor,
                      size: size * 0.09,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          height: 10,
                          width: cardWidth * 0.44,
                          decoration: BoxDecoration(
                            color: palette.titleColor.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 8,
                          width: cardWidth * 0.30,
                          decoration: BoxDecoration(
                            color:
                                palette.descriptionColor.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Three floating feature glass tiles below.
          Positioned(
            bottom: size * 0.15,
            child: SizedBox(
              width: cardWidth,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _MiniFeatureTile(
                    palette: palette,
                    size: tileSize,
                    icon: Icons.calendar_month_rounded,
                  ),
                  _MiniFeatureTile(
                    palette: palette,
                    size: tileSize,
                    icon: Icons.spa_rounded,
                  ),
                  _MiniFeatureTile(
                    palette: palette,
                    size: tileSize,
                    icon: Icons.timeline_rounded,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniFeatureTile extends StatelessWidget {
  const _MiniFeatureTile({
    required this.palette,
    required this.size,
    required this.icon,
  });

  final OnboardingPalette palette;
  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return LiquidGlassCard(
      palette: palette,
      width: size,
      height: size,
      borderRadius: 20,
      child: Center(
        child: Icon(
          icon,
          size: size * 0.44,
          color: palette.accentColor,
        ),
      ),
    );
  }
}

/// Page 3: Connected care visual for "Together Through Every Step".
class TogetherVisual extends StatelessWidget {
  const TogetherVisual({
    super.key,
    required this.palette,
    required this.size,
  });

  final OnboardingPalette palette;
  final double size;

  @override
  Widget build(BuildContext context) {
    final portalSize = size * 0.36;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Connecting soft arc/ring.
          Container(
            width: size * 0.72,
            height: size * 0.42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.24),
              border: Border.all(
                color: palette.accentColor.withValues(alpha: 0.24),
                width: 1.6,
              ),
              gradient: LinearGradient(
                colors: [
                  palette.accentColor.withValues(alpha: 0.08),
                  palette.secondaryAccent.withValues(alpha: 0.08),
                ],
              ),
            ),
          ),
          // Mom Portal card (left).
          Positioned(
            left: size * 0.08,
            top: size * 0.24,
            child: LiquidGlassCard(
              palette: palette,
              width: portalSize,
              height: portalSize,
              borderRadius: 26,
              child: Center(
                child: Icon(
                  Icons.pregnant_woman_rounded,
                  size: portalSize * 0.50,
                  color: palette.accentColor,
                ),
              ),
            ),
          ),
          // Dad Portal card (right).
          Positioned(
            right: size * 0.08,
            bottom: size * 0.24,
            child: LiquidGlassCard(
              palette: palette,
              width: portalSize,
              height: portalSize,
              borderRadius: 26,
              child: Center(
                child: Icon(
                  Icons.family_restroom_rounded,
                  size: portalSize * 0.48,
                  color: palette.accentColor,
                ),
              ),
            ),
          ),
          // Central heart bridge badge.
          LiquidGlassCard(
            palette: palette,
            width: size * 0.22,
            height: size * 0.22,
            borderRadius: size * 0.11,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(size * 0.11),
              child: Image.asset(
                'assets/images/momcare_logo.png',
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Center(
                  child: Icon(
                    Icons.favorite_rounded,
                    size: size * 0.11,
                    color: palette.accentColor,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
