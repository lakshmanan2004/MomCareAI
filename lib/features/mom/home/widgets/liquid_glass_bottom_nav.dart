import 'dart:ui';

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Destination descriptor for [LiquidGlassBottomNavBar].
class LiquidGlassNavItem {
  const LiquidGlassNavItem({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;
}

/// Reusable floating iOS-inspired Liquid Glass bottom navigation bar.
///
/// Features a translucent glass capsule with backdrop blur, specular
/// reflections, and a colorless translucent glass active pill that supports
/// both tap selection and horizontal drag gestures with spring physics.
///
/// Pass [activeColor] to customize the active icon/label tint (defaults to
/// Mom Portal soft pink; Dad Portal can pass soft blue `#5794D6`).
class LiquidGlassBottomNavBar extends StatefulWidget {
  const LiquidGlassBottomNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.externalPageProgress,
    this.activeColor,
  }) : assert(items.length >= 2);

  final List<LiquidGlassNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  /// Optional continuous page position (e.g., from a synchronized PageView).
  final double? externalPageProgress;

  /// Optional tint for the active icon and label (the glass pill itself
  /// always remains transparent/colorless).
  final Color? activeColor;

  @override
  State<LiquidGlassBottomNavBar> createState() =>
      _LiquidGlassBottomNavBarState();
}

class _LiquidGlassBottomNavBarState extends State<LiquidGlassBottomNavBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pillController;
  bool _isDragging = false;
  double _barWidth = 0;

  static const double _horizontalInset = 6.0;
  static const double _borderWidth = 1.15;

  static const SpringDescription _spring = SpringDescription(
    mass: 1.0,
    stiffness: 360.0,
    damping: 28.0,
  );

  @override
  void initState() {
    super.initState();
    _pillController = AnimationController.unbounded(
      vsync: this,
      value: widget.selectedIndex.toDouble(),
    );
  }

  @override
  void didUpdateWidget(covariant LiquidGlassBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!_isDragging) {
      if (widget.externalPageProgress != null &&
          widget.externalPageProgress != oldWidget.externalPageProgress &&
          !_pillController.isAnimating) {
        _pillController.value = widget.externalPageProgress!
            .clamp(0.0, (widget.items.length - 1).toDouble());
      } else if (widget.selectedIndex != oldWidget.selectedIndex) {
        _animatePillTo(widget.selectedIndex.toDouble());
      }
    }
  }

  @override
  void dispose() {
    _pillController.dispose();
    super.dispose();
  }

  void _animatePillTo(double target, {double velocity = 0.0}) {
    final simulation = SpringSimulation(
      _spring,
      _pillController.value,
      target.clamp(0.0, (widget.items.length - 1).toDouble()),
      velocity,
    );
    _pillController.animateWith(simulation);
  }

  double get _maxIndex => (widget.items.length - 1).toDouble();

  double get _slotWidth {
    final inner =
        (_barWidth - (_horizontalInset * 2) - (_borderWidth * 2)).clamp(
      0.0,
      double.infinity,
    );
    return inner / widget.items.length;
  }

  void _handleDragStart(DragStartDetails details) {
    _pillController.stop();
    setState(() {
      _isDragging = true;
    });
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final slot = _slotWidth;
    if (slot <= 0) return;

    final deltaIndex = details.delta.dx / slot;
    _pillController.value =
        (_pillController.value + deltaIndex).clamp(0.0, _maxIndex);
  }

  void _handleDragEnd(DragEndDetails details) {
    final velocityPx = details.primaryVelocity ?? 0.0;
    final slot = _slotWidth > 0 ? _slotWidth : 60.0;
    final velocityInTabs = velocityPx / slot;

    int targetIndex;
    if (velocityInTabs.abs() > 1.2) {
      targetIndex = velocityInTabs > 0
          ? _pillController.value.ceil()
          : _pillController.value.floor();
    } else {
      targetIndex = _pillController.value.round();
    }
    targetIndex = targetIndex.clamp(0, widget.items.length - 1);

    setState(() {
      _isDragging = false;
    });

    _animatePillTo(targetIndex.toDouble(), velocity: velocityInTabs * 0.25);

    if (targetIndex != widget.selectedIndex) {
      widget.onDestinationSelected(targetIndex);
    }
  }

  void _handleDragCancel() {
    setState(() {
      _isDragging = false;
    });
    _animatePillTo(widget.selectedIndex.toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Outer floating glass capsule styling.
    final barFill = isDark
        ? const Color(0xFF11131C).withValues(alpha: 0.62)
        : Colors.white.withValues(alpha: 0.52);
    final barTopReflection = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.40);
    final barBorder = isDark
        ? Colors.white.withValues(alpha: 0.18)
        : Colors.white.withValues(alpha: 0.86);
    final barShadow = isDark
        ? Colors.black.withValues(alpha: 0.45)
        : Colors.black.withValues(alpha: 0.10);

    // Colorless, transparent Liquid Glass active selection pill (no pink/blue fill).
    final pillTopSheen = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.white.withValues(alpha: 0.72);
    final pillBottomGlass = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.white.withValues(alpha: 0.22);
    final pillBorder = isDark
        ? Colors.white.withValues(alpha: 0.26)
        : Colors.white.withValues(alpha: 0.94);
    final pillShadow = isDark
        ? Colors.black.withValues(alpha: 0.34)
        : Colors.black.withValues(alpha: 0.07);

    final activeTint = widget.activeColor ??
        (isDark ? const Color(0xFFFF7AA8) : const Color(0xFFD95D8A));
    final inactiveTint = isDark
        ? Colors.white.withValues(alpha: 0.58)
        : const Color(0xFF2C1D24).withValues(alpha: 0.56);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: LayoutBuilder(
          builder: (context, constraints) {
            _barWidth = constraints.maxWidth;
            final slotWidth = _slotWidth;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: _handleDragStart,
              onHorizontalDragUpdate: _handleDragUpdate,
              onHorizontalDragEnd: _handleDragEnd,
              onHorizontalDragCancel: _handleDragCancel,
              child: Container(
                height: 66,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: barShadow,
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                    child: Stack(
                      children: [
                        // Outer glass capsule fill & top reflection.
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: barFill,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: barBorder,
                                width: _borderWidth,
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.center,
                                  colors: [
                                    barTopReflection,
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Inner padded pill track & destination items.
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: _horizontalInset,
                            vertical: 6,
                          ),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              // Colorless Liquid Glass active capsule pill.
                              AnimatedBuilder(
                                animation: _pillController,
                                builder: (context, child) {
                                  final clamped = _pillController.value
                                      .clamp(0.0, _maxIndex);
                                  final leftOffset = clamped * slotWidth;

                                  return Positioned(
                                    left: leftOffset,
                                    top: 0,
                                    bottom: 0,
                                    width: slotWidth,
                                    child: AnimatedScale(
                                      scale: _isDragging ? 1.05 : 1.0,
                                      duration:
                                          const Duration(milliseconds: 140),
                                      curve: Curves.easeOutCubic,
                                      child: child,
                                    ),
                                  );
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [pillTopSheen, pillBottomGlass],
                                    ),
                                    border: Border.all(
                                      color: pillBorder,
                                      width: 1.15,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: pillShadow,
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              // Destination items.
                              Row(
                                children: List.generate(widget.items.length,
                                    (index) {
                                  final item = widget.items[index];
                                  return Expanded(
                                    child: AnimatedBuilder(
                                      animation: _pillController,
                                      builder: (context, _) {
                                        final distance =
                                            (_pillController.value - index)
                                                .abs();
                                        final proximity =
                                            (1.0 - distance).clamp(0.0, 1.0);
                                        final isSelected =
                                            index == widget.selectedIndex;
                                        final color = Color.lerp(
                                          inactiveTint,
                                          activeTint,
                                          proximity,
                                        )!;
                                        final scale = 0.96 + (0.12 * proximity);

                                        return Semantics(
                                          button: true,
                                          selected: isSelected,
                                          label: item.label,
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTap: () {
                                              if (index !=
                                                  widget.selectedIndex) {
                                                HapticFeedback.selectionClick();
                                                _animatePillTo(
                                                    index.toDouble());
                                                widget.onDestinationSelected(
                                                    index);
                                              } else {
                                                _animatePillTo(
                                                    index.toDouble());
                                              }
                                            },
                                            child: Opacity(
                                              opacity:
                                                  0.78 + (0.22 * proximity),
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Transform.scale(
                                                    scale: scale,
                                                    child: Icon(
                                                      item.icon,
                                                      size: 21,
                                                      color: color,
                                                    ),
                                                  ),
                                                  AnimatedSize(
                                                    duration: const Duration(
                                                      milliseconds: 340,
                                                    ),
                                                    curve:
                                                        Curves.easeInOutCubic,
                                                    child: isSelected
                                                        ? Padding(
                                                            padding:
                                                                const EdgeInsets
                                                                    .only(
                                                              top: 2,
                                                            ),
                                                            child: Text(
                                                              item.label,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: TextStyle(
                                                                fontSize: 10.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: color,
                                                              ),
                                                            ),
                                                          )
                                                        : const SizedBox
                                                            .shrink(),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  );
                                }),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
