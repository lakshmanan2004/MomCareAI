import 'package:material_ui/material_ui.dart';

class DadPrepChecklistItem {
  const DadPrepChecklistItem({
    required this.id,
    required this.category,
    required this.title,
    required this.isDone,
  });

  final String id;
  final String category;
  final String title;
  final bool isDone;

  DadPrepChecklistItem copyWith({bool? isDone}) {
    return DadPrepChecklistItem(
      id: id,
      category: category,
      title: title,
      isDone: isDone ?? this.isDone,
    );
  }
}

class DadBabyMemoryPreview {
  const DadBabyMemoryPreview({
    required this.id,
    required this.title,
    required this.dateLabel,
    required this.icon,
  });

  final String id;
  final String title;
  final String dateLabel;
  final IconData icon;
}

class DadBabyWeekInfo {
  const DadBabyWeekInfo({
    required this.week,
    required this.dayOfWeek,
    required this.trimesterLabel,
    required this.expectedDueDateLabel,
    required this.sizeComparison,
    required this.overview,
    required this.growthHighlights,
    required this.milestones,
    required this.weeklyChanges,
  });

  final int week;
  final int dayOfWeek;
  final String trimesterLabel;
  final String expectedDueDateLabel;
  final String sizeComparison;
  final String overview;
  final List<String> growthHighlights;
  final List<String> milestones;
  final String weeklyChanges;

  double get progress => (week / 40).clamp(0.0, 1.0);
}

/// Local demo/mock data source for Dad Portal Baby Development (Phase 2).
class DadBabyDataSource {
  DadBabyDataSource._();

  static const int minWeek = 1;
  static const int maxWeek = 40;

  static const List<DadPrepChecklistItem> defaultPrepChecklist = [
    DadPrepChecklistItem(
      id: 'bag_mom',
      category: 'Hospital Bag',
      title: 'Mom\'s comfort clothes & toiletries',
      isDone: true,
    ),
    DadPrepChecklistItem(
      id: 'bag_baby',
      category: 'Hospital Bag',
      title: 'Baby\'s going-home outfit & blanket',
      isDone: false,
    ),
    DadPrepChecklistItem(
      id: 'bag_dad',
      category: 'Hospital Bag',
      title: 'Phone chargers, snacks & water',
      isDone: false,
    ),
    DadPrepChecklistItem(
      id: 'doc_id',
      category: 'Important Documents',
      title: 'ID & insurance details',
      isDone: true,
    ),
    DadPrepChecklistItem(
      id: 'doc_records',
      category: 'Important Documents',
      title: 'Prenatal clinic folder & birth plan',
      isDone: false,
    ),
  ];

  static const List<DadBabyMemoryPreview> sampleMemories = [
    DadBabyMemoryPreview(
      id: 'mem_1',
      title: 'First kick felt together',
      dateLabel: 'Week 20 · Demo Memory',
      icon: Icons.favorite_rounded,
    ),
    DadBabyMemoryPreview(
      id: 'mem_2',
      title: 'Mid-pregnancy ultrasound keepsake',
      dateLabel: 'Week 22 · Demo Memory',
      icon: Icons.photo_library_rounded,
    ),
  ];

  static DadBabyWeekInfo weekInfo(int week) {
    final safeWeek = week.clamp(minWeek, maxWeek);
    final trimester = safeWeek <= 13
        ? '1st Trimester'
        : (safeWeek <= 27 ? '2nd Trimester' : '3rd Trimester');

    final size = _sizeForWeek(safeWeek);
    if (safeWeek <= 13) {
      return DadBabyWeekInfo(
        week: safeWeek,
        dayOfWeek: 2,
        trimesterLabel: trimester,
        expectedDueDateLabel: 'Sample Due Date · Week 40',
        sizeComparison: size,
        overview:
            'Early foundations are forming rapidly during this stage of the 1st trimester.',
        growthHighlights: const [
          'Foundational facial features and tiny limb buds are developing.',
          'Early heartbeat and nervous system pathways continue maturing.',
        ],
        milestones: const [
          'Fingers and toes begin separating',
          'Early reflexive movements start',
        ],
        weeklyChanges:
            'Baby is growing steadily in a protective amniotic sac while major organs establish their early structure.',
      );
    }

    if (safeWeek <= 27) {
      return DadBabyWeekInfo(
        week: safeWeek,
        dayOfWeek: 3,
        trimesterLabel: trimester,
        expectedDueDateLabel: 'Sample Due Date · Week 40',
        sizeComparison: size,
        overview:
            'Baby is becoming more active and responsive to sounds during the 2nd trimester.',
        growthHighlights: const [
          'Hearing pathways are maturing—talking or reading aloud is a great way to bond.',
          'Sleep and active wake cycles are becoming more regular.',
        ],
        milestones: const [
          'Unique fingerprints forming',
          'Stronger kicks and stretches',
        ],
        weeklyChanges:
            'Muscles and lungs continue developing while baby practices gentle breathing motions and responds to muffled voices.',
      );
    }

    return DadBabyWeekInfo(
      week: safeWeek,
      dayOfWeek: 5,
      trimesterLabel: trimester,
      expectedDueDateLabel: 'Demo Due Date · Week 40',
      sizeComparison: size,
      overview:
          'Baby is gaining healthy weight and preparing for arrival in the 3rd trimester.',
      growthHighlights: const [
        'Rapid brain development supports coordination and sound recognition.',
        'Fat layers build beneath the skin to help regulate warmth after birth.',
      ],
      milestones: const [
        'Practicing rhythmic breathing motions',
        'Settling into birth-ready position',
      ],
      weeklyChanges:
          'Space in the womb becomes cozier, so movements often feel like strong rolls and stretches.',
    );
  }

  static String _sizeForWeek(int week) {
    if (week <= 6) return 'Tiny seed';
    if (week <= 10) return 'Strawberry';
    if (week <= 14) return 'Peach';
    if (week <= 18) return 'Sweet pepper';
    if (week <= 22) return 'Papaya';
    if (week <= 26) return 'Ear of corn';
    if (week <= 30) return 'Cabbage';
    if (week <= 34) return 'Cantaloupe';
    if (week <= 37) return 'Honeydew';
    return 'Small watermelon';
  }
}
