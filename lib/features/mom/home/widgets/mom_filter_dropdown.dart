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
    final borderColor =
        palette.accentColor.withValues(alpha: isDark ? 0.30 : 0.24);
    final menuBg = isDark
        ? palette.scaffoldBackground
        : Color.lerp(Colors.white, palette.scaffoldBackground, 0.35)!;

    final offset = box.localToGlobal(Offset.zero, ancestor: overlay);
    final fieldRect = offset & box.size;
    final overlaySize = overlay.size;
    final gap = 6.0;

    setState(() => _isOpen = true);
    final selected = await showMenu<T>(
      context: context,
      color: menuBg,
      surfaceTintColor: Colors.transparent,
      elevation: isDark ? 8 : 6,
      shadowColor: palette.accentColor.withValues(alpha: isDark ? 0.32 : 0.16),
      clipBehavior: Clip.antiAlias,
      menuPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: borderColor),
      ),
      constraints: BoxConstraints(
        minWidth: fieldWidth,
        maxWidth: fieldWidth,
      ),
      position: RelativeRect.fromLTRB(
        fieldRect.left,
        fieldRect.bottom + gap,
        overlaySize.width - fieldRect.right,
        0,
      ),
      items: widget.options.map((opt) {
        final isSelected = opt.value == widget.value;
        return PopupMenuItem<T>(
          value: opt.value,
          height: 44,
          padding: EdgeInsets.zero,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected
                  ? palette.accentColor.withValues(alpha: isDark ? 0.22 : 0.11)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    opt.label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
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
        return Material(
          color: Colors.transparent,
          child: InkWell(
            key: _fieldKey,
            borderRadius: BorderRadius.circular(16),
            onTap: () => _openMenu(fieldWidth),
            child: InputDecorator(
              isFocused: _isOpen,
              decoration: InputDecoration(
                labelText: widget.label,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.subtitleColor,
                ),
                floatingLabelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _isOpen ? palette.accentColor : palette.subtitleColor,
                ),
                filled: true,
                fillColor: fillColor,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: palette.accentColor, width: 1.5),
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
        );
      },
    );
  }
}
