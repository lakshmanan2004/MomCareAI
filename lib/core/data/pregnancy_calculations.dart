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

  final DateTime lastMenstrualPeriod;
  final DateTime expectedDueDate;
  final int gestationalDays;
  final int currentWeek;
  final int dayInWeek;
  final int daysRemaining;
  final String trimesterLabel;
  final String babySizeComparison;
}

/// Timezone-safe gestational calculations derived from persisted pregnancy dates.
class PregnancyCalculations {
  PregnancyCalculations._();

  static DateTime _toLocalDateOnly(DateTime dt) {
    final local = dt.isUtc ? dt.toLocal() : dt;
    return DateTime(local.year, local.month, local.day);
  }

  static CalculatedPregnancyStats calculate({
    required DateTime lastMenstrualPeriod,
    DateTime? expectedDueDate,
    DateTime? referenceDate,
  }) {
    final lmp = _toLocalDateOnly(lastMenstrualPeriod);
    final edd = _toLocalDateOnly(
      expectedDueDate ?? lmp.add(const Duration(days: 280)),
    );
    final today = _toLocalDateOnly(referenceDate ?? DateTime.now());

    final rawDays = today.difference(lmp).inDays;
    final gestationalDays = rawDays < 0 ? 0 : rawDays;
    final currentWeek = (gestationalDays ~/ 7).clamp(0, 42);
    final dayInWeek = gestationalDays % 7;

    final rawRemaining = edd.difference(today).inDays;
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
    if (week <= 12) return 'About the size of a lime';
    if (week <= 16) return 'About the size of an avocado';
    if (week <= 20) return 'About the size of a banana';
    if (week <= 24) return 'About the size of an ear of corn';
    if (week <= 28) return 'About the size of an eggplant';
    if (week <= 32) return 'About the size of a squash';
    if (week <= 36) return 'About the size of a papaya';
    return 'About the size of a watermelon';
  }
}
