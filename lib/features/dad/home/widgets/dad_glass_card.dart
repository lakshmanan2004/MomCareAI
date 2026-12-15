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

    final glassContainer = Container(
      padding: widget.padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        color: widget.palette.glassFill,
        border: Border.all(
          color: widget.palette.glassBorder,
          width: 1.2,
        ),
      ),
      child: widget.child,
    );

    final cardContent = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        boxShadow: [
          BoxShadow(
            color: widget.palette.glassShadow,
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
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
