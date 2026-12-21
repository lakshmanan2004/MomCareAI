import 'package:material_ui/material_ui.dart';

import '../../../core/data/family_context_store.dart';
import '../../../core/data/pregnancy_calculations.dart';
import 'health_repositories.dart';
import 'health_tracking_store.dart';

enum MomHealthLoadStatus { loading, ready, empty, error }

enum MomHealthTab { tracker, diet, exercise, reminders, reports }

enum VitalBadgeTone { positive, normal, warning }

class HealthVitalMetric {
  const HealthVitalMetric({
    required this.id,
    required this.title,
    required this.value,
    required this.unit,
    required this.statusLabel,
    required this.badgeTone,
    required this.timestampLabel,
    required this.trendPoints,
  });

  final String id;
  final String title;
  final String value;
  final String unit;
  final String statusLabel;
  final VitalBadgeTone badgeTone;
  final String timestampLabel;
  final List<double> trendPoints;
}

class MoodOption {
  const MoodOption({
    required this.id,
    required this.emoji,
    required this.label,
  });

  final String id;
  final String emoji;
  final String label;
}

class NutritionHighlightItem {
  const NutritionHighlightItem({
    required this.code,
    required this.name,
    required this.benefit,
    required this.badgeColor,
  });

  final String code;
  final String name;
  final String benefit;
  final Color badgeColor;
}

class MomHealthSummaryData {
  const MomHealthSummaryData({
    required this.vitals,
    required this.moods,
    required this.initialMoodId,
    required this.nutritionHighlights,
    required this.alsoTryFoods,
    required this.avoidFoods,
    required this.isSampleData,
    this.vitalReadings = const [],
  });

  final List<HealthVitalMetric> vitals;
  final List<MoodOption> moods;
  final String initialMoodId;
  final List<NutritionHighlightItem> nutritionHighlights;
  final String alsoTryFoods;
  final List<String> avoidFoods;
  final bool isSampleData;
  final List<VitalReadingEntry> vitalReadings;
}

/// Provides clearly marked sample preview data for the Health & Wellness tab
/// until live health & lab repositories are connected.
class MomHealthDataSource {
  MomHealthDataSource._();

  static Future<MomHealthSummaryData> loadHealthSummary() async {
    await Future<void>.delayed(const Duration(milliseconds: 80));

    return const MomHealthSummaryData(
      isSampleData: true,
      initialMoodId: 'calm',
      vitals: [
        HealthVitalMetric(
          id: 'weight',
          title: 'Weight',
          value: '62.4',
          unit: 'kg',
          statusLabel: '+0.4',
          badgeTone: VitalBadgeTone.positive,
          timestampLabel: 'Today, 7:10 AM',
          trendPoints: [0.35, 0.45, 0.58, 0.72, 0.80, 0.90],
        ),
        HealthVitalMetric(
          id: 'bp',
          title: 'Blood pressure',
          value: '118/76',
          unit: '',
          statusLabel: 'Normal',
          badgeTone: VitalBadgeTone.normal,
          timestampLabel: 'Yesterday',
          trendPoints: [0.20, 0.55, 0.40, 0.82, 0.58, 0.42, 0.68],
        ),
        HealthVitalMetric(
          id: 'sugar',
          title: 'Sugar\n(fasting)',
          value: '88',
          unit: 'mg/dL',
          statusLabel: 'Normal',
          badgeTone: VitalBadgeTone.normal,
          timestampLabel: '2 days ago',
          trendPoints: [0.78, 0.56, 0.24, 0.62, 0.44, 0.30, 0.36],
        ),
        HealthVitalMetric(
          id: 'hemoglobin',
          title: 'Hemoglobin',
          value: '10.8',
          unit: 'g/dL',
          statusLabel: 'Low',
          badgeTone: VitalBadgeTone.warning,
          timestampLabel: 'Lab · 2 Nov',
          trendPoints: [0.85, 0.68, 0.56, 0.44, 0.32, 0.36],
        ),
      ],
      moods: [
        MoodOption(id: 'happy', emoji: '😊', label: 'Happy'),
        MoodOption(id: 'calm', emoji: '😌', label: 'Calm'),
        MoodOption(id: 'tired', emoji: '😴', label: 'Tired'),
        MoodOption(id: 'anxious', emoji: '😟', label: 'Anxious'),
        MoodOption(id: 'low', emoji: '😢', label: 'Low'),
      ],
      nutritionHighlights: [
        NutritionHighlightItem(
          code: 'Ra',
          name: 'Ragi',
          benefit: 'Calcium & iron',
          badgeColor: Color(0xFF915D3E),
        ),
        NutritionHighlightItem(
          code: 'Ke',
          name: 'Keerai',
          benefit: 'Folate & iron',
          badgeColor: Color(0xFF1F9D63),
        ),
        NutritionHighlightItem(
          code: 'Da',
          name: 'Dates',
          benefit: 'Energy & fibre',
          badgeColor: Color(0xFF8C5332),
        ),
      ],
      alsoTryFoods:
          'Also try: drumstick leaves sambar, curd rice, sundal, pomegranate.',
      avoidFoods: [
        'Raw papaya',
        'Pineapple',
        'Unpasteurised milk',
        'Excess coffee',
        'Street food',
      ],
    );
  }

  static Future<MomHealthSummaryData> loadBackendSummary(
    VitalsRepository repository,
  ) async {
    final readings = await repository.fetchVitals();
    const definitions = <({String id, String title, String unit, VitalKind kind})>[
      (id: 'weight', title: 'Weight', unit: 'kg', kind: VitalKind.weight),
      (id: 'bp', title: 'Blood pressure', unit: '', kind: VitalKind.bloodPressure),
      (id: 'sugar', title: 'Sugar\n(fasting)', unit: 'mg/dL', kind: VitalKind.bloodSugar),
      (id: 'heartRate', title: 'Heart rate', unit: 'bpm', kind: VitalKind.heartRate),
    ];

    final vitals = definitions.map((definition) {
      final matching = readings
          .where((reading) => reading.kind == definition.kind)
          .toList()
        ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
      final latest = matching.isEmpty ? null : matching.first;
      return HealthVitalMetric(
        id: definition.id,
        title: definition.title,
        value: latest?.value ?? '—',
        unit: latest?.unit ?? definition.unit,
        statusLabel: latest == null ? 'No data' : 'Recorded',
        badgeTone: VitalBadgeTone.normal,
        timestampLabel: latest == null ? 'No readings yet' : 'Latest reading',
        trendPoints: _trendPoints(matching),
      );
    }).toList();

    return MomHealthSummaryData(
      vitals: vitals,
      initialMoodId: 'calm',
      moods: const [
        MoodOption(id: 'happy', emoji: '😊', label: 'Happy'),
        MoodOption(id: 'calm', emoji: '😌', label: 'Calm'),
        MoodOption(id: 'tired', emoji: '😴', label: 'Tired'),
        MoodOption(id: 'anxious', emoji: '😟', label: 'Anxious'),
        MoodOption(id: 'low', emoji: '😢', label: 'Low'),
      ],
      // General trimester-aware educational ideas derived only from verified
      // pregnancy dates; falls back to broad balanced-plate guidance when no
      // pregnancy week is available. Condition-specific advice belongs with
      // the obstetrician / dietitian.
      nutritionHighlights: _highlightsForCurrentTrimester(),
      alsoTryFoods: _nutritionTipForCurrentTrimester(),
      // Broad, widely established pregnancy food-safety reminders.
      avoidFoods: const [
        'Alcohol',
        'Unpasteurised milk',
        'Raw eggs & meat',
        'High-mercury fish',
        'Excess caffeine',
        'Unwashed produce',
      ],
      isSampleData: false,
      vitalReadings: readings,
    );
  }

  static int? _currentPregnancyWeek() {
    final profile = FamilyContextStore.shared.pregnancyProfile;
    if (profile == null) return null;
    if (profile.lastMenstrualPeriod == null &&
        profile.expectedDueDate == null) {
      return null;
    }
    final stats = PregnancyCalculations.calculate(
      lastMenstrualPeriod: profile.lastMenstrualPeriod,
      expectedDueDate: profile.expectedDueDate,
    );
    return stats.currentWeek;
  }

  static List<NutritionHighlightItem> _highlightsForCurrentTrimester() {
    final week = _currentPregnancyWeek();
    if (week != null && week <= 13) {
      return const [
        NutritionHighlightItem(
          code: 'Fo',
          name: 'Folate greens',
          benefit: 'Early growth',
          badgeColor: Color(0xFF1F9D63),
        ),
        NutritionHighlightItem(
          code: 'H',
          name: 'Hydration',
          benefit: 'Steady fluids',
          badgeColor: Color(0xFF2B88C7),
        ),
        NutritionHighlightItem(
          code: 'C',
          name: 'Light carbs',
          benefit: 'Gentle energy',
          badgeColor: Color(0xFFE47A4C),
        ),
      ];
    }
    if (week != null && week <= 27) {
      return const [
        NutritionHighlightItem(
          code: 'Fe',
          name: 'Iron & greens',
          benefit: 'Blood & energy',
          badgeColor: Color(0xFF1F9D63),
        ),
        NutritionHighlightItem(
          code: 'Ca',
          name: 'Calcium foods',
          benefit: 'Bone support',
          badgeColor: Color(0xFF7B68EE),
        ),
        NutritionHighlightItem(
          code: 'P',
          name: 'Dal & beans',
          benefit: 'Plant protein',
          badgeColor: Color(0xFF8C6B3F),
        ),
      ];
    }
    if (week != null && week >= 28) {
      return const [
        NutritionHighlightItem(
          code: 'Fi',
          name: 'Whole grains',
          benefit: 'Fibre & digestion',
          badgeColor: Color(0xFF8C6B3F),
        ),
        NutritionHighlightItem(
          code: 'Ω',
          name: 'Healthy fats',
          benefit: 'Nuts & seeds',
          badgeColor: Color(0xFFE47A4C),
        ),
        NutritionHighlightItem(
          code: 'M',
          name: 'Small meals',
          benefit: 'Comfort & energy',
          badgeColor: Color(0xFF1F9D63),
        ),
      ];
    }
    return const [
      NutritionHighlightItem(
        code: 'V',
        name: 'Vegetables',
        benefit: 'Fibre & variety',
        badgeColor: Color(0xFF1F9D63),
      ),
      NutritionHighlightItem(
        code: 'P',
        name: 'Dal & beans',
        benefit: 'Plant protein',
        badgeColor: Color(0xFF8C6B3F),
      ),
      NutritionHighlightItem(
        code: 'F',
        name: 'Fruit',
        benefit: 'Fibre & hydration',
        badgeColor: Color(0xFFE47A4C),
      ),
    ];
  }

  static String _nutritionTipForCurrentTrimester() {
    final week = _currentPregnancyWeek();
    if (week != null && week <= 13) {
      return '1st trimester (Week $week): small, frequent meals, steady water, and folate-rich foods like leafy greens and dal can help. General ideas only—follow your maternity care team\'s guidance.';
    }
    if (week != null && week <= 27) {
      return '2nd trimester (Week $week): pair iron-rich foods (greens, lentils) with vitamin C fruit, plus protein and calcium-rich foods like curd or paneer. General ideas only—follow your maternity care team\'s guidance.';
    }
    if (week != null && week >= 28) {
      return '3rd trimester (Week $week): lighter, more frequent meals with fibre-rich whole grains, nuts/seeds, and water can feel more comfortable. General ideas only—follow your maternity care team\'s guidance.';
    }
    return 'Try a varied plate with vegetables, beans or lentils, whole grains, fruit, and water. General ideas only—follow your maternity care team\'s guidance.';
  }

  static List<double> _trendPoints(List<VitalReadingEntry> readings) {
    if (readings.isEmpty) return const [];
    final values = readings.reversed
        .map((reading) => double.tryParse(
              reading.value.split('/').first.replaceAll(RegExp(r'[^0-9.]'), ''),
            ))
        .whereType<double>()
        .toList();
    if (values.isEmpty) return const [];
    final minValue = values.reduce((a, b) => a < b ? a : b);
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    final range = maxValue - minValue;
    if (range == 0) return List<double>.filled(values.length, 0.6);
    return values.map((value) => ((value - minValue) / range).clamp(0.15, 0.95)).toList();
  }
}
