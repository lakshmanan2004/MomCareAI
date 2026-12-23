import 'package:material_ui/material_ui.dart';

import '../../../core/data/backend_models.dart';
import '../../../core/data/pregnancy_calculations.dart';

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
    this.hasUploadedPhoto = false,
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
  final bool hasUploadedPhoto;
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
    if (hasUploadedPhoto || (photoPath != null && photoPath!.isNotEmpty)) {
      score++;
    }
    return (score / total).clamp(0.0, 1.0);
  }

  DadProfileState copyWith({
    String? displayName,
    String? email,
    String? phone,
    String? city,
    String? photoPath,
    bool? hasUploadedPhoto,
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
      hasUploadedPhoto:
          clearPhoto ? false : (hasUploadedPhoto ?? this.hasUploadedPhoto),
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

  factory DadProfileState.empty() {
    return const DadProfileState(
      displayName: '',
      email: '',
      phone: '',
      city: '',
      connectionStatus: DadConnectionStatus.empty,
      partnerName: 'Partner',
      invitationCode: '',
      invitationLink: '',
      pregnancyWeek: 0,
      expectedDueDateLabel: 'Not available',
      permissions: [],
      notifications: DadNotificationPreferences(),
    );
  }

  factory DadProfileState.fromBackend({
    required UserProfileModel user,
    FamilyModel? family,
    PregnancyProfileModel? pregnancy,
    SharingPermissionsModel? sharing,
    bool isPregnancyShared = true,
  }) {
    final DadConnectionStatus connStatus;
    if (family == null) {
      connStatus = DadConnectionStatus.empty;
    } else if (family.status == 'active') {
      connStatus = DadConnectionStatus.connected;
    } else {
      connStatus = DadConnectionStatus.pending;
    }

    int week = 0;
    String dueLabel = family == null
        ? 'Not linked yet'
        : (!isPregnancyShared ? 'Not shared by Mom' : 'Not set yet');
    if (pregnancy != null) {
      final stats = PregnancyCalculations.calculate(
        lastMenstrualPeriod: pregnancy.lastMenstrualPeriod,
        expectedDueDate: pregnancy.expectedDueDate,
      );
      week = stats.currentWeek;
      final edd = stats.expectedDueDate;
      dueLabel =
          '${edd.day.toString().padLeft(2, '0')}/${edd.month.toString().padLeft(2, '0')}/${edd.year}';
    }

    final perms = sharing ?? const SharingPermissionsModel();
    return DadProfileState(
      displayName: user.displayName,
      email: user.email ?? '',
      phone: user.phoneNumber ?? '',
      city: user.city ?? '',
      photoPath: user.profilePhotoUrl,
      hasUploadedPhoto: user.hasProfilePhoto,
      connectionStatus: connStatus,
      partnerName: (family?.partnerName?.trim().isNotEmpty ?? false)
          ? family!.partnerName!.trim()
          : 'Partner',
      invitationCode: family?.familyId ?? '',
      invitationLink: '',
      pregnancyWeek: week,
      expectedDueDateLabel: dueLabel,
      notifications: const DadNotificationPreferences(),
      permissions: [
        DadSharingPermission(
          id: 'pregnancy_profile',
          title: 'Pregnancy Profile',
          description: 'Gestational week, trimester, and expected due date.',
          previewSummary: perms.pregnancyProfile ? 'Shared' : 'Private',
          icon: Icons.pregnant_woman_rounded,
          isEnabled: perms.pregnancyProfile,
        ),
        DadSharingPermission(
          id: 'baby_development',
          title: 'Baby development',
          description: 'Weekly growth highlights and size comparisons.',
          previewSummary: perms.babyDevelopment ? 'Shared' : 'Private',
          icon: Icons.crib_rounded,
          isEnabled: perms.babyDevelopment,
        ),
        DadSharingPermission(
          id: 'appointments',
          title: 'Appointments',
          description: 'Upcoming clinic visits and schedule reminders.',
          previewSummary: perms.appointments ? 'Shared' : 'Private',
          icon: Icons.calendar_month_rounded,
          isEnabled: perms.appointments,
        ),
        DadSharingPermission(
          id: 'mood_updates',
          title: 'Mood updates',
          description: 'Mom\'s shared daily mood check-ins.',
          previewSummary: perms.moodUpdates ? 'Shared' : 'Private',
          icon: Icons.mood_rounded,
          isEnabled: perms.moodUpdates,
        ),
        DadSharingPermission(
          id: 'kick_count',
          title: 'Kick counter',
          description: 'Shared baby movement sessions.',
          previewSummary: perms.kickCount ? 'Shared' : 'Private',
          icon: Icons.touch_app_rounded,
          isEnabled: perms.kickCount,
        ),
        DadSharingPermission(
          id: 'health_records',
          title: 'Health records',
          description: 'Shared medical reports and clinic notes.',
          previewSummary: perms.healthRecords ? 'Shared' : 'Private',
          icon: Icons.medical_information_rounded,
          isEnabled: perms.healthRecords,
        ),
        DadSharingPermission(
          id: 'nutrition_updates',
          title: 'Nutrition updates',
          description: 'Shared daily hydration and meal updates.',
          previewSummary: perms.nutritionUpdates ? 'Shared' : 'Private',
          icon: Icons.restaurant_rounded,
          isEnabled: perms.nutritionUpdates,
        ),
      ],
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
