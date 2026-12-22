import 'package:flutter/foundation.dart';

import '../../../core/security/account_session_cleanup.dart';

enum VitalKind {
  weight,
  bloodPressure,
  bloodSugar,
  heartRate,
  temperature,
  other,
}

enum HealthRecordCategory {
  labReports,
  ultrasoundScanReports,
  prescriptions,
  doctorVisitNotes,
  bloodTestReports,
  otherDocuments,
}

enum HealthEntryType {
  weight,
  bloodPressure,
  bloodSugar,
  heartRate,
  temperature,
  other,
}

enum MealSlot { breakfast, lunch, eveningSnacks, dinner }

enum ExerciseCategory {
  walking,
  prenatalYoga,
  breathingExercises,
  gentleStretching,
  relaxation,
}

enum AppointmentType {
  regularCheckup,
  ultrasoundScan,
  bloodTest,
  specialistConsultation,
  other,
}

enum AppointmentStatus { upcoming, completed, cancelled }

enum AppointmentReminderOption {
  none,
  atTime,
  minutes15,
  minutes30,
  hour1,
  day1,
}

class AppointmentItem {
  const AppointmentItem({
    required this.id,
    required this.doctorName,
    required this.hospitalName,
    required this.dateTime,
    required this.type,
    this.specialization = '',
    this.location = '',
    this.notes = '',
    this.status = AppointmentStatus.upcoming,
    this.reminder = AppointmentReminderOption.minutes30,
  });

  final String id;
  final String doctorName;
  final String hospitalName;
  final String specialization;
  final DateTime dateTime;
  final AppointmentType type;
  final String location;
  final String notes;
  final AppointmentStatus status;
  final AppointmentReminderOption reminder;

  factory AppointmentItem.fromJson(Map<String, dynamic> row) => AppointmentItem(
    id: row['id'] as String,
    doctorName: row['doctor_name'] as String,
    hospitalName: row['hospital_name'] as String,
    specialization: row['specialization'] as String? ?? '',
    dateTime: DateTime.parse(row['date_time'] as String).toLocal(),
    type: AppointmentType.values.byName(row['type'] as String),
    status: AppointmentStatus.values.byName(row['status'] as String),
    location: row['location'] as String? ?? '',
    notes: row['notes'] as String? ?? '',
    reminder: AppointmentReminderOption.values.byName(
      row['reminder'] as String? ?? 'none',
    ),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'doctor_name': doctorName,
    'hospital_name': hospitalName,
    'specialization': specialization,
    'type': type.name,
    'status': status.name,
    'date_time': dateTime.toUtc().toIso8601String(),
    'location': location,
    'notes': notes,
    'reminder': reminder.name,
  };

  DateTime? get reminderAt {
    if (status != AppointmentStatus.upcoming ||
        reminder == AppointmentReminderOption.none) {
      return null;
    }
    final minutes = switch (reminder) {
      AppointmentReminderOption.minutes15 => 15,
      AppointmentReminderOption.minutes30 => 30,
      AppointmentReminderOption.hour1 => 60,
      AppointmentReminderOption.day1 => 1440,
      _ => 0,
    };
    return dateTime.subtract(Duration(minutes: minutes));
  }

  AppointmentItem copyWith({
    String? doctorName,
    String? hospitalName,
    String? specialization,
    DateTime? dateTime,
    AppointmentType? type,
    String? location,
    String? notes,
    AppointmentStatus? status,
    AppointmentReminderOption? reminder,
  }) {
    return AppointmentItem(
      id: id,
      doctorName: doctorName ?? this.doctorName,
      hospitalName: hospitalName ?? this.hospitalName,
      specialization: specialization ?? this.specialization,
      dateTime: dateTime ?? this.dateTime,
      type: type ?? this.type,
      location: location ?? this.location,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      reminder: reminder ?? this.reminder,
    );
  }
}

class MealEntry {
  const MealEntry({
    required this.id,
    required this.slot,
    required this.title,
    required this.mealTime,
    this.notes = '',
    this.isCompleted = true,
  });

  final String id;
  final MealSlot slot;
  final String title;
  final DateTime mealTime;
  final String notes;
  final bool isCompleted;

  MealEntry copyWith({
    MealSlot? slot,
    String? title,
    DateTime? mealTime,
    String? notes,
    bool? isCompleted,
  }) {
    return MealEntry(
      id: id,
      slot: slot ?? this.slot,
      title: title ?? this.title,
      mealTime: mealTime ?? this.mealTime,
      notes: notes ?? this.notes,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'slot': slot.name,
    'title': title,
    'mealTime': mealTime.toUtc().toIso8601String(),
    'notes': notes,
    'isCompleted': isCompleted,
  };

  factory MealEntry.fromCareJson(Map<String, dynamic> row) => MealEntry(
    id: row['id'] as String,
    slot: MealSlot.values.byName(row['slot'] as String),
    title: row['title'] as String,
    mealTime: DateTime.parse(row['mealTime'] as String).toLocal(),
    notes: row['notes'] as String,
    isCompleted: row['isCompleted'] as bool,
  );
}

class WaterIntakeEntry {
  const WaterIntakeEntry({
    required this.id,
    required this.glasses,
    required this.recordedAt,
  });

  final String id;
  final int glasses;
  final DateTime recordedAt;

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'glasses': glasses,
    'recordedAt': recordedAt.toUtc().toIso8601String(),
  };

  factory WaterIntakeEntry.fromCareJson(Map<String, dynamic> row) =>
      WaterIntakeEntry(
        id: row['id'] as String,
        glasses: row['glasses'] as int,
        recordedAt: DateTime.parse(row['recordedAt'] as String).toLocal(),
      );
}

class ExerciseSessionEntry {
  const ExerciseSessionEntry({
    required this.id,
    required this.category,
    required this.activityName,
    required this.durationMinutes,
    required this.completedAt,
    this.notes = '',
  });

  final String id;
  final ExerciseCategory category;
  final String activityName;
  final int durationMinutes;
  final DateTime completedAt;
  final String notes;

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'category': category.name,
    'activityName': activityName,
    'durationMinutes': durationMinutes,
    'completedAt': completedAt.toUtc().toIso8601String(),
    'notes': notes,
  };

  factory ExerciseSessionEntry.fromCareJson(Map<String, dynamic> row) =>
      ExerciseSessionEntry(
        id: row['id'] as String,
        category: ExerciseCategory.values.byName(row['category'] as String),
        activityName: row['activityName'] as String,
        durationMinutes: row['durationMinutes'] as int,
        completedAt: DateTime.parse(row['completedAt'] as String).toLocal(),
        notes: row['notes'] as String,
      );
}

class RecordAttachment {
  const RecordAttachment({
    required this.fileName,
    required this.fileType,
    this.localPath,
    this.bytes,
    this.contentType,
    this.sizeBytes,
    this.storagePath,
  });

  final String fileName;
  final String fileType;
  final String? localPath;
  final Uint8List? bytes;
  final String? contentType;
  final int? sizeBytes;
  final String? storagePath;

  bool get isImage {
    final upper = fileType.toUpperCase();
    return upper == 'IMAGE' ||
        upper == 'JPG' ||
        upper == 'JPEG' ||
        upper == 'PNG' ||
        upper == 'WEBP';
  }

  bool get isRemote => storagePath != null && storagePath!.isNotEmpty;
}

class HealthRecordExtractedValue {
  const HealthRecordExtractedValue({
    required this.label,
    required this.value,
    this.unit = '',
    this.meaning = '',
    this.status = 'info',
  });

  final String label;
  final String value;
  final String unit;
  final String meaning;
  final String status;
}

class HealthRecordFollowUpDate {
  const HealthRecordFollowUpDate({
    required this.date,
    required this.label,
  });

  final DateTime date;
  final String label;
}

class HealthRecordAIAnalysis {
  const HealthRecordAIAnalysis({
    required this.summary,
    this.keyValues = const [],
    this.flagsToDiscuss = const [],
    this.suggestedQuestions = const [],
    this.followUpDates = const [],
    this.mentionedMedications = const [],
    required this.disclaimer,
    this.language = 'en',
    required this.analyzedAt,
    this.hasUrgentWarning = false,
  });

  final String summary;
  final List<HealthRecordExtractedValue> keyValues;
  final List<String> flagsToDiscuss;
  final List<String> suggestedQuestions;
  final List<HealthRecordFollowUpDate> followUpDates;
  final List<String> mentionedMedications;
  final String disclaimer;
  final String language;
  final DateTime analyzedAt;
  final bool hasUrgentWarning;
}

class MedicalRecordItem {
  const MedicalRecordItem({
    required this.id,
    required this.title,
    required this.category,
    required this.recordDate,
    this.doctorOrHospital = '',
    this.description = '',
    this.attachment,
    this.aiAnalysis,
  });

  final String id;
  final String title;
  final HealthRecordCategory category;
  final DateTime recordDate;
  final String doctorOrHospital;
  final String description;
  final RecordAttachment? attachment;
  final HealthRecordAIAnalysis? aiAnalysis;

  MedicalRecordItem copyWith({
    String? title,
    HealthRecordCategory? category,
    DateTime? recordDate,
    String? doctorOrHospital,
    String? description,
    RecordAttachment? attachment,
    bool clearAttachment = false,
    HealthRecordAIAnalysis? aiAnalysis,
    bool clearAiAnalysis = false,
  }) {
    return MedicalRecordItem(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      recordDate: recordDate ?? this.recordDate,
      doctorOrHospital: doctorOrHospital ?? this.doctorOrHospital,
      description: description ?? this.description,
      attachment: clearAttachment ? null : (attachment ?? this.attachment),
      aiAnalysis: clearAiAnalysis ? null : (aiAnalysis ?? this.aiAnalysis),
    );
  }
}

class ManualHealthEntry {
  const ManualHealthEntry({
    required this.id,
    required this.type,
    required this.value,
    required this.unit,
    required this.recordedAt,
    this.notes = '',
  });

  final String id;
  final HealthEntryType type;
  final String value;
  final String unit;
  final DateTime recordedAt;
  final String notes;

  ManualHealthEntry copyWith({
    HealthEntryType? type,
    String? value,
    String? unit,
    DateTime? recordedAt,
    String? notes,
  }) {
    return ManualHealthEntry(
      id: id,
      type: type ?? this.type,
      value: value ?? this.value,
      unit: unit ?? this.unit,
      recordedAt: recordedAt ?? this.recordedAt,
      notes: notes ?? this.notes,
    );
  }
}

class VitalReadingEntry {
  const VitalReadingEntry({
    required this.id,
    required this.kind,
    required this.value,
    required this.unit,
    required this.recordedAt,
    this.notes = '',
  });

  final String id;
  final VitalKind kind;
  final String value;
  final String unit;
  final DateTime recordedAt;
  final String notes;

  VitalReadingEntry copyWith({
    VitalKind? kind,
    String? value,
    String? unit,
    DateTime? recordedAt,
    String? notes,
  }) {
    return VitalReadingEntry(
      id: id,
      kind: kind ?? this.kind,
      value: value ?? this.value,
      unit: unit ?? this.unit,
      recordedAt: recordedAt ?? this.recordedAt,
      notes: notes ?? this.notes,
    );
  }
}

class MoodJournalEntry {
  const MoodJournalEntry({
    required this.id,
    required this.moodId,
    required this.emoji,
    required this.label,
    required this.recordedAt,
    this.notes = '',
  });

  final String id;
  final String moodId;
  final String emoji;
  final String label;
  final DateTime recordedAt;
  final String notes;

  MoodJournalEntry copyWith({
    String? moodId,
    String? emoji,
    String? label,
    DateTime? recordedAt,
    String? notes,
  }) {
    return MoodJournalEntry(
      id: id,
      moodId: moodId ?? this.moodId,
      emoji: emoji ?? this.emoji,
      label: label ?? this.label,
      recordedAt: recordedAt ?? this.recordedAt,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'moodId': moodId,
    'emoji': emoji,
    'label': label,
    'recordedAt': recordedAt.toUtc().toIso8601String(),
    'notes': notes,
  };

  factory MoodJournalEntry.fromCareJson(Map<String, dynamic> row) =>
      MoodJournalEntry(
        id: row['id'] as String,
        moodId: row['moodId'] as String,
        emoji: row['emoji'] as String,
        label: row['label'] as String,
        recordedAt: DateTime.parse(row['recordedAt'] as String).toLocal(),
        notes: row['notes'] as String,
      );
}

class KickSessionRecord {
  const KickSessionRecord({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.kickTimestamps,
  });

  final String id;
  final DateTime startedAt;
  final DateTime endedAt;
  final List<DateTime> kickTimestamps;

  int get kickCount => kickTimestamps.length;

  Duration get duration => endedAt.difference(startedAt);

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'endedAt': endedAt.toUtc().toIso8601String(),
    'kickTimestamps': kickTimestamps
        .map((e) => e.toUtc().toIso8601String())
        .toList(),
  };

  factory KickSessionRecord.fromCareJson(Map<String, dynamic> row) =>
      KickSessionRecord(
        id: row['id'] as String,
        startedAt: DateTime.parse(row['startedAt'] as String).toLocal(),
        endedAt: DateTime.parse(row['endedAt'] as String).toLocal(),
        kickTimestamps: (row['kickTimestamps'] as List)
            .map((e) => DateTime.parse(e as String).toLocal())
            .toList(),
      );
}

class DoctorQuestionItem {
  const DoctorQuestionItem({
    required this.id,
    required this.question,
    required this.createdAt,
    this.doctorAnswer = '',
    this.isAnswered = false,
  });

  final String id;
  final String question;
  final DateTime createdAt;
  final String doctorAnswer;
  final bool isAnswered;

  DoctorQuestionItem copyWith({
    String? question,
    DateTime? createdAt,
    String? doctorAnswer,
    bool? isAnswered,
  }) {
    return DoctorQuestionItem(
      id: id,
      question: question ?? this.question,
      createdAt: createdAt ?? this.createdAt,
      doctorAnswer: doctorAnswer ?? this.doctorAnswer,
      isAnswered: isAnswered ?? this.isAnswered,
    );
  }

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'question': question,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'doctorAnswer': doctorAnswer,
    'isAnswered': isAnswered,
  };

  factory DoctorQuestionItem.fromCareJson(Map<String, dynamic> row) =>
      DoctorQuestionItem(
        id: row['id'] as String,
        question: row['question'] as String,
        createdAt: DateTime.parse(row['createdAt'] as String).toLocal(),
        doctorAnswer: row['doctorAnswer'] as String,
        isAnswered: row['isAnswered'] as bool,
      );
}

/// Session-scoped local store for Pregnancy Vitals, Mood Journal, and Kick
/// Counter sessions. Keeps entered data in memory across screen navigation.
class LocalHealthTrackingStore extends ChangeNotifier {
  LocalHealthTrackingStore();

  static final LocalHealthTrackingStore instance = _createInstance();

  static LocalHealthTrackingStore _createInstance() {
    final store = LocalHealthTrackingStore();
    AccountSessionCleanup.register(store, store.clearForAccountChange);
    return store;
  }

  final List<VitalReadingEntry> _vitalReadings = [];
  final List<MoodJournalEntry> _moodEntries = [];
  final List<KickSessionRecord> _kickSessions = [];
  final List<MedicalRecordItem> _medicalRecords = [];
  final List<ManualHealthEntry> _manualHealthEntries = [];
  final List<MealEntry> _mealEntries = [];
  final List<WaterIntakeEntry> _waterEntries = [];
  final List<ExerciseSessionEntry> _exerciseSessions = [];
  final List<AppointmentItem> _appointments = [];
  final List<DoctorQuestionItem> _doctorQuestions = [];
  int _accountGeneration = 0;
  int _waterTargetGlasses = 8;
  AppointmentReminderOption _defaultAppointmentReminder =
      AppointmentReminderOption.minutes30;

  DateTime? _activeKickSessionStart;
  List<DateTime> _activeKickTimestamps = [];

  List<VitalReadingEntry> get vitalReadings =>
      List.unmodifiable(_vitalReadings);
  int get accountGeneration => _accountGeneration;
  List<MoodJournalEntry> get moodEntries => List.unmodifiable(_moodEntries);
  List<KickSessionRecord> get kickSessions => List.unmodifiable(_kickSessions);
  List<MedicalRecordItem> get medicalRecords =>
      List.unmodifiable(_medicalRecords);
  List<ManualHealthEntry> get manualHealthEntries =>
      List.unmodifiable(_manualHealthEntries);
  List<MealEntry> get mealEntries => List.unmodifiable(_mealEntries);
  List<WaterIntakeEntry> get waterEntries => List.unmodifiable(_waterEntries);
  List<ExerciseSessionEntry> get exerciseSessions =>
      List.unmodifiable(_exerciseSessions);
  List<AppointmentItem> get appointments => List.unmodifiable(_appointments);
  List<DoctorQuestionItem> get doctorQuestions =>
      List.unmodifiable(_doctorQuestions);
  int get pendingDoctorQuestionsCount =>
      _doctorQuestions.where((q) => !q.isAnswered).length;
  int get waterTargetGlasses => _waterTargetGlasses;
  AppointmentReminderOption get defaultAppointmentReminder =>
      _defaultAppointmentReminder;

  AppointmentItem? get nearestUpcomingAppointment {
    final now = DateTime.now();
    final upcoming =
        _appointments
            .where(
              (a) =>
                  a.status == AppointmentStatus.upcoming &&
                  !a.dateTime.isBefore(now),
            )
            .toList()
          ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    return upcoming.isEmpty ? null : upcoming.first;
  }

  int get todayWaterTotalGlasses {
    final now = DateTime.now();
    return _waterEntries
        .where(
          (e) =>
              e.recordedAt.year == now.year &&
              e.recordedAt.month == now.month &&
              e.recordedAt.day == now.day,
        )
        .fold<int>(0, (sum, e) => sum + e.glasses);
  }

  bool get hasActiveKickSession => _activeKickSessionStart != null;
  DateTime? get activeKickSessionStart => _activeKickSessionStart;
  List<DateTime> get activeKickTimestamps =>
      List.unmodifiable(_activeKickTimestamps);
  int get activeKickCount => _activeKickTimestamps.length;

  void addVitalReading(VitalReadingEntry entry) {
    _vitalReadings.insert(0, entry);
    notifyListeners();
  }

  void updateVitalReading(VitalReadingEntry updated) {
    final index = _vitalReadings.indexWhere((e) => e.id == updated.id);
    if (index != -1) {
      _vitalReadings[index] = updated;
      notifyListeners();
    }
  }

  void deleteVitalReading(String id) {
    _vitalReadings.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  void addMoodEntry(MoodJournalEntry entry) {
    _moodEntries.insert(0, entry);
    notifyListeners();
  }

  void updateMoodEntry(MoodJournalEntry updated) {
    final index = _moodEntries.indexWhere((e) => e.id == updated.id);
    if (index != -1) {
      _moodEntries[index] = updated;
      notifyListeners();
    }
  }

  void deleteMoodEntry(String id) {
    _moodEntries.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  void startKickSession() {
    _activeKickSessionStart = DateTime.now();
    _activeKickTimestamps = [];
    notifyListeners();
  }

  void recordKick() {
    final now = DateTime.now();
    _activeKickSessionStart ??= now;
    _activeKickTimestamps = [..._activeKickTimestamps, now];
    notifyListeners();
  }

  void endKickSession() {
    final start = _activeKickSessionStart;
    if (start == null) return;
    final end = DateTime.now();
    _kickSessions.insert(
      0,
      KickSessionRecord(
        id: 'kick_${end.microsecondsSinceEpoch}',
        startedAt: start,
        endedAt: end,
        kickTimestamps: List<DateTime>.from(_activeKickTimestamps),
      ),
    );
    _activeKickSessionStart = null;
    _activeKickTimestamps = [];
    notifyListeners();
  }

  void resetActiveKickSession() {
    _activeKickSessionStart = null;
    _activeKickTimestamps = [];
    notifyListeners();
  }

  void addMedicalRecord(MedicalRecordItem record) {
    _medicalRecords.insert(0, record);
    notifyListeners();
  }

  void updateMedicalRecord(MedicalRecordItem updated) {
    final index = _medicalRecords.indexWhere((e) => e.id == updated.id);
    if (index != -1) {
      _medicalRecords[index] = updated;
      notifyListeners();
    }
  }

  void deleteMedicalRecord(String id) {
    _medicalRecords.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  void replaceMedicalRecords(Iterable<MedicalRecordItem> records) {
    _medicalRecords
      ..clear()
      ..addAll(records);
    notifyListeners();
  }

  void replaceVitalReadings(Iterable<VitalReadingEntry> readings) {
    _vitalReadings
      ..clear()
      ..addAll(readings);
    notifyListeners();
  }

  void addManualHealthEntry(ManualHealthEntry entry) {
    _manualHealthEntries.insert(0, entry);
    notifyListeners();
  }

  void updateManualHealthEntry(ManualHealthEntry updated) {
    final index = _manualHealthEntries.indexWhere((e) => e.id == updated.id);
    if (index != -1) {
      _manualHealthEntries[index] = updated;
      notifyListeners();
    }
  }

  void deleteManualHealthEntry(String id) {
    _manualHealthEntries.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  void addMealEntry(MealEntry entry) {
    _mealEntries.insert(0, entry);
    notifyListeners();
  }

  void updateMealEntry(MealEntry updated) {
    final index = _mealEntries.indexWhere((e) => e.id == updated.id);
    if (index != -1) {
      _mealEntries[index] = updated;
      notifyListeners();
    }
  }

  void deleteMealEntry(String id) {
    _mealEntries.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  void setWaterTargetGlasses(int targetGlasses) {
    if (targetGlasses <= 0) return;
    _waterTargetGlasses = targetGlasses;
    notifyListeners();
  }

  void addWaterEntry([int glasses = 1]) {
    if (glasses <= 0) return;
    final now = DateTime.now();
    _waterEntries.insert(
      0,
      WaterIntakeEntry(
        id: 'water_${now.microsecondsSinceEpoch}',
        glasses: glasses,
        recordedAt: now,
      ),
    );
    notifyListeners();
  }

  void removeWaterEntry(String id) {
    _waterEntries.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  void undoLastWaterEntry() {
    if (_waterEntries.isEmpty) return;
    _waterEntries.removeAt(0);
    notifyListeners();
  }

  void resetTodayWater() {
    final now = DateTime.now();
    _waterEntries.removeWhere(
      (e) =>
          e.recordedAt.year == now.year &&
          e.recordedAt.month == now.month &&
          e.recordedAt.day == now.day,
    );
    notifyListeners();
  }

  void addExerciseSession(ExerciseSessionEntry session) {
    _exerciseSessions.insert(0, session);
    notifyListeners();
  }

  void deleteExerciseSession(String id) {
    _exerciseSessions.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  void setDefaultAppointmentReminder(AppointmentReminderOption option) {
    _defaultAppointmentReminder = option;
    notifyListeners();
  }

  void replaceAppointments(List<AppointmentItem> values) {
    _appointments
      ..clear()
      ..addAll(values);
    notifyListeners();
  }

  void addAppointment(AppointmentItem item) {
    _appointments.insert(0, item);
    notifyListeners();
  }

  void updateAppointment(AppointmentItem updated) {
    final index = _appointments.indexWhere((a) => a.id == updated.id);
    if (index != -1) {
      _appointments[index] = updated;
      notifyListeners();
    }
  }

  void rescheduleAppointment(String id, DateTime newDateTime) {
    final index = _appointments.indexWhere((a) => a.id == id);
    if (index != -1) {
      _appointments[index] = _appointments[index].copyWith(
        dateTime: newDateTime,
        status: AppointmentStatus.upcoming,
      );
      notifyListeners();
    }
  }

  void cancelAppointment(String id) {
    final index = _appointments.indexWhere((a) => a.id == id);
    if (index != -1) {
      _appointments[index] = _appointments[index].copyWith(
        status: AppointmentStatus.cancelled,
      );
      notifyListeners();
    }
  }

  void addDoctorQuestion(String question, {String doctorAnswer = ''}) {
    _doctorQuestions.insert(
      0,
      DoctorQuestionItem(
        id: 'dq_${DateTime.now().microsecondsSinceEpoch}',
        question: question,
        createdAt: DateTime.now(),
        doctorAnswer: doctorAnswer,
      ),
    );
    notifyListeners();
  }

  void updateDoctorQuestion(DoctorQuestionItem updated) {
    final idx = _doctorQuestions.indexWhere((q) => q.id == updated.id);
    if (idx != -1) {
      _doctorQuestions[idx] = updated;
      notifyListeners();
    }
  }

  void toggleDoctorQuestionAnswered(String id) {
    final idx = _doctorQuestions.indexWhere((q) => q.id == id);
    if (idx != -1) {
      _doctorQuestions[idx] = _doctorQuestions[idx].copyWith(
        isAnswered: !_doctorQuestions[idx].isAnswered,
      );
      notifyListeners();
    }
  }

  void deleteDoctorQuestion(String id) {
    _doctorQuestions.removeWhere((q) => q.id == id);
    notifyListeners();
  }

  void clearAllForTest() {
    clearForAccountChange();
  }

  /// Removes all in-memory health data before another account can use the app.
  /// This is intentionally separate from backend persistence: the backend is
  /// the source of truth and a failed reload must never expose this store's
  /// previous user's data.
  Map<String, dynamic> careSnapshot() => {
    'mealEntries': _mealEntries.map((e) => e.toCareJson()).toList(),
    'waterEntries': _waterEntries.map((e) => e.toCareJson()).toList(),
    'exerciseSessions': _exerciseSessions.map((e) => e.toCareJson()).toList(),
    'moodEntries': _moodEntries.map((e) => e.toCareJson()).toList(),
    'kickSessions': _kickSessions.map((e) => e.toCareJson()).toList(),
    'doctorQuestions': _doctorQuestions.map((e) => e.toCareJson()).toList(),
    'waterTarget': _waterTargetGlasses,
    'defaultReminder': _defaultAppointmentReminder.name,
  };

  void restoreCare(Map<String, dynamic> data) {
    _mealEntries
      ..clear()
      ..addAll(
        (data['mealEntries'] as List).map(
          (row) => MealEntry.fromCareJson(row as Map<String, dynamic>),
        ),
      );
    _waterEntries
      ..clear()
      ..addAll(
        (data['waterEntries'] as List).map(
          (row) => WaterIntakeEntry.fromCareJson(row as Map<String, dynamic>),
        ),
      );
    _exerciseSessions
      ..clear()
      ..addAll(
        (data['exerciseSessions'] as List).map(
          (row) =>
              ExerciseSessionEntry.fromCareJson(row as Map<String, dynamic>),
        ),
      );
    _moodEntries
      ..clear()
      ..addAll(
        (data['moodEntries'] as List).map(
          (row) => MoodJournalEntry.fromCareJson(row as Map<String, dynamic>),
        ),
      );
    _kickSessions
      ..clear()
      ..addAll(
        (data['kickSessions'] as List).map(
          (row) => KickSessionRecord.fromCareJson(row as Map<String, dynamic>),
        ),
      );
    _doctorQuestions
      ..clear()
      ..addAll(
        (data['doctorQuestions'] as List).map(
          (row) => DoctorQuestionItem.fromCareJson(row as Map<String, dynamic>),
        ),
      );
    _waterTargetGlasses = data['waterTarget'] as int;
    _defaultAppointmentReminder = AppointmentReminderOption.values.byName(
      data['defaultReminder'] as String,
    );
    notifyListeners();
  }

  void clearForAccountChange() {
    // Invalidate any health request that started under the previous account.
    // A screen must compare its captured generation before applying a result.
    _accountGeneration++;
    _vitalReadings.clear();
    _moodEntries.clear();
    _kickSessions.clear();
    _medicalRecords.clear();
    _manualHealthEntries.clear();
    _mealEntries.clear();
    _waterEntries.clear();
    _exerciseSessions.clear();
    _appointments.clear();
    _doctorQuestions.clear();
    _waterTargetGlasses = 8;
    _defaultAppointmentReminder = AppointmentReminderOption.minutes30;
    _activeKickSessionStart = null;
    _activeKickTimestamps = [];
    notifyListeners();
  }
}
