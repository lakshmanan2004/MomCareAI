import 'baby_development_reference.dart';

class CalculatedPregnancyStats {
  const CalculatedPregnancyStats({
    required this.lastMenstrualPeriod,
    required this.expectedDueDate,
    required this.gestationalDays,
    required this.currentWeek,
    required this.dayInWeek,
    required this.daysRemaining,
    required this.trimesterLabel,
    required this.babySizeComparison,
    this.daysPastDue = 0,
  });

  final DateTime? lastMenstrualPeriod;
  final DateTime expectedDueDate;
  final int gestationalDays;
  double get progress => (gestationalDays / 280).clamp(0.0, 1.0);
  final int currentWeek;
  final int dayInWeek;
  final int daysRemaining;
  final String trimesterLabel;
  final String babySizeComparison;
  final int daysPastDue;
}

/// Timezone-safe gestational calculations derived from persisted pregnancy dates.
class PregnancyCalculations {
  PregnancyCalculations._();

  // Treat picker and ISO date components as civil dates, never instants.
  static DateTime shift(DateTime value, int days) =>
      DateTime(value.year, value.month, value.day + days);

  static DateTime _calendar(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  static CalculatedPregnancyStats calculate({
    DateTime? lastMenstrualPeriod,
    DateTime? expectedDueDate,
    DateTime? referenceDate,
  }) {
    if (lastMenstrualPeriod == null && expectedDueDate == null) {
      throw ArgumentError('Please choose a date.');
    }
    final edd = expectedDueDate ?? shift(lastMenstrualPeriod!, 280);
    final lmp = lastMenstrualPeriod;
    final today = _calendar(referenceDate ?? DateTime.now());
    final rawRemaining = _calendar(edd).difference(today).inDays;
    if (rawRemaining > 280 ||
        (lmp != null &&
            (_calendar(lmp).isAfter(today) ||
                !_calendar(edd).isAfter(_calendar(lmp))))) {
      throw ArgumentError('Please check your dates.');
    }
    final gestationalDays = 280 - rawRemaining;
    final currentWeek = gestationalDays ~/ 7;
    final dayInWeek = gestationalDays % 7;

    final daysRemaining = rawRemaining < 0 ? 0 : rawRemaining;

    final String trimesterLabel;
    if (currentWeek < 14) {
      trimesterLabel = '1st Trimester';
    } else if (currentWeek < 28) {
      trimesterLabel = '2nd Trimester';
    } else {
      trimesterLabel = '3rd Trimester';
    }

    return CalculatedPregnancyStats(
      lastMenstrualPeriod: lmp,
      expectedDueDate: edd,
      gestationalDays: gestationalDays,
      currentWeek: currentWeek,
      dayInWeek: dayInWeek,
      daysRemaining: daysRemaining,
      daysPastDue: rawRemaining < 0 ? -rawRemaining : 0,
      trimesterLabel: trimesterLabel,
      babySizeComparison: _babySizeForWeek(currentWeek),
    );
  }

  static String _babySizeForWeek(int week) =>
      BabyDevelopmentReference.dashboardSizeComparison(week);
}
