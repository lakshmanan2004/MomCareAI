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
class MomFilterDropdown<T> extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fillColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.78);
    final borderColor = palette.accentColor.withValues(alpha: isDark ? 0.28 : 0.22);

    return DropdownButtonFormField<T>(
      initialValue: value,
      isExpanded: true,
      dropdownColor: palette.scaffoldBackground,
      icon: Icon(
        Icons.keyboard_arrow_down_rounded,
        color: palette.accentColor,
      ),
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: palette.titleColor,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: palette.subtitleColor,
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
      items: options
          .map(
            (opt) => DropdownMenuItem<T>(
              value: opt.value,
              child: Text(
                opt.label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: palette.titleColor,
                ),
              ),
            ),
          )
          .toList(),
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
    );
  }
}
