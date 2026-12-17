import 'package:flutter/foundation.dart';

import '../../../core/security/account_session_cleanup.dart';

import 'family_linking_models.dart';

class FamilySharingPermissions {
  const FamilySharingPermissions({
    this.babyDevelopment = true,
    this.pregnancyProgress = true,
    this.appointments = true,
    this.healthRecords = false,
    this.moodUpdates = true,
    this.kickCounter = true,
    this.nutritionUpdates = true,
    this.wellnessActivities = true,
  });

  final bool babyDevelopment;
  final bool pregnancyProgress;
  final bool appointments;
  final bool healthRecords;
  final bool moodUpdates;
  final bool kickCounter;
  final bool nutritionUpdates;
  final bool wellnessActivities;

  int get enabledCount => [
    babyDevelopment,
    pregnancyProgress,
    appointments,
    healthRecords,
    moodUpdates,
    kickCounter,
    nutritionUpdates,
    wellnessActivities,
  ].where((v) => v).length;

  int get totalCount => 8;

  FamilySharingPermissions copyWith({
    bool? babyDevelopment,
    bool? pregnancyProgress,
    bool? appointments,
    bool? healthRecords,
    bool? moodUpdates,
    bool? kickCounter,
    bool? nutritionUpdates,
    bool? wellnessActivities,
  }) {
    return FamilySharingPermissions(
      babyDevelopment: babyDevelopment ?? this.babyDevelopment,
      pregnancyProgress: pregnancyProgress ?? this.pregnancyProgress,
      appointments: appointments ?? this.appointments,
      healthRecords: healthRecords ?? this.healthRecords,
      moodUpdates: moodUpdates ?? this.moodUpdates,
      kickCounter: kickCounter ?? this.kickCounter,
      nutritionUpdates: nutritionUpdates ?? this.nutritionUpdates,
      wellnessActivities: wellnessActivities ?? this.wellnessActivities,
    );
  }
}

/// Session-local store for Family Sharing permissions and partner preview.
class LocalFamilySharingStore extends ChangeNotifier {
  LocalFamilySharingStore();

  static final LocalFamilySharingStore instance = _createInstance();

  static LocalFamilySharingStore _createInstance() {
    final store = LocalFamilySharingStore();
    AccountSessionCleanup.register(store, store.clearForAccountChange);
    return store;
  }

  FamilyInvitationState _invitation = const FamilyInvitationState();
  FamilySharingPermissions _permissions = const FamilySharingPermissions();

  FamilyInvitationState get invitation => _invitation;
  FamilySharingPermissions get permissions => _permissions;

  void setInvitation(FamilyInvitationState state) {
    _invitation = state;
    notifyListeners();
  }

  void updatePermissions(FamilySharingPermissions updated) {
    _permissions = updated;
    notifyListeners();
  }

  void resetPermissions() {
    _permissions = const FamilySharingPermissions();
    notifyListeners();
  }

  void clearAllForTest() {
    clearForAccountChange();
  }

  void clearForAccountChange() {
    _invitation = const FamilyInvitationState();
    _permissions = const FamilySharingPermissions();
    notifyListeners();
  }
}
