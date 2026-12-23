import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'mom_dashboard_palette.dart';

/// Reusable Liquid Glass card with blur, specular highlight, translucent border,
/// soft shadow, and optional tap micro-interaction.
class MomGlassCard extends StatefulWidget {
  const MomGlassCard({
    super.key,
    required this.palette,
    required this.child,
    this.borderRadius = 24,
    this.padding = const EdgeInsets.all(18),
    this.expand = false,
    this.onTap,
  });

  final MomDashboardPalette palette;
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final bool expand;
  final VoidCallback? onTap;

  @override
  State<MomGlassCard> createState() => _MomGlassCardState();
}

class _MomGlassCardState extends State<MomGlassCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final interactive = widget.onTap != null;
    final scale = (interactive && _isPressed) ? 0.975 : 1.0;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final glassContent = Container(
      width: widget.expand ? double.infinity : null,
      height: widget.expand ? double.infinity : null,
      padding: widget.padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  Colors.black.withValues(alpha: 0.30),
                  Colors.black.withValues(alpha: 0.16),
                  Colors.black.withValues(alpha: 0.22),
                ]
              : [
                  Colors.white.withValues(alpha: 0.20),
                  Colors.white.withValues(alpha: 0.08),
                  Colors.white.withValues(alpha: 0.14),
                ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.18 : 0.58),
          width: 0.9,
        ),
      ),
      child: widget.child,
    );

    final cardContent = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        boxShadow: [
          BoxShadow(
            color: widget.palette.glassShadow.withValues(
              alpha: isDark ? 0.28 : 0.10,
            ),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: interactive
                ? Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(widget.borderRadius),
                      onTap: widget.onTap,
                      onHighlightChanged: (pressed) {
                        setState(() {
                          _isPressed = pressed;
                        });
                      },
                      splashColor:
                          widget.palette.accentColor.withValues(alpha: 0.12),
                      highlightColor:
                          widget.palette.accentColor.withValues(alpha: 0.06),
                      child: glassContent,
                    ),
                  )
                : glassContent,
          ),
        ),
      ),
    );

    if (!interactive) return cardContent;

    final scaledCard = AnimatedScale(
      scale: scale,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: cardContent,
    );

    if (!widget.expand) return scaledCard;
    return SizedBox.expand(child: scaledCard);
  }
}
