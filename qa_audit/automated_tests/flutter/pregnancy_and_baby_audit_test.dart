import 'package:flutter_test/flutter_test.dart';
import 'package:momcareai/core/data/baby_development_reference.dart';
import 'package:momcareai/core/data/pregnancy_calculations.dart';
import 'package:momcareai/features/dad/baby/dad_baby_data.dart';
import 'package:momcareai/features/mom/baby/baby_development_data.dart';

/// Independent QA Audit Tests - Flutter Pregnancy & Baby Development Consistency.
///
/// Updated in Phase 03 (DEF-004) to assert corrected single-source-of-truth behavior.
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
      expect(() => PregnancyCalculations.calculate(), throwsArgumentError);
      expect(
        () => PregnancyCalculations.calculate(
          lastMenstrualPeriod: DateTime(2027, 1, 2),
          referenceDate: DateTime(2027, 1, 1),
        ),
        throwsArgumentError,
      );
    });
  });

  group('Phase 03 (DEF-004) - Single source of truth & measurement safety', () {
    test('QA-FLT-BABY-001: All 40 weeks match across Dashboard, Mom Baby, and Dad Baby', () {
      for (var week = 1; week <= 40; week++) {
        final lmp = DateTime(2026, 1, 1);
        final ref = DateTime(2026, 1, 1 + week * 7);
        final dashboard = PregnancyCalculations.calculate(
          lastMenstrualPeriod: lmp,
          referenceDate: ref,
        ).babySizeComparison;
        final momBaby = BabyDevelopmentDataSource.referenceForWeek(week).sizeComparison;
        final dadBaby = DadBabyDataSource.weekInfo(week).sizeComparison;
        final canonical = BabyDevelopmentReference.sizeComparisonForWeek(week);

        expect(momBaby, canonical, reason: 'Mom Baby mismatch at week $week');
        expect(dadBaby, canonical, reason: 'Dad Baby mismatch at week $week');
        expect(
          dashboard.toLowerCase(),
          'about the size of a ${canonical.toLowerCase()}',
          reason: 'Dashboard mismatch at week $week',
        );
      }
    });

    test('QA-FLT-BABY-002: Educational estimate flag set for weeks 1..40', () {
      for (var w = 1; w <= 40; w++) {
        final ref = BabyDevelopmentDataSource.referenceForWeek(w);
        expect(ref.isEducationalEstimate, isTrue);
        expect(ref.week, w);
      }
    });

    test('QA-FLT-BABY-003: Non-milestone weeks show unavailable state (no extrapolation)', () {
      final w15 = BabyDevelopmentDataSource.referenceForWeek(15);
      expect(w15.estimatedLength, BabyDevelopmentReference.unavailableLabel);
      expect(w15.estimatedWeight, BabyDevelopmentReference.unavailableLabel);

      final w16 = BabyDevelopmentDataSource.referenceForWeek(16);
      expect(w16.estimatedLength, contains('CRL'));
      expect(w16.estimatedWeight, contains('100 g'));
    });

    test('QA-FLT-BABY-004: CRL, CHL, and weight milestones are strictly monotonic', () {
      final milestones = BabyDevelopmentReference.milestoneMeasurements.values.toList()
        ..sort((a, b) => a.week.compareTo(b.week));

      final crl = milestones
          .where((m) => m.lengthMethod == FetalLengthMethod.crownRumpLength)
          .toList();
      final chl = milestones
          .where((m) => m.lengthMethod == FetalLengthMethod.crownHeelLength)
          .toList();

      for (var i = 1; i < crl.length; i++) {
        expect(crl[i].lengthCm, greaterThan(crl[i - 1].lengthCm));
      }
      for (var i = 1; i < chl.length; i++) {
        expect(chl[i].lengthCm, greaterThan(chl[i - 1].lengthCm));
      }
      for (var i = 1; i < milestones.length; i++) {
        expect(milestones[i].weightGrams, greaterThan(milestones[i - 1].weightGrams));
      }
    });

    test('QA-FLT-BABY-005: Invalid weeks handled safely', () {
      expect(BabyDevelopmentReference.milestoneForWeek(0), isNull);
      expect(BabyDevelopmentReference.milestoneForWeek(41), isNull);
      expect(() => BabyDevelopmentReference.normalizeWeek(0, strict: true), throwsArgumentError);
      expect(() => BabyDevelopmentReference.normalizeWeek(45, strict: true), throwsArgumentError);
      expect(BabyDevelopmentReference.normalizeWeek(-5), 1);
      expect(BabyDevelopmentReference.normalizeWeek(99), 40);
    });
  });
}
