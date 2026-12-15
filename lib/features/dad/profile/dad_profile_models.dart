import 'package:material_ui/material_ui.dart';

enum DadConnectionStatus { empty, pending, connected }

class DadSharingPermission {
  const DadSharingPermission({
    required this.id,
    required this.title,
    required this.description,
    required this.previewSummary,
    required this.icon,
    required this.isEnabled,
  });

  final String id;
  final String title;
  final String description;
  final String previewSummary;
  final IconData icon;
  final bool isEnabled;

  DadSharingPermission copyWith({bool? isEnabled}) {
    return DadSharingPermission(
      id: id,
      title: title,
      description: description,
      previewSummary: previewSummary,
      icon: icon,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }
}

class DadNotificationPreferences {
  const DadNotificationPreferences({
    this.pregnancyUpdates = true,
    this.appointmentReminders = true,
    this.babyDevelopmentUpdates = true,
    this.aiAssistantUpdates = false,
  });

  final bool pregnancyUpdates;
  final bool appointmentReminders;
  final bool babyDevelopmentUpdates;
  final bool aiAssistantUpdates;

  DadNotificationPreferences copyWith({
    bool? pregnancyUpdates,
    bool? appointmentReminders,
    bool? babyDevelopmentUpdates,
    bool? aiAssistantUpdates,
  }) {
    return DadNotificationPreferences(
      pregnancyUpdates: pregnancyUpdates ?? this.pregnancyUpdates,
      appointmentReminders: appointmentReminders ?? this.appointmentReminders,
      babyDevelopmentUpdates:
          babyDevelopmentUpdates ?? this.babyDevelopmentUpdates,
      aiAssistantUpdates: aiAssistantUpdates ?? this.aiAssistantUpdates,
    );
  }
}

class DadProfileState {
  const DadProfileState({
    required this.displayName,
    required this.email,
    required this.phone,
    required this.city,
    this.photoPath,
    required this.connectionStatus,
    required this.partnerName,
    required this.invitationCode,
    required this.invitationLink,
    required this.pregnancyWeek,
    required this.expectedDueDateLabel,
    required this.permissions,
    required this.notifications,
  });

  final String displayName;
  final String email;
  final String phone;
  final String city;
  final String? photoPath;
  final DadConnectionStatus connectionStatus;
  final String partnerName;
  final String invitationCode;
  final String invitationLink;
  final int pregnancyWeek;
  final String expectedDueDateLabel;
  final List<DadSharingPermission> permissions;
  final DadNotificationPreferences notifications;

  double get completionProgress {
    var score = 0;
    const total = 5;
    if (displayName.trim().isNotEmpty) score++;
    if (email.trim().isNotEmpty && !email.contains('placeholder')) score++;
    if (phone.trim().isNotEmpty && phone != 'Not set') score++;
    if (city.trim().isNotEmpty) score++;
    if (photoPath != null && photoPath!.isNotEmpty) score++;
    return (score / total).clamp(0.0, 1.0);
  }

  DadProfileState copyWith({
    String? displayName,
    String? email,
    String? phone,
    String? city,
    String? photoPath,
    bool clearPhoto = false,
    DadConnectionStatus? connectionStatus,
    String? partnerName,
    List<DadSharingPermission>? permissions,
    DadNotificationPreferences? notifications,
  }) {
    return DadProfileState(
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      city: city ?? this.city,
      photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
      connectionStatus: connectionStatus ?? this.connectionStatus,
      partnerName: partnerName ?? this.partnerName,
      invitationCode: invitationCode,
      invitationLink: invitationLink,
      pregnancyWeek: pregnancyWeek,
      expectedDueDateLabel: expectedDueDateLabel,
      permissions: permissions ?? this.permissions,
      notifications: notifications ?? this.notifications,
    );
  }

  factory DadProfileState.initialSample() {
    return const DadProfileState(
      displayName: 'Dad Preview',
      email: 'dad.preview@momcare.example',
      phone: 'Not set',
      city: 'Chennai',
      connectionStatus: DadConnectionStatus.connected,
      partnerName: 'Mom Preview',
      invitationCode: 'MOM-DAD-2480',
      invitationLink: 'https://momcare.app/invite/MOM-DAD-2480',
      pregnancyWeek: 24,
      expectedDueDateLabel: 'Sample Due Date · Week 40',
      notifications: DadNotificationPreferences(),
      permissions: [
        DadSharingPermission(
          id: 'baby_dev',
          title: 'Baby development',
          description: 'Weekly growth highlights and size comparisons.',
          previewSummary: 'Week 24 milestones shared',
          icon: Icons.crib_rounded,
          isEnabled: true,
        ),
        DadSharingPermission(
          id: 'appointments',
          title: 'Appointments',
          description: 'Upcoming clinic visits and schedule reminders.',
          previewSummary: 'Routine Prenatal Checkup shared',
          icon: Icons.calendar_month_rounded,
          isEnabled: true,
        ),
        DadSharingPermission(
          id: 'wellness',
          title: 'Mom\'s wellness updates',
          description: 'General daily wellness and energy summary.',
          previewSummary: 'Daily wellness status shared',
          icon: Icons.favorite_rounded,
          isEnabled: true,
        ),
        DadSharingPermission(
          id: 'mood',
          title: 'Mood updates',
          description: 'Mom\'s shared daily mood check-ins.',
          previewSummary: 'Latest mood: Calm',
          icon: Icons.mood_rounded,
          isEnabled: true,
        ),
        DadSharingPermission(
          id: 'kicks',
          title: 'Kick counter updates',
          description: 'Shared baby movement and kick session summaries.',
          previewSummary: 'Movement summary shared',
          icon: Icons.touch_app_rounded,
          isEnabled: true,
        ),
        DadSharingPermission(
          id: 'health_records',
          title: 'Health records',
          description: 'Shared scan summaries and clinic notes.',
          previewSummary: 'Private unless explicitly shared',
          icon: Icons.medical_information_rounded,
          isEnabled: false,
        ),
        DadSharingPermission(
          id: 'nutrition',
          title: 'Nutrition updates',
          description: 'Daily meal & hydration guidance highlights.',
          previewSummary: 'Hydration & meal preview shared',
          icon: Icons.restaurant_rounded,
          isEnabled: true,
        ),
      ],
    );
  }
}
