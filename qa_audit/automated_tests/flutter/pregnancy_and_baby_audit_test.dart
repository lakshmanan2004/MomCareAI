import 'package:flutter_test/flutter_test.dart';
import 'package:momcareai/core/data/pregnancy_calculations.dart';
import 'package:momcareai/features/mom/baby/baby_development_data.dart';

/// Independent QA Audit Tests - Flutter Pregnancy & Baby Development Consistency.
///
/// Run from repo root:
///   flutter test qa_audit/automated_tests/flutter/pregnancy_and_baby_audit_test.dart --no-pub
void main() {
  group('Phase 04 - PregnancyCalculations independent checks', () {
    test('QA-FLT-PREG-001: LMP + 280 days standard calculation', () {
      final lmp = DateTime(2026, 1, 1);
      final stats = PregnancyCalculations.calculate(
        lastMenstrualPeriod: lmp,
        referenceDate: DateTime(2026, 4, 9), // 98 days -> Week 14, Day 0
      );
      expect(stats.expectedDueDate, DateTime(2026, 10, 8));
      expect(stats.gestationalDays, 98);
      expect(stats.currentWeek, 14);
      expect(stats.dayInWeek, 0);
      expect(stats.trimesterLabel, '2nd Trimester');
      expect(stats.daysRemaining, 182);
    });

    test('QA-FLT-PREG-002: Leap-year boundary crossing (2028)', () {
      final lmp = DateTime(2027, 10, 1);
      final stats = PregnancyCalculations.calculate(
        lastMenstrualPeriod: lmp,
        referenceDate: DateTime(2028, 3, 1),
      );
      expect(stats.expectedDueDate, DateTime(2028, 7, 7));
      expect(stats.expectedDueDate.difference(lmp).inDays, 280);
    });

    test('QA-FLT-PREG-003: Trimester transitions match backend boundaries', () {
      final lmp = DateTime(2026, 1, 1);
      expect(
        PregnancyCalculations.calculate(
          lastMenstrualPeriod: lmp,
          referenceDate: DateTime(2026, 1, 1 + 97),
        ).trimesterLabel,
        '1st Trimester',
      );
      expect(
        PregnancyCalculations.calculate(
          lastMenstrualPeriod: lmp,
          referenceDate: DateTime(2026, 1, 1 + 98),
        ).trimesterLabel,
        '2nd Trimester',
      );
      expect(
        PregnancyCalculations.calculate(
          lastMenstrualPeriod: lmp,
          referenceDate: DateTime(2026, 1, 1 + 195),
        ).trimesterLabel,
        '2nd Trimester',
      );
      expect(
        PregnancyCalculations.calculate(
          lastMenstrualPeriod: lmp,
          referenceDate: DateTime(2026, 1, 1 + 196),
        ).trimesterLabel,
        '3rd Trimester',
      );
    });

    test('QA-FLT-PREG-004: Rejects null dates and future LMP', () {
      expect(
        () => PregnancyCalculations.calculate(),
        throwsArgumentError,
      );
      expect(
        () => PregnancyCalculations.calculate(
          lastMenstrualPeriod: DateTime(2027, 1, 2),
          referenceDate: DateTime(2027, 1, 1),
        ),
        throwsArgumentError,
      );
    });
  });

  group('Phase 04 - Baby Development consistency audit', () {
    test('QA-FLT-BABY-001: Exposes week snapshot vs PregnancyCalculations mismatches', () {
      // Expected defect characterization: several weeks differ between
      // PregnancyCalculations._babySizeForWeek and BabyDevelopmentDataSource._weekSnapshots.
      final mismatches = <int, String>{};
      for (final week in [12, 16, 20, 24, 28, 32, 36, 40]) {
        final lmp = DateTime(2026, 1, 1);
        final ref = DateTime(2026, 1, 1 + week * 7);
        final calc = PregnancyCalculations.calculate(
          lastMenstrualPeriod: lmp,
          referenceDate: ref,
        ).babySizeComparison.toLowerCase();
        final baby = BabyDevelopmentDataSource.referenceForWeek(week)
            .sizeComparison
            .toLowerCase();
        if (!calc.contains(baby)) {
          mismatches[week] = 'calc="$calc" vs baby="$baby"';
        }
      }
      // Documents the exact inconsistency discovered during independent audit.
      expect(mismatches.isNotEmpty, isTrue, reason: 'Mismatches: $mismatches');
    });

    test('QA-FLT-BABY-002: Educational reference is flagged as estimate', () {
      for (var w = 1; w <= 40; w++) {
        final ref = BabyDevelopmentDataSource.referenceForWeek(w);
        expect(ref.isEducationalEstimate, isTrue);
        expect(ref.week, w);
      }
    });
  });
}
