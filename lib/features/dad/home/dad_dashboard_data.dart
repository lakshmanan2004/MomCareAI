import 'package:material_ui/material_ui.dart';

class DadQuickAction {
  const DadQuickAction({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
}

class DadActivityItem {
  const DadActivityItem({
    required this.title,
    required this.subtitle,
    required this.timeLabel,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final String timeLabel;
  final IconData icon;
}

class DadDashboardData {
  const DadDashboardData({
    required this.currentWeek,
    required this.totalWeeks,
    required this.trimesterLabel,
    required this.expectedDueDateLabel,
    required this.daysRemaining,
    required this.babySizeComparison,
    required this.babyHighlights,
    required this.momMoodStatus,
    required this.momWellnessSummary,
    required this.momRecentUpdate,
    required this.appointmentTitle,
    required this.appointmentDateLabel,
    required this.appointmentTimeLabel,
    required this.quickActions,
    required this.recentActivities,
  });

  final int currentWeek;
  final int totalWeeks;
  final String trimesterLabel;
  final String expectedDueDateLabel;
  final int daysRemaining;
  final String babySizeComparison;
  final List<String> babyHighlights;
  final String momMoodStatus;
  final String momWellnessSummary;
  final String momRecentUpdate;
  final String appointmentTitle;
  final String appointmentDateLabel;
  final String appointmentTimeLabel;
  final List<DadQuickAction> quickActions;
  final List<DadActivityItem> recentActivities;

  double get progress => (currentWeek / totalWeeks).clamp(0.0, 1.0);
}

/// Local sample/mock data source for Dad Portal Phase 1.
class DadDashboardDataSource {
  DadDashboardDataSource._();

  static List<DadQuickAction> quickActionsFor(bool isTamil) => isTamil
      ? const <DadQuickAction>[
          DadQuickAction(
            id: 'baby',
            title: 'குழந்தை வளர்ச்சி',
            subtitle: 'வாராந்திர மைல்கற்கள்',
            icon: Icons.crib_rounded,
          ),
          DadQuickAction(
            id: 'mom_care',
            title: 'அம்மா நலம்',
            subtitle: 'பகிரப்பட்ட நலன்',
            icon: Icons.favorite_rounded,
          ),
          DadQuickAction(
            id: 'ai_assistant',
            title: 'AI உதவியாளர்',
            subtitle: 'Dad AI-யிடம் கேளுங்கள்',
            icon: Icons.auto_awesome_rounded,
          ),
          DadQuickAction(
            id: 'family_sharing',
            title: 'குடும்பப் பகிர்வு',
            subtitle: 'அனுமதிகள்',
            icon: Icons.people_alt_rounded,
          ),
        ]
      : quickActions;

  static const quickActions = <DadQuickAction>[
      DadQuickAction(
        id: 'baby',
        title: 'Baby Development',
        subtitle: 'Weekly milestones',
        icon: Icons.crib_rounded,
      ),
      DadQuickAction(
        id: 'mom_care',
        title: 'Mom Care',
        subtitle: 'Shared wellness',
        icon: Icons.favorite_rounded,
      ),
      DadQuickAction(
        id: 'ai_assistant',
        title: 'AI Assistant',
        subtitle: 'Ask Dad AI',
        icon: Icons.auto_awesome_rounded,
      ),
      DadQuickAction(
        id: 'family_sharing',
        title: 'Family Sharing',
        subtitle: 'Partner permissions',
        icon: Icons.people_alt_rounded,
      ),
    ];

  static const DadDashboardData sample = DadDashboardData(
    currentWeek: 24,
    totalWeeks: 40,
    trimesterLabel: '2nd Trimester',
    expectedDueDateLabel: 'Sample Due Date · Week 40',
    daysRemaining: 112,
    babySizeComparison: 'About the size of an ear of corn',
    babyHighlights: [
      'Baby is responding more to familiar voices and gentle sounds.',
      'Sleep and active cycles are becoming more noticeable.',
    ],
    momMoodStatus: 'Calm & rested',
    momWellnessSummary:
        'Shared wellness preview is active. Encourage hydration and a comfortable evening rest.',
    momRecentUpdate: 'Shared an update: Evening walk & hydration logged.',
    appointmentTitle: 'Routine Prenatal Checkup',
    appointmentDateLabel: 'Sample Schedule',
    appointmentTimeLabel: '10:30 AM',
    quickActions: quickActions,
    recentActivities: [
      DadActivityItem(
        title: 'Week 24 milestone unlocked',
        subtitle: 'Review this week\'s baby growth highlights',
        timeLabel: 'Today',
        icon: Icons.auto_awesome_rounded,
      ),
      DadActivityItem(
        title: 'Appointment reminder',
        subtitle: 'Routine Prenatal Checkup added to schedule',
        timeLabel: 'Yesterday',
        icon: Icons.event_available_rounded,
      ),
      DadActivityItem(
        title: 'Partner update shared',
        subtitle: 'Mom shared daily mood & wellness status',
        timeLabel: '2 days ago',
        icon: Icons.favorite_border_rounded,
      ),
    ],
  );
}
