import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/localization/app_localizations.dart';

DateTime _clampDate(DateTime value, DateTime minDate, DateTime maxDate) {
  if (value.isBefore(minDate)) return minDate;
  if (value.isAfter(maxDate)) return maxDate;
  return value;
}

CupertinoThemeData _pickerTheme(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final textColor =
      isDark ? const Color(0xFFFFE7F0) : const Color(0xFF4A2536);
  return CupertinoThemeData(
    brightness: isDark ? Brightness.dark : Brightness.light,
    primaryColor: const Color(0xFFE2477D),
    textTheme: CupertinoTextThemeData(
      dateTimePickerTextStyle: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w500,
        color: textColor,
      ),
    ),
  );
}

/// Modal iOS-style Cupertino wheel date picker with Cancel / Done header.
Future<DateTime?> showIosCupertinoDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime minimumDate,
  required DateTime maximumDate,
  Color? surfaceColor,
  Color? accentColor,
  Color? textSecondaryColor,
  Color? borderColor,
}) async {
  final l10n = AppLocalizations.of(context);
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final effectiveSurface =
      surfaceColor ?? (isDark ? const Color(0xFF1F1620) : Colors.white);
  final effectiveAccent = accentColor ?? const Color(0xFFE2477D);
  final effectiveSecondary = textSecondaryColor ??
      (isDark ? const Color(0xFFD5A9BC) : const Color(0xFF8C5E73));
  final effectiveBorder =
      borderColor ?? const Color(0xFFE2477D).withValues(alpha: 0.16);
  var tempDate = _clampDate(initialDate, minimumDate, maximumDate);
  DateTime? pickedResult;

  await showCupertinoModalPopup<void>(
    context: context,
    builder: (modalContext) {
      return Container(
        height: 300,
        decoration: BoxDecoration(
          color: effectiveSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CupertinoButton(
                      onPressed: () => Navigator.of(modalContext).pop(),
                      child: Text(
                        l10n.isTamil ? 'ரத்து' : 'Cancel',
                        style: TextStyle(color: effectiveSecondary),
                      ),
                    ),
                    CupertinoButton(
                      onPressed: () {
                        pickedResult = DateTime(
                          tempDate.year,
                          tempDate.month,
                          tempDate.day,
                        );
                        Navigator.of(modalContext).pop();
                      },
                      child: Text(
                        l10n.isTamil ? 'முடிந்தது' : 'Done',
                        style: TextStyle(
                          color: effectiveAccent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(color: effectiveBorder, height: 1),
              Expanded(
                child: CupertinoTheme(
                  data: _pickerTheme(modalContext),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.date,
                    initialDateTime: tempDate,
                    minimumDate: minimumDate,
                    maximumDate: maximumDate,
                    onDateTimeChanged: (picked) => tempDate = picked,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  return pickedResult;
}

/// Modal iOS-style Cupertino wheel time picker with Cancel / Done header.
Future<TimeOfDay?> showIosCupertinoTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  Color? surfaceColor,
  Color? accentColor,
  Color? textSecondaryColor,
  Color? borderColor,
}) async {
  final l10n = AppLocalizations.of(context);
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final effectiveSurface =
      surfaceColor ?? (isDark ? const Color(0xFF1F1620) : Colors.white);
  final effectiveAccent = accentColor ?? const Color(0xFFE2477D);
  final effectiveSecondary = textSecondaryColor ??
      (isDark ? const Color(0xFFD5A9BC) : const Color(0xFF8C5E73));
  final effectiveBorder =
      borderColor ?? const Color(0xFFE2477D).withValues(alpha: 0.16);
  final now = DateTime.now();
  var tempTime = DateTime(
    now.year,
    now.month,
    now.day,
    initialTime.hour,
    initialTime.minute,
  );
  TimeOfDay? pickedResult;

  await showCupertinoModalPopup<void>(
    context: context,
    builder: (modalContext) {
      return Container(
        height: 280,
        decoration: BoxDecoration(
          color: effectiveSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CupertinoButton(
                      onPressed: () => Navigator.of(modalContext).pop(),
                      child: Text(
                        l10n.isTamil ? 'ரத்து' : 'Cancel',
                        style: TextStyle(color: effectiveSecondary),
                      ),
                    ),
                    CupertinoButton(
                      onPressed: () {
                        pickedResult = TimeOfDay(
                          hour: tempTime.hour,
                          minute: tempTime.minute,
                        );
                        Navigator.of(modalContext).pop();
                      },
                      child: Text(
                        l10n.isTamil ? 'முடிந்தது' : 'Done',
                        style: TextStyle(
                          color: effectiveAccent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(color: effectiveBorder, height: 1),
              Expanded(
                child: CupertinoTheme(
                  data: _pickerTheme(modalContext),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    initialDateTime: tempTime,
                    onDateTimeChanged: (picked) => tempTime = picked,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  return pickedResult;
}

/// Compact inline iOS-style date wheel (e.g. Health Tracker / Mood Tracker).
class IosInlineDatePicker extends StatelessWidget {
  const IosInlineDatePicker({
    super.key,
    required this.selectedDate,
    required this.minimumDate,
    required this.maximumDate,
    required this.onChanged,
    this.height = 120,
  });

  final DateTime selectedDate;
  final DateTime minimumDate;
  final DateTime maximumDate;
  final ValueChanged<DateTime> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final safeInitial = _clampDate(selectedDate, minimumDate, maximumDate);
    return SizedBox(
      height: height,
      child: CupertinoTheme(
        data: _pickerTheme(context),
        child: CupertinoDatePicker(
          mode: CupertinoDatePickerMode.date,
          initialDateTime: safeInitial,
          minimumDate: minimumDate,
          maximumDate: maximumDate,
          onDateTimeChanged: onChanged,
        ),
      ),
    );
  }
}

/// Compact inline iOS-style date & time wheel (used in Reminders).
/// Uses a scaled 320px inner box so `Mon, Dec 14 · 06:25 PM` never clips
/// inside narrow AlertDialogs or small phones.
class IosInlineDateTimePicker extends StatelessWidget {
  const IosInlineDateTimePicker({
    super.key,
    required this.scheduledAt,
    required this.onChanged,
    this.minimumDate,
    this.maximumDate,
    this.height = 150,
  });

  final DateTime scheduledAt;
  final ValueChanged<DateTime> onChanged;
  final DateTime? minimumDate;
  final DateTime? maximumDate;
  final double height;

  @override
  Widget build(BuildContext context) {
    var safeInitial = scheduledAt;
    if (minimumDate != null && safeInitial.isBefore(minimumDate!)) {
      safeInitial = minimumDate!;
    }
    if (maximumDate != null && safeInitial.isAfter(maximumDate!)) {
      safeInitial = maximumDate!;
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 340,
          height: height + 10,
          child: CupertinoTheme(
            data: _pickerTheme(context),
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.dateAndTime,
              initialDateTime: safeInitial,
              minimumDate: minimumDate,
              maximumDate: maximumDate,
              onDateTimeChanged: onChanged,
            ),
          ),
        ),
      ),
    );
  }
}
