import 'package:flutter_test/flutter_test.dart';
import 'package:momcareai/core/data/backend_models.dart';
import 'package:momcareai/core/data/pregnancy_calculations.dart';

void main() {
  final start = DateTime.utc(2024, 2, 29);
  for (final days in [0, 1, 97, 98, 195, 196, 279, 280, 281, 302]) {
    test('Civil day $days after leap day', () {
      final stats = PregnancyCalculations.calculate(
        lastMenstrualPeriod: start,
        referenceDate: DateTime(2024, 2, 29 + days, 23, 59),
      );
      expect(stats.expectedDueDate, DateTime(2024, 12, 5));
      expect(stats.currentWeek, days ~/ 7);
      expect(stats.dayInWeek, days % 7);
      expect(stats.daysRemaining, days > 280 ? 0 : 280 - days);
      expect(stats.progress, days > 280 ? 1 : days / 280);
      expect(
        stats.trimesterLabel,
        days < 98
            ? '1st Trimester'
            : days < 196
            ? '2nd Trimester'
            : '3rd Trimester',
      );
    });
  }
  test('Adjusted date drives age without fabricating a period', () {
    final due = DateTime(2024, 12, 12);
    final request = PregnancyCreateRequest.fromSetupDates(expectedDueDate: due);
    expect(request.toJson(), {'expected_due_date': '2024-12-12'});
    for (final period in [null, start]) {
      final stats = PregnancyCalculations.calculate(
        lastMenstrualPeriod: period,
        expectedDueDate: due,
        referenceDate: DateTime(2024, 12, 5),
      );
      expect(stats.currentWeek, 39);
      expect(stats.lastMenstrualPeriod, period);
    }
  });
  test('Reject missing and impossible dates', () {
    expect(() => PregnancyCalculations.calculate(), throwsArgumentError);
    expect(
      () => PregnancyCalculations.calculate(
        lastMenstrualPeriod: start,
        referenceDate: DateTime(2024, 2, 28),
      ),
      throwsArgumentError,
    );
    expect(
      () => PregnancyProfileModel.fromJson({'expected_due_date': '2023-02-29'}),
      throwsFormatException,
    );
  });
}
