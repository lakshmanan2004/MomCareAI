/// Measurement convention used for fetal length estimates.
///
/// Crown-rump length (CRL) and crown-heel length (CHL) measure different
/// anatomical spans and MUST NOT be compared directly as a single curve.
enum FetalLengthMethod {
  /// Top of head to rump (typically used through early 2nd trimester).
  crownRumpLength('CRL'),

  /// Top of head to heel (typically used from mid-pregnancy onward).
  crownHeelLength('CHL');

  const FetalLengthMethod(this.shortLabel);
  final String shortLabel;
}

/// Verified-placeholder weekly fetal measurement entry.
///
/// Note: Values are existing educational milestone estimates retained pending
/// formal clinician sign-off. No extrapolated or fabricated values are produced
/// for non-milestone weeks.
class FetalMilestoneMeasurement {
  const FetalMilestoneMeasurement({
    required this.week,
    required this.lengthCm,
    required this.lengthMethod,
    required this.weightGrams,
  });

  final int week;
  final double lengthCm;
  final FetalLengthMethod lengthMethod;
  final int weightGrams;

  String get formattedLength =>
      '~${_formatNumber(lengthCm)} cm ${lengthMethod.shortLabel} (est.)';

  String get formattedWeight {
    if (weightGrams >= 1000) {
      return '~${(weightGrams / 1000).toStringAsFixed(1)} kg (est.)';
    }
    return '~$weightGrams g (est.)';
  }

  static String _formatNumber(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toString();
}

/// Single source of truth for weekly baby size comparisons and milestone
/// educational estimates across Mom Dashboard, Dad Dashboard, Mom Baby
/// Development, and Dad Baby Development.
class BabyDevelopmentReference {
  BabyDevelopmentReference._();

  static const int minWeek = 1;
  static const int maxWeek = 40;
  static const String unavailableLabel = 'Not available';

  /// Returns a safe week in [minWeek, maxWeek], or throws [ArgumentError]
  /// if [strict] is true and [week] is outside the supported range.
  static int normalizeWeek(int week, {bool strict = false}) {
    if (strict && (week < minWeek || week > maxWeek)) {
      throw ArgumentError.value(
        week,
        'week',
        'Supported pregnancy weeks are $minWeek–$maxWeek.',
      );
    }
    return week.clamp(minWeek, maxWeek);
  }

  /// Canonical size comparison label shared by every portal surface.
  static String sizeComparisonForWeek(int week) {
    final w = normalizeWeek(week);
    if (w <= 6) return 'Tiny seed';
    if (w <= 10) return 'Strawberry';
    if (w <= 14) return 'Peach';
    if (w <= 18) return 'Sweet pepper';
    if (w <= 22) return 'Papaya';
    if (w <= 26) return 'Ear of corn';
    if (w <= 30) return 'Cabbage';
    if (w <= 34) return 'Cantaloupe';
    if (w <= 37) return 'Honeydew';
    return 'Small watermelon';
  }

  /// Sentence-case comparison used by Mom/Dad dashboards.
  static String dashboardSizeComparison(int week) =>
      'About the size of a ${sizeComparisonForWeek(week).toLowerCase()}';

  /// Documented milestone measurement estimates ONLY.
  ///
  /// Non-milestone weeks return `null` instead of unverified math formulas.
  /// Final values remain pending qualified clinical review before launch.
  static const Map<int, FetalMilestoneMeasurement> milestoneMeasurements = {
    12: FetalMilestoneMeasurement(
      week: 12,
      lengthCm: 5.4,
      lengthMethod: FetalLengthMethod.crownRumpLength,
      weightGrams: 14,
    ),
    16: FetalMilestoneMeasurement(
      week: 16,
      lengthCm: 11.6,
      lengthMethod: FetalLengthMethod.crownRumpLength,
      weightGrams: 100,
    ),
    20: FetalMilestoneMeasurement(
      week: 20,
      lengthCm: 25.6,
      lengthMethod: FetalLengthMethod.crownHeelLength,
      weightGrams: 300,
    ),
    24: FetalMilestoneMeasurement(
      week: 24,
      lengthCm: 30.0,
      lengthMethod: FetalLengthMethod.crownHeelLength,
      weightGrams: 600,
    ),
    28: FetalMilestoneMeasurement(
      week: 28,
      lengthCm: 37.6,
      lengthMethod: FetalLengthMethod.crownHeelLength,
      weightGrams: 1000,
    ),
    32: FetalMilestoneMeasurement(
      week: 32,
      lengthCm: 42.4,
      lengthMethod: FetalLengthMethod.crownHeelLength,
      weightGrams: 1700,
    ),
    36: FetalMilestoneMeasurement(
      week: 36,
      lengthCm: 47.4,
      lengthMethod: FetalLengthMethod.crownHeelLength,
      weightGrams: 2600,
    ),
    40: FetalMilestoneMeasurement(
      week: 40,
      lengthCm: 51.0,
      lengthMethod: FetalLengthMethod.crownHeelLength,
      weightGrams: 3400,
    ),
  };

  /// Returns milestone measurement for [week], or `null` if unavailable.
  static FetalMilestoneMeasurement? milestoneForWeek(int week) {
    if (week < minWeek || week > maxWeek) return null;
    return milestoneMeasurements[week];
  }
}
