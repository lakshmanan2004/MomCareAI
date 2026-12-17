import 'package:flutter/foundation.dart';

import '../../core/security/account_session_cleanup.dart';

class RecoveryCheckIn {
  const RecoveryCheckIn({
    required this.id,
    required this.recordedAt,
    required this.wellbeing,
    required this.energyLevel,
    required this.sleepQuality,
    required this.mood,
    this.notes = '',
  });

  final String id;
  final DateTime recordedAt;
  final String wellbeing;
  final String energyLevel;
  final String sleepQuality;
  final String mood;
  final String notes;

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'recordedAt': recordedAt.toUtc().toIso8601String(),
    'wellbeing': wellbeing,
    'energyLevel': energyLevel,
    'sleepQuality': sleepQuality,
    'mood': mood,
    'notes': notes,
  };

  factory RecoveryCheckIn.fromCareJson(Map<String, dynamic> row) =>
      RecoveryCheckIn(
        id: row['id'] as String,
        recordedAt: DateTime.parse(row['recordedAt'] as String).toLocal(),
        wellbeing: row['wellbeing'] as String,
        energyLevel: row['energyLevel'] as String,
        sleepQuality: row['sleepQuality'] as String,
        mood: row['mood'] as String,
        notes: row['notes'] as String,
      );
}

class RecoveryJournalEntry {
  const RecoveryJournalEntry({
    required this.id,
    required this.recordedAt,
    required this.title,
    required this.notes,
  });

  final String id;
  final DateTime recordedAt;
  final String title;
  final String notes;

  RecoveryJournalEntry copyWith({
    String? title,
    String? notes,
    DateTime? recordedAt,
  }) {
    return RecoveryJournalEntry(
      id: id,
      recordedAt: recordedAt ?? this.recordedAt,
      title: title ?? this.title,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'recordedAt': recordedAt.toUtc().toIso8601String(),
    'title': title,
    'notes': notes,
  };

  factory RecoveryJournalEntry.fromCareJson(Map<String, dynamic> row) =>
      RecoveryJournalEntry(
        id: row['id'] as String,
        recordedAt: DateTime.parse(row['recordedAt'] as String).toLocal(),
        title: row['title'] as String,
        notes: row['notes'] as String,
      );
}

enum BabyCareType { feeding, diaper, sleep, bathing, general }

class BabyCareRecord {
  const BabyCareRecord({
    required this.id,
    required this.type,
    required this.recordedAt,
    required this.details,
    this.notes = '',
  });

  final String id;
  final BabyCareType type;
  final DateTime recordedAt;
  final String details;
  final String notes;

  BabyCareRecord copyWith({
    BabyCareType? type,
    DateTime? recordedAt,
    String? details,
    String? notes,
  }) {
    return BabyCareRecord(
      id: id,
      type: type ?? this.type,
      recordedAt: recordedAt ?? this.recordedAt,
      details: details ?? this.details,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'type': type.name,
    'recordedAt': recordedAt.toUtc().toIso8601String(),
    'details': details,
    'notes': notes,
  };

  factory BabyCareRecord.fromCareJson(Map<String, dynamic> row) =>
      BabyCareRecord(
        id: row['id'] as String,
        type: BabyCareType.values.byName(row['type'] as String),
        recordedAt: DateTime.parse(row['recordedAt'] as String).toLocal(),
        details: row['details'] as String,
        notes: row['notes'] as String,
      );
}

enum VaccinationStatus { upcoming, completed, skipped }

class VaccinationRecord {
  const VaccinationRecord({
    required this.id,
    required this.vaccineName,
    required this.scheduledDate,
    this.actualDate,
    this.notes = '',
    this.status = VaccinationStatus.upcoming,
    this.isSampleData = false,
  });

  final String id;
  final String vaccineName;
  final DateTime scheduledDate;
  final DateTime? actualDate;
  final String notes;
  final VaccinationStatus status;
  final bool isSampleData;

  VaccinationRecord copyWith({
    String? vaccineName,
    DateTime? scheduledDate,
    DateTime? actualDate,
    bool clearActualDate = false,
    String? notes,
    VaccinationStatus? status,
  }) {
    return VaccinationRecord(
      id: id,
      vaccineName: vaccineName ?? this.vaccineName,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      actualDate: clearActualDate ? null : (actualDate ?? this.actualDate),
      notes: notes ?? this.notes,
      status: status ?? this.status,
      isSampleData: isSampleData,
    );
  }

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'vaccineName': vaccineName,
    'scheduledDate': scheduledDate.toIso8601String().split('T').first,
    'actualDate': actualDate?.toIso8601String().split('T').first,
    'notes': notes,
    'status': status.name,
  };

  factory VaccinationRecord.fromCareJson(Map<String, dynamic> row) =>
      VaccinationRecord(
        id: row['id'] as String,
        vaccineName: row['vaccineName'] as String,
        scheduledDate: DateTime.parse(row['scheduledDate'] as String),
        actualDate: row['actualDate'] == null
            ? null
            : DateTime.parse(row['actualDate'] as String),
        notes: row['notes'] as String,
        status: VaccinationStatus.values.byName(row['status'] as String),
      );
}

List<VaccinationRecord> _defaultSampleVaccinations() {
  final now = DateTime.now();
  return [
    VaccinationRecord(
      id: 'vac_sample_1',
      vaccineName: 'Sample Entry: Newborn Immunization Check',
      scheduledDate: now.add(const Duration(days: 14)),
      notes: 'Confirm exact vaccine names and dates with your pediatrician.',
      status: VaccinationStatus.upcoming,
      isSampleData: true,
    ),
    VaccinationRecord(
      id: 'vac_sample_2',
      vaccineName: 'Sample Entry: 6-Week Pediatric Visit',
      scheduledDate: now.add(const Duration(days: 42)),
      notes: 'Confirm schedule with local immunization guidance.',
      status: VaccinationStatus.upcoming,
      isSampleData: true,
    ),
  ];
}

/// Session-local store for Postpartum Dashboard, Mom Recovery, Baby Care,
/// and Vaccination Tracker.
class LocalPostpartumStore extends ChangeNotifier {
  LocalPostpartumStore()
    : _vaccinations = List.of(_defaultSampleVaccinations());

  static final LocalPostpartumStore instance = _createInstance();

  static LocalPostpartumStore _createInstance() {
    final store = LocalPostpartumStore();
    AccountSessionCleanup.register(store, store.clearForAccountChange);
    return store;
  }

  DateTime? _deliveryDate;
  String _babyName = '';
  DateTime? _babyBirthDate;

  final List<RecoveryCheckIn> _checkIns = [];
  final List<RecoveryJournalEntry> _journalEntries = [];
  final List<BabyCareRecord> _babyCareRecords = [];
  List<VaccinationRecord> _vaccinations;

  DateTime? get deliveryDate => _deliveryDate;
  String get babyName => _babyName;
  DateTime? get babyBirthDate => _babyBirthDate;
  List<RecoveryCheckIn> get checkIns => List.unmodifiable(_checkIns);
  List<RecoveryJournalEntry> get journalEntries =>
      List.unmodifiable(_journalEntries);
  List<BabyCareRecord> get babyCareRecords =>
      List.unmodifiable(_babyCareRecords);
  List<VaccinationRecord> get vaccinations => List.unmodifiable(_vaccinations);

  int? get recoveryDay {
    final d = _deliveryDate;
    if (d == null) return null;
    final now = DateTime.now();
    final diff = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
    return diff < 0 ? null : diff + 1;
  }

  int? get babyAgeDays {
    final b = _babyBirthDate;
    if (b == null) return null;
    final now = DateTime.now();
    final diff = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(b.year, b.month, b.day)).inDays;
    return diff < 0 ? null : diff;
  }

  void removeExamples() {
    _vaccinations.removeWhere((v) => v.isSampleData);
  }

  void setDeliveryDate(DateTime? date) {
    _deliveryDate = date;
    notifyListeners();
  }

  void setBabyInfo({String? name, DateTime? birthDate}) {
    if (name != null) _babyName = name;
    if (birthDate != null) _babyBirthDate = birthDate;
    notifyListeners();
  }

  void addCheckIn(RecoveryCheckIn entry) {
    _checkIns.insert(0, entry);
    notifyListeners();
  }

  void addJournalEntry(RecoveryJournalEntry entry) {
    _journalEntries.insert(0, entry);
    notifyListeners();
  }

  void updateJournalEntry(RecoveryJournalEntry updated) {
    final idx = _journalEntries.indexWhere((e) => e.id == updated.id);
    if (idx != -1) {
      _journalEntries[idx] = updated;
      notifyListeners();
    }
  }

  void deleteJournalEntry(String id) {
    _journalEntries.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  void addBabyCareRecord(BabyCareRecord record) {
    _babyCareRecords.insert(0, record);
    notifyListeners();
  }

  void updateBabyCareRecord(BabyCareRecord updated) {
    final idx = _babyCareRecords.indexWhere((r) => r.id == updated.id);
    if (idx != -1) {
      _babyCareRecords[idx] = updated;
      notifyListeners();
    }
  }

  void deleteBabyCareRecord(String id) {
    _babyCareRecords.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  void addVaccination(VaccinationRecord record) {
    _vaccinations.insert(0, record);
    notifyListeners();
  }

  void updateVaccination(VaccinationRecord updated) {
    final idx = _vaccinations.indexWhere((v) => v.id == updated.id);
    if (idx != -1) {
      _vaccinations[idx] = updated;
      notifyListeners();
    }
  }

  void deleteVaccination(String id) {
    _vaccinations.removeWhere((v) => v.id == id);
    notifyListeners();
  }

  void resetForTest() {
    clearForAccountChange();
  }

  Map<String, dynamic> careSnapshot() => {
    'checkIns': _checkIns.map((e) => e.toCareJson()).toList(),
    'journalEntries': _journalEntries.map((e) => e.toCareJson()).toList(),
    'babyCareRecords': _babyCareRecords.map((e) => e.toCareJson()).toList(),
    'vaccinations': _vaccinations.map((e) => e.toCareJson()).toList(),
    'babyName': _babyName,
  };

  void restoreCare(Map<String, dynamic> data) {
    _checkIns
      ..clear()
      ..addAll(
        (data['checkIns'] as List).map(
          (row) => RecoveryCheckIn.fromCareJson(row as Map<String, dynamic>),
        ),
      );
    _journalEntries
      ..clear()
      ..addAll(
        (data['journalEntries'] as List).map(
          (row) =>
              RecoveryJournalEntry.fromCareJson(row as Map<String, dynamic>),
        ),
      );
    _babyCareRecords
      ..clear()
      ..addAll(
        (data['babyCareRecords'] as List).map(
          (row) => BabyCareRecord.fromCareJson(row as Map<String, dynamic>),
        ),
      );
    _vaccinations
      ..clear()
      ..addAll(
        (data['vaccinations'] as List).map(
          (row) => VaccinationRecord.fromCareJson(row as Map<String, dynamic>),
        ),
      );
    _babyName = data['babyName'] as String;
    notifyListeners();
  }

  void clearForAccountChange() {
    _deliveryDate = null;
    _babyName = '';
    _babyBirthDate = null;
    _checkIns.clear();
    _journalEntries.clear();
    _babyCareRecords.clear();
    _vaccinations = List.of(_defaultSampleVaccinations());
    notifyListeners();
  }
}
