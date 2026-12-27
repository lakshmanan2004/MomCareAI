import 'package:material_ui/material_ui.dart';

enum MomDashboardLoadStatus { loading, ready, empty, error }

class MomPregnancyOverview {
  const MomPregnancyOverview({
    required this.currentWeek,
    this.extraDays = 0,
    required this.totalWeeks,
    required this.trimesterLabel,
    required this.daysRemaining,
    this.daysPastDue = 0,
    required this.babySizeComparison,
    required this.isSampleData,
    this.expectedDueDate,
  });

  final int currentWeek;
  final int extraDays;
  final int totalWeeks;
  final String trimesterLabel;
  final int daysRemaining;
  final int daysPastDue;
  final String babySizeComparison;
  final bool isSampleData;
  final DateTime? expectedDueDate;

  double get progress => ((currentWeek * 7 + extraDays) / (totalWeeks * 7)).clamp(0.0, 1.0);
}

class MomQuickFeature {
  const MomQuickFeature({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
}

class MomWellnessChecklistItem {
  const MomWellnessChecklistItem({
    required this.id,
    required this.title,
    required this.isDone,
  });

  final String id;
  final String title;
  final bool isDone;

  MomWellnessChecklistItem copyWith({bool? isDone}) {
    return MomWellnessChecklistItem(
      id: id,
      title: title,
      isDone: isDone ?? this.isDone,
    );
  }
}

class MomDashboardData {
  const MomDashboardData({
    required this.overview,
    required this.quickFeatures,
    required this.dailyTip,
    required this.waterGlasses,
    required this.waterGoal,
    required this.checklist,
    required this.isSampleData,
  });

  final MomPregnancyOverview overview;
  final List<MomQuickFeature> quickFeatures;
  final String dailyTip;
  final int waterGlasses;
  final int waterGoal;
  final List<MomWellnessChecklistItem> checklist;
  final bool isSampleData;
}

/// Provides structured sample preview data when no live pregnancy repository
/// is connected yet, keeping sample data clearly separated from user records.
class MomDashboardDataSource {
  MomDashboardDataSource._();

  static const List<MomQuickFeature> defaultQuickFeatures = [
    MomQuickFeature(
      id: 'baby_development',
      title: 'Baby’s Weekly Growth',
      description: 'Weekly growth & milestones',
      icon: Icons.child_friendly_rounded,
    ),
    MomQuickFeature(
      id: 'health_records',
      title: 'Reports & Medical Records',
      description: 'Vitals, reports & notes',
      icon: Icons.medical_information_rounded,
    ),
    MomQuickFeature(
      id: 'appointments',
      title: 'Doctor Appointments',
      description: 'Upcoming clinic visits',
      icon: Icons.calendar_month_rounded,
    ),
    MomQuickFeature(
      id: 'nutrition_diet',
      title: 'Food & Nutrition',
      description: 'Balanced meal guidance',
      icon: Icons.restaurant_rounded,
    ),
    MomQuickFeature(
      id: 'mood_tracker',
      title: 'How are you feeling?',
      description: 'Daily emotional check-in',
      icon: Icons.mood_rounded,
    ),
    MomQuickFeature(
      id: 'kick_counter',
      title: 'Count Baby Movements',
      description: 'Track baby movements',
      icon: Icons.touch_app_rounded,
    ),
  ];

  static Future<MomDashboardData> loadDashboard() async {
    // Future integration point: connect existing pregnancy/profile repositories
    // here when available. Returns clearly marked sample preview data for now.
    await Future<void>.delayed(const Duration(milliseconds: 120));

    return const MomDashboardData(
      isSampleData: true,
      overview: MomPregnancyOverview(
        currentWeek: 24,
        totalWeeks: 40,
        trimesterLabel: '2nd Trimester',
        daysRemaining: 112,
        babySizeComparison: 'About the size of an ear of corn',
        isSampleData: true,
      ),
      quickFeatures: defaultQuickFeatures,
      dailyTip:
          'Take a short 15-minute gentle walk after meals and stay hydrated to support healthy circulation.',
      waterGlasses: 5,
      waterGoal: 8,
      checklist: [
        MomWellnessChecklistItem(
          id: 'prenatal',
          title: 'Prenatal vitamins',
          isDone: true,
        ),
        MomWellnessChecklistItem(
          id: 'stretch',
          title: '10-min gentle stretch',
          isDone: false,
        ),
        MomWellnessChecklistItem(
          id: 'rest',
          title: 'Afternoon rest & breathing',
          isDone: false,
        ),
      ],
    );
  }
}
