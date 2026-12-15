import 'package:material_ui/material_ui.dart';

class DadSharedMetricPreview {
  const DadSharedMetricPreview({
    required this.label,
    required this.demoValue,
    required this.isAvailable,
    required this.icon,
  });

  final String label;
  final String demoValue;
  final bool isAvailable;
  final IconData icon;
}

class DadMoodHistoryEntry {
  const DadMoodHistoryEntry({
    required this.dayLabel,
    required this.moodLabel,
    required this.emoji,
    required this.level,
  });

  final String dayLabel;
  final String moodLabel;
  final String emoji;
  final double level;
}

class DadRecordCategoryPreview {
  const DadRecordCategoryPreview({
    required this.title,
    required this.statusLabel,
    required this.isShared,
    required this.icon,
  });

  final String title;
  final String statusLabel;
  final bool isShared;
  final IconData icon;
}

class DadSupportSuggestion {
  const DadSupportSuggestion({
    required this.id,
    required this.category,
    required this.suggestion,
    required this.icon,
  });

  final String id;
  final String category;
  final String suggestion;
  final IconData icon;
}

class DadAppointmentPreview {
  const DadAppointmentPreview({
    required this.title,
    required this.dateLabel,
    required this.timeLabel,
    required this.typeLabel,
  });

  final String title;
  final String dateLabel;
  final String timeLabel;
  final String typeLabel;
}

class DadMomHealthData {
  const DadMomHealthData({
    required this.wellnessStatus,
    required this.latestMood,
    required this.lastSharedUpdate,
    required this.lastUpdatedLabel,
    required this.sharedMetrics,
    required this.moodHistory,
    required this.moodSupportNote,
    required this.nutritionPreview,
    required this.hydrationGlasses,
    required this.hydrationGoal,
    required this.dailyWellnessActivities,
    required this.appointments,
    required this.recordCategories,
    required this.supportSuggestions,
  });

  final String wellnessStatus;
  final String latestMood;
  final String lastSharedUpdate;
  final String lastUpdatedLabel;
  final List<DadSharedMetricPreview> sharedMetrics;
  final List<DadMoodHistoryEntry> moodHistory;
  final String moodSupportNote;
  final String nutritionPreview;
  final int hydrationGlasses;
  final int hydrationGoal;
  final List<String> dailyWellnessActivities;
  final List<DadAppointmentPreview> appointments;
  final List<DadRecordCategoryPreview> recordCategories;
  final List<DadSupportSuggestion> supportSuggestions;
}

/// Local demo/mock data source for Dad Portal Mom's Health (Phase 2).
class DadMomHealthDataSource {
  DadMomHealthDataSource._();

  static const DadMomHealthData sample = DadMomHealthData(
    wellnessStatus: 'Steady & resting well',
    latestMood: '😌 Calm',
    lastSharedUpdate: 'Evening walk & hydration logged',
    lastUpdatedLabel: 'Updated today · 7:15 PM (Demo)',
    sharedMetrics: [
      DadSharedMetricPreview(
        label: 'Blood Pressure (Demo)',
        demoValue: '118/76',
        isAvailable: true,
        icon: Icons.favorite_outline_rounded,
      ),
      DadSharedMetricPreview(
        label: 'Weight (Demo)',
        demoValue: '62.4 kg',
        isAvailable: true,
        icon: Icons.monitor_weight_outlined,
      ),
      DadSharedMetricPreview(
        label: 'Lab Notes',
        demoValue: 'Unavailable',
        isAvailable: false,
        icon: Icons.science_outlined,
      ),
    ],
    moodHistory: [
      DadMoodHistoryEntry(
        dayLabel: 'Mon',
        moodLabel: 'Happy',
        emoji: '😊',
        level: 0.85,
      ),
      DadMoodHistoryEntry(
        dayLabel: 'Tue',
        moodLabel: 'Calm',
        emoji: '😌',
        level: 0.78,
      ),
      DadMoodHistoryEntry(
        dayLabel: 'Wed',
        moodLabel: 'Tired',
        emoji: '😴',
        level: 0.52,
      ),
      DadMoodHistoryEntry(
        dayLabel: 'Thu',
        moodLabel: 'Calm',
        emoji: '😌',
        level: 0.80,
      ),
      DadMoodHistoryEntry(
        dayLabel: 'Fri',
        moodLabel: 'Happy',
        emoji: '😊',
        level: 0.90,
      ),
    ],
    moodSupportNote:
        'Moods naturally ebb and flow during pregnancy. Listening warmly and offering quiet rest can make a meaningful difference.',
    nutritionPreview:
        'Iron-rich greens, whole grains, and fresh fruit (Sample preview)',
    hydrationGlasses: 5,
    hydrationGoal: 8,
    dailyWellnessActivities: [
      '15-minute evening walk together',
      'Prenatal vitamins checked off',
      'Left-side rest & breathing',
    ],
    appointments: [
      DadAppointmentPreview(
        title: 'Routine Prenatal Checkup',
        dateLabel: 'Next Friday (Demo)',
        timeLabel: '10:30 AM',
        typeLabel: 'OB/GYN Visit',
      ),
      DadAppointmentPreview(
        title: 'Growth Ultrasound Review',
        dateLabel: 'Week 28 (Demo)',
        timeLabel: '2:00 PM',
        typeLabel: 'Imaging',
      ),
    ],
    recordCategories: [
      DadRecordCategoryPreview(
        title: 'Medical Reports',
        statusLabel: '1 demo summary shared',
        isShared: true,
        icon: Icons.medical_information_outlined,
      ),
      DadRecordCategoryPreview(
        title: 'Scan Reports',
        statusLabel: '1 demo scan shared',
        isShared: true,
        icon: Icons.image_search_rounded,
      ),
      DadRecordCategoryPreview(
        title: 'Prescriptions',
        statusLabel: 'Private · Not shared',
        isShared: false,
        icon: Icons.lock_outline_rounded,
      ),
    ],
    supportSuggestions: [
      DadSupportSuggestion(
        id: 'appt',
        category: 'Appointment Assistance',
        suggestion:
            'Offer to drive and take notes together at the next clinic visit.',
        icon: Icons.calendar_month_rounded,
      ),
      DadSupportSuggestion(
        id: 'emotional',
        category: 'Emotional Support',
        suggestion:
            'Check in on how she is feeling without rushing to fix everything.',
        icon: Icons.favorite_rounded,
      ),
      DadSupportSuggestion(
        id: 'daily',
        category: 'Daily Care',
        suggestion:
            'Help with evening chores and keep water and healthy snacks nearby.',
        icon: Icons.local_cafe_outlined,
      ),
    ],
  );
}
