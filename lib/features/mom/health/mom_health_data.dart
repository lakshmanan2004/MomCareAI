import 'package:material_ui/material_ui.dart';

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
      // Keep these as broad educational ideas, not personalized medical
      // advice. Condition-specific recommendations belong in the AI
      // assistant with clinician guidance.
      nutritionHighlights: [
        NutritionHighlightItem(
          code: 'V',
          name: 'Vegetables',
          benefit: 'Fibre & variety',
          badgeColor: Color(0xFF1F9D63),
        ),
        NutritionHighlightItem(
          code: 'P',
          name: 'Beans & lentils',
          benefit: 'Plant protein',
          badgeColor: Color(0xFF8C6B3F),
        ),
        NutritionHighlightItem(
          code: 'F',
          name: 'Fruit',
          benefit: 'Fibre & hydration',
          badgeColor: Color(0xFFE47A4C),
        ),
      ],
      alsoTryFoods:
          'Try a varied plate with vegetables, beans or lentils, whole grains, fruit, and water. General ideas only—follow your maternity care team\'s guidance.',
      // No hardcoded food list in authenticated mode. A future backend/AI
      // response must provide any pregnancy-stage-specific guidance.
      avoidFoods: const [],
      isSampleData: false,
      vitalReadings: readings,
    );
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
