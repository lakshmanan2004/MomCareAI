import '../../../core/data/pregnancy_calculations.dart';

enum MomProfileLoadStatus { loading, ready, empty, error }

enum MomAppLanguage { english, tamil }

enum DoctorVisitFrequency { none, weekly, monthly }

class MomPersonalInfo {
  const MomPersonalInfo({
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    this.dateOfBirth,
    this.address,
    this.city,
    this.state,
    this.postalCode,
    this.country,
    this.pregnancyType,
    this.photoUrl,
  });

  final String fullName;
  final String email;
  final String phoneNumber;
  final DateTime? dateOfBirth;
  final String? address;
  final String? city;
  final String? state;
  final String? postalCode;
  final String? country;
  final String? pregnancyType;
  final String? photoUrl;

  int? get ageYears {
    if (dateOfBirth == null) return null;
    final now = DateTime.now();
    var age = now.year - dateOfBirth!.year;
    if (now.month < dateOfBirth!.month ||
        (now.month == dateOfBirth!.month && now.day < dateOfBirth!.day)) {
      age--;
    }
    return age >= 0 ? age : null;
  }

  MomPersonalInfo copyWith({
    String? fullName,
    String? email,
    String? phoneNumber,
    DateTime? dateOfBirth,
    String? address,
    String? city,
    String? state,
    String? postalCode,
    String? country,
    String? pregnancyType,
    String? photoUrl,
  }) {
    return MomPersonalInfo(
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      address: address ?? this.address,
      city: city ?? this.city,
      state: state ?? this.state,
      postalCode: postalCode ?? this.postalCode,
      country: country ?? this.country,
      pregnancyType: pregnancyType ?? this.pregnancyType,
      photoUrl: photoUrl ?? this.photoUrl,
    );
  }
}

class MomPregnancyInfo {
  const MomPregnancyInfo({
    this.lmpDate,
    this.dueDate,
    this.pregnancyType = 'First pregnancy',
    this.pregnancyStatus = 'Active pregnancy',
    this.isFirstPregnancy = true,
    this.previousPregnanciesCount = 0,
    this.notes,
    this.isDoctorProvidedDueDate = false,
  });

  final DateTime? lmpDate;
  final DateTime? dueDate;
  final String pregnancyType;
  final String pregnancyStatus;
  final bool isFirstPregnancy;
  final int previousPregnanciesCount;
  final String? notes;
  final bool isDoctorProvidedDueDate;

  /// Calculates estimated due date from LMP (+280 days / 40 weeks).
  static DateTime dueDateFromLmp(DateTime lmp) {
    return PregnancyCalculations.shift(lmp, 280);
  }

  /// Calculates LMP from estimated due date (-280 days).
  static DateTime lmpFromDueDate(DateTime dueDate) {
    return PregnancyCalculations.shift(dueDate, -280);
  }

  int? currentWeek({DateTime? referenceDate}) {
    if (lmpDate == null && dueDate == null) return null;
    return PregnancyCalculations.calculate(lastMenstrualPeriod: lmpDate,
      expectedDueDate: dueDate, referenceDate: referenceDate).currentWeek;
  }

  String? trimesterLabel({DateTime? referenceDate}) {
    final week = currentWeek(referenceDate: referenceDate);
    if (week == null) return null;
    if (week <= 13) return '1st Trimester';
    if (week <= 27) return '2nd Trimester';
    return '3rd Trimester';
  }

  MomPregnancyInfo copyWith({
    DateTime? lmpDate,
    DateTime? dueDate,
    String? pregnancyType,
    String? pregnancyStatus,
    bool? isFirstPregnancy,
    int? previousPregnanciesCount,
    String? notes,
    bool? isDoctorProvidedDueDate,
  }) {
    return MomPregnancyInfo(
      lmpDate: lmpDate ?? this.lmpDate,
      dueDate: dueDate ?? this.dueDate,
      pregnancyType: pregnancyType ?? this.pregnancyType,
      pregnancyStatus: pregnancyStatus ?? this.pregnancyStatus,
      isFirstPregnancy: isFirstPregnancy ?? this.isFirstPregnancy,
      previousPregnanciesCount:
          previousPregnanciesCount ?? this.previousPregnanciesCount,
      notes: notes ?? this.notes,
      isDoctorProvidedDueDate:
          isDoctorProvidedDueDate ?? this.isDoctorProvidedDueDate,
    );
  }
}

class MomSharingPreferences {
  const MomSharingPreferences({
    this.partnerName,
    this.partnerPhone,
    this.isPartnerLinked = false,
    this.shareMood = true,
    this.shareKickCounts = true,
    this.shareAppointments = true,
    this.shareMedicalReports = false,
  });

  final String? partnerName;
  final String? partnerPhone;
  final bool isPartnerLinked;
  final bool shareMood;
  final bool shareKickCounts;
  final bool shareAppointments;
  final bool shareMedicalReports;

  MomSharingPreferences copyWith({
    String? partnerName,
    String? partnerPhone,
    bool? isPartnerLinked,
    bool? shareMood,
    bool? shareKickCounts,
    bool? shareAppointments,
    bool? shareMedicalReports,
  }) {
    return MomSharingPreferences(
      partnerName: partnerName ?? this.partnerName,
      partnerPhone: partnerPhone ?? this.partnerPhone,
      isPartnerLinked: isPartnerLinked ?? this.isPartnerLinked,
      shareMood: shareMood ?? this.shareMood,
      shareKickCounts: shareKickCounts ?? this.shareKickCounts,
      shareAppointments: shareAppointments ?? this.shareAppointments,
      shareMedicalReports: shareMedicalReports ?? this.shareMedicalReports,
    );
  }
}

class MomAppPreferences {
  const MomAppPreferences({
    this.language = MomAppLanguage.english,
    this.medicineReminders = true,
    this.weeklyBabyUpdates = true,
    this.quietHoursEnabled = false,
    this.timezone = 'Asia/Kolkata',
    this.doctorVisitFrequency = DoctorVisitFrequency.none,
    this.doctorVisitStartDate,
  });

  final MomAppLanguage language;
  final bool medicineReminders;
  final bool weeklyBabyUpdates;
  final bool quietHoursEnabled;
  final String timezone;
  final DoctorVisitFrequency doctorVisitFrequency;
  final DateTime? doctorVisitStartDate;

  MomAppPreferences copyWith({
    MomAppLanguage? language,
    bool? medicineReminders,
    bool? weeklyBabyUpdates,
    bool? quietHoursEnabled,
    String? timezone,
    DoctorVisitFrequency? doctorVisitFrequency,
    DateTime? doctorVisitStartDate,
  }) {
    return MomAppPreferences(
      language: language ?? this.language,
      medicineReminders: medicineReminders ?? this.medicineReminders,
      weeklyBabyUpdates: weeklyBabyUpdates ?? this.weeklyBabyUpdates,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      timezone: timezone ?? this.timezone,
      doctorVisitFrequency: doctorVisitFrequency ?? this.doctorVisitFrequency,
      doctorVisitStartDate: doctorVisitStartDate ?? this.doctorVisitStartDate,
    );
  }
}

class MomEmergencyContact {
  const MomEmergencyContact({
    required this.id,
    required this.name,
    required this.role,
    required this.phoneNumber,
    this.isClinic = false,
  });

  final String id;
  final String name;
  final String role;
  final String phoneNumber;
  final bool isClinic;
}

class MomProfileData {
  const MomProfileData({
    required this.personalInfo,
    required this.pregnancyInfo,
    required this.sharing,
    required this.preferences,
    required this.emergencyContacts,
    required this.isSampleData,
    this.profileCompletedAt,
  });

  final MomPersonalInfo personalInfo;
  final MomPregnancyInfo pregnancyInfo;
  final MomSharingPreferences sharing;
  final MomAppPreferences preferences;
  final List<MomEmergencyContact> emergencyContacts;
  final bool isSampleData;
  final DateTime? profileCompletedAt;

  MomProfileData copyWith({
    MomPersonalInfo? personalInfo,
    MomPregnancyInfo? pregnancyInfo,
    MomSharingPreferences? sharing,
    MomAppPreferences? preferences,
    List<MomEmergencyContact>? emergencyContacts,
    bool? isSampleData,
    DateTime? profileCompletedAt,
  }) {
    return MomProfileData(
      personalInfo: personalInfo ?? this.personalInfo,
      pregnancyInfo: pregnancyInfo ?? this.pregnancyInfo,
      sharing: sharing ?? this.sharing,
      preferences: preferences ?? this.preferences,
      emergencyContacts: emergencyContacts ?? this.emergencyContacts,
      isSampleData: isSampleData ?? this.isSampleData,
      profileCompletedAt: profileCompletedAt ?? this.profileCompletedAt,
    );
  }
}
