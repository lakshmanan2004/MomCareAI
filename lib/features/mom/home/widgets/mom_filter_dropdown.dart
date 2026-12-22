import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../mom_dashboard_palette.dart';

class MomFilterOption<T> {
  const MomFilterOption({
    required this.value,
    required this.label,
  });

  final T value;
  final String label;
}

/// Reusable rounded select dropdown styled for Mom Portal filter bars.
class MomFilterDropdown<T> extends StatefulWidget {
  const MomFilterDropdown({
    super.key,
    required this.palette,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final MomDashboardPalette palette;
  final String label;
  final T value;
  final List<MomFilterOption<T>> options;
  final ValueChanged<T> onChanged;

  @override
  State<MomFilterDropdown<T>> createState() => _MomFilterDropdownState<T>();
}

class _MomFilterDropdownState<T> extends State<MomFilterDropdown<T>> {
  final GlobalKey _fieldKey = GlobalKey();
  bool _isOpen = false;

  Future<void> _openMenu(double fieldWidth) async {
    final fieldContext = _fieldKey.currentContext;
    if (fieldContext == null) return;

    final box = fieldContext.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = widget.palette;

    final offset = box.localToGlobal(Offset.zero, ancestor: overlay);
    final fieldRect = offset & box.size;
    final overlaySize = overlay.size;
    final gap = 6.0;

    setState(() => _isOpen = true);
    final selected = await showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 170),
      pageBuilder: (dialogContext, _, _) {
        final top = fieldRect.bottom + gap;
        final availableHeight = (overlaySize.height - top - 16).clamp(120.0, 360.0);
        final topTint = isDark
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: 0.56);
        final bottomTint = isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.white.withValues(alpha: 0.34);
        final rimColor = isDark
            ? Colors.white.withValues(alpha: 0.28)
            : Colors.white.withValues(alpha: 0.85);

        return Stack(
          children: [
            Positioned(
              left: fieldRect.left,
              top: top,
              width: fieldWidth,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: availableHeight),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: isDark
                            ? Colors.black.withValues(alpha: 0.42)
                            : palette.accentColor.withValues(alpha: 0.14),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [topTint, bottomTint],
                          ),
                          border: Border.all(color: rimColor, width: 1.2),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: ListView(
                            shrinkWrap: true,
                            padding: const EdgeInsets.all(6),
                            children: widget.options.map((opt) {
                              final isSelected = opt.value == widget.value;
                              return InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () =>
                                    Navigator.of(dialogContext).pop(opt.value),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? palette.accentColor.withValues(
                                            alpha: isDark ? 0.24 : 0.12,
                                          )
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          opt.label,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: isSelected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: isSelected
                                                ? palette.accentColor
                                                : palette.titleColor,
                                          ),
                                        ),
                                      ),
                                      if (isSelected)
                                        Icon(
                                          Icons.check_rounded,
                                          size: 18,
                                          color: palette.accentColor,
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
      transitionBuilder: (_, animation, _, child) {
        final curved =
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            alignment: Alignment.topCenter,
            child: child,
          ),
        );
      },
    );
    if (!mounted) return;
    setState(() => _isOpen = false);

    if (selected != null && selected != widget.value) {
      widget.onChanged(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = widget.palette;
    final fillColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.78);
    final borderColor =
        palette.accentColor.withValues(alpha: isDark ? 0.28 : 0.22);

    String currentLabel = '';
    for (final opt in widget.options) {
      if (opt.value == widget.value) {
        currentLabel = opt.label;
        break;
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final fieldWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 260.0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.label.trim().isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 6),
                child: Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w600,
                    color: _isOpen ? palette.accentColor : palette.subtitleColor,
                  ),
                ),
              ),
            ],
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: _fieldKey,
                borderRadius: BorderRadius.circular(16),
                onTap: () => _openMenu(fieldWidth),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: fillColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _isOpen ? palette.accentColor : borderColor,
                      width: _isOpen ? 1.5 : 1.1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          currentLabel,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: palette.titleColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: _isOpen ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 180),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: palette.accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
