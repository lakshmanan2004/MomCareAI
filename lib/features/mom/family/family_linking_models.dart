enum PartnerRelationship { husband, partner, other }

enum MockInvitationStatus { none, pending, accepted, expired }

class FamilyInvitationState {
  const FamilyInvitationState({
    this.partnerName,
    this.partnerEmail,
    this.relationship,
    this.status = MockInvitationStatus.none,
  });

  final String? partnerName;
  final String? partnerEmail;
  final PartnerRelationship? relationship;
  final MockInvitationStatus status;

  bool get isConnected => status == MockInvitationStatus.accepted;

  FamilyInvitationState copyWith({
    String? partnerName,
    String? partnerEmail,
    PartnerRelationship? relationship,
    MockInvitationStatus? status,
  }) {
    return FamilyInvitationState(
      partnerName: partnerName ?? this.partnerName,
      partnerEmail: partnerEmail ?? this.partnerEmail,
      relationship: relationship ?? this.relationship,
      status: status ?? this.status,
    );
  }
}

class FamilySharingPreviewSettings {
  const FamilySharingPreviewSettings({
    this.babyDevelopment = true,
    this.appointments = true,
    this.healthRecords = false,
    this.moodUpdates = true,
    this.kickCounter = true,
    this.nutritionUpdates = true,
  });

  final bool babyDevelopment;
  final bool appointments;
  final bool healthRecords;
  final bool moodUpdates;
  final bool kickCounter;
  final bool nutritionUpdates;

  FamilySharingPreviewSettings copyWith({
    bool? babyDevelopment,
    bool? appointments,
    bool? healthRecords,
    bool? moodUpdates,
    bool? kickCounter,
    bool? nutritionUpdates,
  }) {
    return FamilySharingPreviewSettings(
      babyDevelopment: babyDevelopment ?? this.babyDevelopment,
      appointments: appointments ?? this.appointments,
      healthRecords: healthRecords ?? this.healthRecords,
      moodUpdates: moodUpdates ?? this.moodUpdates,
      kickCounter: kickCounter ?? this.kickCounter,
      nutritionUpdates: nutritionUpdates ?? this.nutritionUpdates,
    );
  }
}
