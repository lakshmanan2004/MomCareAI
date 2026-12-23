import 'package:material_ui/material_ui.dart';

/// Reusable iOS-style draggable sliding segmented control supporting 2+ options.
///
/// Works with both horizontal dragging (with velocity-aware snapping) and
/// tapping any segment. Automatically adapts to light & dark themes.
class IosSegmentedControl extends StatefulWidget {
  const IosSegmentedControl({
    super.key,
    required this.options,
    required this.selectedIndex,
    required this.onChanged,
    required this.accentColor,
    required this.subtitleColor,
    required this.trackColor,
    this.height = 36,
  });

  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final Color accentColor;
  final Color subtitleColor;
  final Color trackColor;
  final double height;

  @override
  State<IosSegmentedControl> createState() => _IosSegmentedControlState();
}

class _IosSegmentedControlState extends State<IosSegmentedControl> {
  double? _dragPos; // 0.0 .. (count - 1)
  int? _pendingIndex;

  int get _count => widget.options.length;
  double get _maxPos => (_count - 1).clamp(1, 99).toDouble();
  int get _effectiveIndex => _pendingIndex ?? widget.selectedIndex;
  double get _currentPos =>
      (_dragPos ?? _effectiveIndex.toDouble()).clamp(0.0, _maxPos);

  @override
  void didUpdateWidget(covariant IosSegmentedControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != oldWidget.selectedIndex &&
        widget.selectedIndex == _pendingIndex) {
      _pendingIndex = null;
    }
  }

  void _selectSmoothly(int next) {
    if (next == _effectiveIndex) return;
    setState(() => _pendingIndex = next);
    Future<void>.delayed(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      if (_pendingIndex == next) {
        widget.onChanged(next);
        setState(() => _pendingIndex = null);
      }
    });
  }

  void _updateFromLocalDx(double dx, double trackWidth) {
    if (_count <= 1) return;
    final usable = (trackWidth - 6).clamp(1.0, double.infinity);
    final segWidth = usable / _count;
    final pos = ((dx - 3 - segWidth / 2) / segWidth).clamp(0.0, _maxPos);
    setState(() => _dragPos = pos);
  }

  void _finishDrag(double velocity) {
    if (_count <= 1) return;
    int next;
    if (velocity.abs() > 260) {
      final dir = velocity > 0 ? 1 : -1;
      next = (_currentPos + dir * 0.45).round().clamp(0, _count - 1);
    } else {
      next = _currentPos.round().clamp(0, _count - 1);
    }
    setState(() => _dragPos = null);
    if (next != _effectiveIndex) {
      _selectSmoothly(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_count == 0) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDragging = _dragPos != null;
    final alignX = _count == 1 ? 0.0 : ((_currentPos / _maxPos) * 2.0) - 1.0;
    final thumbColor = isDark
        ? (Color.lerp(widget.accentColor, Colors.black, 0.22) ??
              widget.accentColor)
        : Colors.white;
    final trackFill =
        isDark ? Colors.black.withValues(alpha: 0.34) : widget.trackColor;
    final trackBorder = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : widget.accentColor.withValues(alpha: 0.14);

    return LayoutBuilder(
      builder: (context, constraints) {
        final trackWidth = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) =>
              _updateFromLocalDx(d.localPosition.dx, trackWidth),
          onHorizontalDragUpdate: (d) =>
              _updateFromLocalDx(d.localPosition.dx, trackWidth),
          onHorizontalDragEnd: (d) =>
              _finishDrag(d.velocity.pixelsPerSecond.dx),
          onHorizontalDragCancel: () => setState(() => _dragPos = null),
          child: Container(
            height: widget.height,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: trackFill,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: trackBorder),
            ),
            child: Stack(
              children: [
                AnimatedAlign(
                  alignment: Alignment(alignX, 0),
                  duration: isDragging
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: FractionallySizedBox(
                    widthFactor: 1.0 / _count,
                    heightFactor: 1.0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: thumbColor,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: widget.accentColor
                                .withValues(alpha: isDark ? 0.24 : 0.16),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Row(
                  children: List.generate(_count, (idx) {
                    final selected = _currentPos.round() == idx;
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _selectSmoothly(idx),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              widget.options[idx],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.8,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: selected
                                    ? (isDark
                                          ? Colors.white
                                          : widget.accentColor)
                                    : (isDark
                                          ? Colors.white.withValues(alpha: 0.78)
                                          : widget.subtitleColor),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
