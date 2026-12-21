String _formatIsoDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

DateTime? _tryParseDate(dynamic value) {
  if (value is DateTime) return value;
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value.trim());
  }
  return null;
}

class UserProfileModel {
  const UserProfileModel({
    required this.uid,
    this.email,
    required this.displayName,
    required this.role,
    this.familyId,
    this.actualDeliveryDate,
    this.hasProfilePhoto = false,
    this.deletionStatus = 'active',
    required this.createdAt,
    required this.updatedAt,
    this.dateOfBirth,
    this.phoneNumber,
    this.profilePhotoUrl,
    this.preferredLanguage,
    this.timezone,
    this.doctorVisitFrequency,
    this.doctorVisitStartDate,
    this.addressLine,
    this.city,
    this.state,
    this.postalCode,
    this.country,
    this.contactName,
    this.relationship,
    this.contactPhone,
    this.emergencyContacts = const <Map<String, dynamic>>[],
  });

  final String uid;
  final String? email;
  final String displayName;
  final String role;
  final String? familyId;
  final bool hasProfilePhoto;
  final DateTime? actualDeliveryDate;
  final String deletionStatus;
  final DateTime createdAt;
  final DateTime updatedAt;

  final DateTime? dateOfBirth;
  final String? phoneNumber;
  final String? profilePhotoUrl;
  final String? preferredLanguage;
  final String? timezone;
  final String? doctorVisitFrequency;
  final DateTime? doctorVisitStartDate;
  final String? addressLine;
  final String? city;
  final String? state;
  final String? postalCode;
  final String? country;
  final String? contactName;
  final String? relationship;
  final String? contactPhone;
  final List<Map<String, dynamic>> emergencyContacts;

  factory UserProfileModel.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return UserProfileModel(
      uid: json['uid'] as String? ?? '',
      email: json['email'] as String?,
      displayName: json['display_name'] as String? ?? '',
      role: json['role'] as String? ?? 'mom',
      familyId: json['family_id'] as String?,
      hasProfilePhoto: json['has_profile_photo'] == true,
      actualDeliveryDate: _pregnancyDate(json['actual_delivery_date']),
      deletionStatus: json['deletion_status'] as String? ?? 'active',
      createdAt: _tryParseDate(json['created_at']) ?? now,
      updatedAt: _tryParseDate(json['updated_at']) ?? now,
      dateOfBirth: _tryParseDate(json['date_of_birth']),
      phoneNumber: json['phone_number'] as String?,
      profilePhotoUrl: json['profile_photo_url'] as String?,
      preferredLanguage: json['preferred_language'] as String?,
      timezone: json['timezone'] as String?,
      doctorVisitFrequency: json['doctor_visit_frequency'] as String?,
      doctorVisitStartDate: _pregnancyDate(json['doctor_visit_start_date']),
      addressLine: json['address_line'] as String?,
      city: json['city'] as String?,
      state: json['state'] as String?,
      postalCode: json['postal_code'] as String?,
      country: json['country'] as String?,
      contactName: json['contact_name'] as String?,
      relationship: json['relationship'] as String?,
      contactPhone: json['contact_phone'] as String?,
      emergencyContacts: (json['emergency_contacts'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false),
    );
  }

  UserProfileModel copyWith({
    String? displayName,
    String? familyId,
    DateTime? dateOfBirth,
    String? phoneNumber,
    String? profilePhotoUrl,
    String? preferredLanguage,
    String? timezone,
    String? doctorVisitFrequency,
    DateTime? doctorVisitStartDate,
    String? addressLine,
    String? city,
    String? state,
    String? postalCode,
    String? country,
    String? contactName,
    String? relationship,
    String? contactPhone,
    List<Map<String, dynamic>>? emergencyContacts,
    DateTime? updatedAt,
  }) {
    return UserProfileModel(
      uid: uid,
      email: email,
      displayName: displayName ?? this.displayName,
      role: role,
      familyId: familyId ?? this.familyId,
      actualDeliveryDate: actualDeliveryDate,
      hasProfilePhoto: hasProfilePhoto,
      deletionStatus: deletionStatus,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      timezone: timezone ?? this.timezone,
      doctorVisitFrequency: doctorVisitFrequency ?? this.doctorVisitFrequency,
      doctorVisitStartDate: doctorVisitStartDate ?? this.doctorVisitStartDate,
      addressLine: addressLine ?? this.addressLine,
      city: city ?? this.city,
      state: state ?? this.state,
      postalCode: postalCode ?? this.postalCode,
      country: country ?? this.country,
      contactName: contactName ?? this.contactName,
      relationship: relationship ?? this.relationship,
      contactPhone: contactPhone ?? this.contactPhone,
      emergencyContacts: emergencyContacts ?? this.emergencyContacts,
    );
  }
}

class UserProfileCreateRequest {
  const UserProfileCreateRequest({
    required this.displayName,
    required this.role,
    this.dateOfBirth,
    this.phoneNumber,
    this.profilePhotoUrl,
    this.preferredLanguage,
    this.timezone,
    this.doctorVisitFrequency,
    this.doctorVisitStartDate,
    this.addressLine,
    this.city,
    this.state,
    this.postalCode,
    this.country,
    this.contactName,
    this.relationship,
    this.contactPhone,
    this.emergencyContacts = const <Map<String, dynamic>>[],
  });

  final String displayName;
  final String role;
  final DateTime? dateOfBirth;
  final String? phoneNumber;
  final String? profilePhotoUrl;
  final String? preferredLanguage;
  final String? timezone;
  final String? doctorVisitFrequency;
  final DateTime? doctorVisitStartDate;
  final String? addressLine;
  final String? city;
  final String? state;
  final String? postalCode;
  final String? country;
  final String? contactName;
  final String? relationship;
  final String? contactPhone;
  final List<Map<String, dynamic>> emergencyContacts;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'display_name': displayName.trim(),
      'role': role,
      if (dateOfBirth != null) 'date_of_birth': _formatIsoDate(dateOfBirth!),
      if (phoneNumber != null) 'phone_number': phoneNumber!.trim(),
      if (profilePhotoUrl != null) 'profile_photo_url': profilePhotoUrl!.trim(),
      if (preferredLanguage != null) 'preferred_language': preferredLanguage,
      if (timezone != null) 'timezone': timezone!.trim(),
      if (doctorVisitFrequency != null) 'doctor_visit_frequency': doctorVisitFrequency,
      if (doctorVisitStartDate != null) 'doctor_visit_start_date': _formatIsoDate(doctorVisitStartDate!),
      if (addressLine != null) 'address_line': addressLine!.trim(),
      if (city != null) 'city': city!.trim(),
      if (state != null) 'state': state!.trim(),
      if (postalCode != null) 'postal_code': postalCode!.trim(),
      if (country != null) 'country': country!.trim(),
      if (contactName != null) 'contact_name': contactName!.trim(),
      if (relationship != null) 'relationship': relationship!.trim(),
      if (contactPhone != null) 'contact_phone': contactPhone!.trim(),
      if (emergencyContacts.isNotEmpty) 'emergency_contacts': emergencyContacts,
    };
  }
}

class UserProfileUpdateRequest {
  const UserProfileUpdateRequest({
    this.displayName,
    this.dateOfBirth,
    this.phoneNumber,
    this.profilePhotoUrl,
    this.preferredLanguage,
    this.timezone,
    this.doctorVisitFrequency,
    this.doctorVisitStartDate,
    this.addressLine,
    this.city,
    this.state,
    this.postalCode,
    this.country,
    this.contactName,
    this.relationship,
    this.contactPhone,
    this.emergencyContacts,
  });

  final String? displayName;
  final DateTime? dateOfBirth;
  final String? phoneNumber;
  final String? profilePhotoUrl;
  final String? preferredLanguage;
  final String? timezone;
  final String? doctorVisitFrequency;
  final DateTime? doctorVisitStartDate;
  final String? addressLine;
  final String? city;
  final String? state;
  final String? postalCode;
  final String? country;
  final String? contactName;
  final String? relationship;
  final String? contactPhone;
  final List<Map<String, dynamic>>? emergencyContacts;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (displayName != null) 'display_name': displayName!.trim(),
      if (dateOfBirth != null) 'date_of_birth': _formatIsoDate(dateOfBirth!),
      if (phoneNumber != null) 'phone_number': phoneNumber!.trim(),
      if (profilePhotoUrl != null) 'profile_photo_url': profilePhotoUrl!.trim(),
      if (preferredLanguage != null) 'preferred_language': preferredLanguage,
      if (timezone != null) 'timezone': timezone!.trim(),
      if (doctorVisitFrequency != null) 'doctor_visit_frequency': doctorVisitFrequency,
      if (doctorVisitStartDate != null) 'doctor_visit_start_date': _formatIsoDate(doctorVisitStartDate!),
      if (addressLine != null) 'address_line': addressLine!.trim(),
      if (city != null) 'city': city!.trim(),
      if (state != null) 'state': state!.trim(),
      if (postalCode != null) 'postal_code': postalCode!.trim(),
      if (country != null) 'country': country!.trim(),
      if (contactName != null) 'contact_name': contactName!.trim(),
      if (relationship != null) 'relationship': relationship!.trim(),
      if (contactPhone != null) 'contact_phone': contactPhone!.trim(),
      if (emergencyContacts != null) 'emergency_contacts': emergencyContacts,
    };
  }
}

class FamilyModel {
  const FamilyModel({
    required this.familyId,
    required this.momUid,
    this.dadUid,
    required this.status,
    required this.createdAt,
    this.ownerUid,
    this.partnerName,
    this.partnerEmail,
    this.partnerPhone,
  });

  final String familyId;
  final String momUid;
  final String? dadUid;
  final String status;
  final DateTime createdAt;
  final String? ownerUid;
  final String? partnerName;
  final String? partnerEmail;
  final String? partnerPhone;

  factory FamilyModel.fromJson(Map<String, dynamic> json) {
    final partner = json['partner_summary'] is Map<String, dynamic>
        ? json['partner_summary'] as Map<String, dynamic>
        : null;
    final rawName = (partner?['display_name'] as String?)?.trim();
    final rawEmail = (partner?['email'] as String?)?.trim();
    final rawPhone = (partner?['phone_number'] as String?)?.trim();
    return FamilyModel(
      familyId: json['family_id'] as String? ?? '',
      momUid: json['mom_uid'] as String? ?? '',
      dadUid: json['dad_uid'] as String?,
      status: json['status'] as String? ?? 'pending',
      createdAt: _tryParseDate(json['created_at']) ?? DateTime.now().toUtc(),
      ownerUid: json['owner_uid'] as String?,
      partnerName: (rawName?.isNotEmpty ?? false) ? rawName : null,
      partnerEmail: (rawEmail?.isNotEmpty ?? false) ? rawEmail : null,
      partnerPhone: (rawPhone?.isNotEmpty ?? false) ? rawPhone : null,
    );
  }
}

class PregnancyProgressModel {
  const PregnancyProgressModel({
    required this.gestationalDays,
    required this.pregnancyWeek,
    required this.remainingDays,
  });

  final int gestationalDays;
  final int pregnancyWeek;
  final int remainingDays;

  factory PregnancyProgressModel.fromJson(Map<String, dynamic> json) {
    return PregnancyProgressModel(
      gestationalDays: (json['gestational_days'] as num?)?.toInt() ?? 0,
      pregnancyWeek: (json['pregnancy_week'] as num?)?.toInt() ?? 0,
      remainingDays: (json['remaining_days'] as num?)?.toInt() ?? 0,
    );
  }
}

DateTime? _pregnancyDate(dynamic value) {
  if (value == null) return null;
  final parsed = _tryParseDate(value);
  if (parsed == null || _formatIsoDate(parsed) != value) {
    throw const FormatException('Please check your pregnancy dates.');
  }
  return parsed;
}

class PregnancyProfileModel {
  const PregnancyProfileModel({
    required this.familyId,
    required this.lastMenstrualPeriod,
    this.dueDateOverride = false,
    this.actualDeliveryDate,
    this.expectedDueDate,
    this.babyNickname,
    required this.createdAt,
    required this.updatedAt,
    required this.progress,
    this.localExtras,
  });

  final String familyId;
  final bool dueDateOverride;
  final DateTime? actualDeliveryDate;
  final DateTime? lastMenstrualPeriod;
  final DateTime? expectedDueDate;
  final String? babyNickname;
  final DateTime createdAt;
  final DateTime updatedAt;
  final PregnancyProgressModel progress;

  /// Private setup details visible to Mom only.
  final PregnancySetupExtras? localExtras;

  factory PregnancyProfileModel.fromJson(
    Map<String, dynamic> json, {
    PregnancySetupExtras? localExtras,
  }) {
    final profileMap = json['profile'] is Map<String, dynamic>
        ? json['profile'] as Map<String, dynamic>
        : json;
    final progressMap =
        profileMap['pregnancy_progress'] as Map<String, dynamic>? ?? const {};
    final now = DateTime.now().toUtc();
    return PregnancyProfileModel(
      actualDeliveryDate: _pregnancyDate(profileMap['actual_delivery_date']),
      dueDateOverride: profileMap['due_date_override'] == true,
      familyId: profileMap['family_id'] as String? ?? '',
      lastMenstrualPeriod: _pregnancyDate(profileMap['last_menstrual_period']),
      expectedDueDate: _pregnancyDate(profileMap['expected_due_date']),
      babyNickname: profileMap['baby_nickname'] as String?,
      createdAt: _tryParseDate(profileMap['created_at']) ?? now,
      updatedAt: _tryParseDate(profileMap['updated_at']) ?? now,
      progress: PregnancyProgressModel.fromJson(progressMap),
      localExtras: profileMap['setup_details'] is Map<String, dynamic>
          ? PregnancySetupExtras.fromJson(
              profileMap['setup_details'] as Map<String, dynamic>,
            )
          : localExtras,
    );
  }
}

class PregnancySetupExtras {
  const PregnancySetupExtras({
    this.pregnancyType,
    this.pregnancyConfirmation,
    this.isFirstPregnancy,
    this.notes,
  });

  final String? pregnancyType;
  factory PregnancySetupExtras.fromJson(Map<String, dynamic> value) =>
      PregnancySetupExtras(
        pregnancyType: value['pregnancy_type'] as String?,
        pregnancyConfirmation: value['pregnancy_confirmation'] as String?,
        isFirstPregnancy: value['is_first_pregnancy'] as bool?,
        notes: value['notes'] as String?,
      );

  Map<String, dynamic> toJson() => {
    'pregnancy_type': ?pregnancyType,
    'pregnancy_confirmation': ?pregnancyConfirmation,
    'is_first_pregnancy': ?isFirstPregnancy,
    'notes': ?notes,
  };

  final String? pregnancyConfirmation;
  final bool? isFirstPregnancy;
  final String? notes;
}

class PregnancyCreateRequest {
  const PregnancyCreateRequest({
    required this.lastMenstrualPeriod,
    this.expectedDueDate,
    this.babyNickname,
    this.localExtras,
  });

  final DateTime? lastMenstrualPeriod;
  final DateTime? expectedDueDate;
  final String? babyNickname;
  final PregnancySetupExtras? localExtras;

  /// Maps Flutter setup selections (LMP or EDD) to backend `PregnancyProfileCreate`.
  factory PregnancyCreateRequest.fromSetupDates({
    DateTime? lmpDate,
    DateTime? expectedDueDate,
    String? babyNickname,
    PregnancySetupExtras? localExtras,
  }) {
    if (lmpDate == null && expectedDueDate == null) {
      throw ArgumentError(
        'Either lmpDate or expectedDueDate must be provided.',
      );
    }
    return PregnancyCreateRequest(
      lastMenstrualPeriod: lmpDate,
      expectedDueDate: expectedDueDate,
      babyNickname: babyNickname,
      localExtras: localExtras,
    );
  }

  Map<String, dynamic> toJson() {
    final trimmedNick = babyNickname?.trim();
    return <String, dynamic>{
      'setup_details': ?localExtras?.toJson(),
      if (lastMenstrualPeriod != null)
        'last_menstrual_period': _formatIsoDate(lastMenstrualPeriod!),
      if (expectedDueDate != null)
        'expected_due_date': _formatIsoDate(expectedDueDate!),
      if (trimmedNick != null && trimmedNick.isNotEmpty)
        'baby_nickname': trimmedNick,
    };
  }
}

class PregnancyUpdateRequest {
  final PregnancySetupExtras? localExtras;
  const PregnancyUpdateRequest({
    this.localExtras,
    this.lastMenstrualPeriod,
    this.expectedDueDate,
    this.babyNickname,
  });

  final DateTime? lastMenstrualPeriod;
  final DateTime? expectedDueDate;
  final String? babyNickname;

  Map<String, dynamic> toJson() {
    final trimmedNick = babyNickname?.trim();
    return <String, dynamic>{
      'setup_details': ?localExtras?.toJson(),
      if (lastMenstrualPeriod != null)
        'last_menstrual_period': _formatIsoDate(lastMenstrualPeriod!),
      if (expectedDueDate != null)
        'expected_due_date': _formatIsoDate(expectedDueDate!),
      'baby_nickname': ?trimmedNick,
    };
  }
}

class SharingPermissionsModel {
  const SharingPermissionsModel({
    this.babyDevelopment = false,
    this.appointments = false,
    this.moodUpdates = false,
    this.kickCount = false,
    this.healthRecords = false,
    this.nutritionUpdates = false,
    this.pregnancyProfile = false,
  });

  final bool babyDevelopment;
  final bool appointments;
  final bool moodUpdates;
  final bool kickCount;
  final bool healthRecords;
  final bool nutritionUpdates;
  final bool pregnancyProfile;

  factory SharingPermissionsModel.fromJson(Map<String, dynamic> json) {
    final map = json['permissions'] is Map<String, dynamic>
        ? json['permissions'] as Map<String, dynamic>
        : json;
    return SharingPermissionsModel(
      babyDevelopment: map['baby_development'] as bool? ?? false,
      appointments: map['appointments'] as bool? ?? false,
      moodUpdates: map['mood_updates'] as bool? ?? false,
      kickCount: map['kick_count'] as bool? ?? false,
      healthRecords: map['health_records'] as bool? ?? false,
      nutritionUpdates: map['nutrition_updates'] as bool? ?? false,
      pregnancyProfile: map['pregnancy_profile'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'baby_development': babyDevelopment,
      'appointments': appointments,
      'mood_updates': moodUpdates,
      'kick_count': kickCount,
      'health_records': healthRecords,
      'nutrition_updates': nutritionUpdates,
      'pregnancy_profile': pregnancyProfile,
    };
  }

  SharingPermissionsModel copyWith({
    bool? babyDevelopment,
    bool? appointments,
    bool? moodUpdates,
    bool? kickCount,
    bool? healthRecords,
    bool? nutritionUpdates,
    bool? pregnancyProfile,
  }) {
    return SharingPermissionsModel(
      babyDevelopment: babyDevelopment ?? this.babyDevelopment,
      appointments: appointments ?? this.appointments,
      moodUpdates: moodUpdates ?? this.moodUpdates,
      kickCount: kickCount ?? this.kickCount,
      healthRecords: healthRecords ?? this.healthRecords,
      nutritionUpdates: nutritionUpdates ?? this.nutritionUpdates,
      pregnancyProfile: pregnancyProfile ?? this.pregnancyProfile,
    );
  }
}
