import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../dad_dashboard_palette.dart';

/// Reusable single-color Liquid Glass card for the Dad Portal.
class DadGlassCard extends StatefulWidget {
  const DadGlassCard({
    super.key,
    required this.palette,
    required this.child,
    this.borderRadius = 24,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
  });

  final DadDashboardPalette palette;
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  State<DadGlassCard> createState() => _DadGlassCardState();
}

class _DadGlassCardState extends State<DadGlassCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final interactive = widget.onTap != null;
    final scale = (interactive && _isPressed) ? 0.975 : 1.0;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final glassContainer = Container(
      padding: widget.padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  Colors.white.withValues(alpha: 0.08),
                  Colors.white.withValues(alpha: 0.03),
                  Colors.white.withValues(alpha: 0.05),
                ]
              : [
                  Colors.white.withValues(alpha: 0.42),
                  Colors.white.withValues(alpha: 0.24),
                  Colors.white.withValues(alpha: 0.32),
                ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.20 : 0.78),
          width: 1.15,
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
              alpha: isDark ? 0.32 : 0.14,
            ),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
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
                      child: glassContainer,
                    ),
                  )
                : glassContainer,
          ),
        ),
      ),
    );

    if (!interactive) return cardContent;

    return AnimatedScale(
      scale: scale,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: cardContent,
    );
  }
}
