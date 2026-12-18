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
                _calendar(lmp).isAfter(_calendar(edd))))) {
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
      trimesterLabel: trimesterLabel,
      babySizeComparison: _babySizeForWeek(currentWeek),
    );
  }

  static String _babySizeForWeek(int week) {
    if (week <= 4) return 'About the size of a poppy seed';
    if (week <= 8) return 'About the size of a raspberry';
    // Keep the dashboard comparison aligned with the Baby Development
    // educational reference table for the same gestational week.
    if (week <= 12) return 'About the size of a plum';
    if (week <= 16) return 'About the size of an avocado';
    if (week <= 20) return 'About the size of a banana';
    if (week <= 24) return 'About the size of an ear of corn';
    if (week <= 28) return 'About the size of an eggplant';
    if (week <= 32) return 'About the size of a squash';
    if (week <= 36) return 'About the size of a papaya';
    return 'About the size of a watermelon';
  }
}
