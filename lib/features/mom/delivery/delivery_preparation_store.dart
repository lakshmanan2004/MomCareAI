import 'package:flutter/foundation.dart';

import '../../../core/security/account_session_cleanup.dart';

enum DeliveryChecklistSection { hospitalBag, importantDocuments }

class DeliveryChecklistItem {
  const DeliveryChecklistItem({
    required this.id,
    required this.title,
    required this.section,
    this.isCompleted = false,
    this.isSampleData = false,
  });

  final String id;
  final String title;
  final DeliveryChecklistSection section;
  final bool isCompleted;
  final bool isSampleData;

  DeliveryChecklistItem copyWith({
    String? title,
    DeliveryChecklistSection? section,
    bool? isCompleted,
  }) {
    return DeliveryChecklistItem(
      id: id,
      title: title ?? this.title,
      section: section ?? this.section,
      isCompleted: isCompleted ?? this.isCompleted,
      isSampleData: isSampleData,
    );
  }

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'title': title,
    'section': section.name,
    'isCompleted': isCompleted,
  };

  factory DeliveryChecklistItem.fromCareJson(Map<String, dynamic> row) =>
      DeliveryChecklistItem(
        id: row['id'] as String,
        title: row['title'] as String,
        section: DeliveryChecklistSection.values.byName(
          row['section'] as String,
        ),
        isCompleted: row['isCompleted'] as bool,
      );
}

class BirthPlanData {
  const BirthPlanData({
    this.preferredHospital = '',
    this.doctorName = '',
    this.emergencyContactDetails = '',
    this.birthPreferences = '',
    this.additionalNotes = '',
  });

  final String preferredHospital;
  final String doctorName;
  final String emergencyContactDetails;
  final String birthPreferences;
  final String additionalNotes;

  BirthPlanData copyWith({
    String? preferredHospital,
    String? doctorName,
    String? emergencyContactDetails,
    String? birthPreferences,
    String? additionalNotes,
  }) {
    return BirthPlanData(
      preferredHospital: preferredHospital ?? this.preferredHospital,
      doctorName: doctorName ?? this.doctorName,
      emergencyContactDetails:
          emergencyContactDetails ?? this.emergencyContactDetails,
      birthPreferences: birthPreferences ?? this.birthPreferences,
      additionalNotes: additionalNotes ?? this.additionalNotes,
    );
  }

  Map<String, dynamic> toCareJson() => {
    'preferredHospital': preferredHospital,
    'doctorName': doctorName,
    'emergencyContactDetails': emergencyContactDetails,
    'birthPreferences': birthPreferences,
    'additionalNotes': additionalNotes,
  };

  factory BirthPlanData.fromCareJson(Map<String, dynamic> row) => BirthPlanData(
    preferredHospital: row['preferredHospital'] as String,
    doctorName: row['doctorName'] as String,
    emergencyContactDetails: row['emergencyContactDetails'] as String,
    birthPreferences: row['birthPreferences'] as String,
    additionalNotes: row['additionalNotes'] as String,
  );
}

class DeliveryEmergencyContact {
  const DeliveryEmergencyContact({
    required this.id,
    required this.name,
    required this.relationship,
    required this.phoneNumber,
  });

  final String id;
  final String name;
  final String relationship;
  final String phoneNumber;

  DeliveryEmergencyContact copyWith({
    String? name,
    String? relationship,
    String? phoneNumber,
  }) {
    return DeliveryEmergencyContact(
      id: id,
      name: name ?? this.name,
      relationship: relationship ?? this.relationship,
      phoneNumber: phoneNumber ?? this.phoneNumber,
    );
  }

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'name': name,
    'relationship': relationship,
    'phoneNumber': phoneNumber,
  };

  factory DeliveryEmergencyContact.fromCareJson(Map<String, dynamic> row) =>
      DeliveryEmergencyContact(
        id: row['id'] as String,
        name: row['name'] as String,
        relationship: row['relationship'] as String,
        phoneNumber: row['phoneNumber'] as String,
      );
}

List<DeliveryChecklistItem> _defaultDeliveryChecklist() => const [
  // A. Hospital Bag Checklist
  DeliveryChecklistItem(
    id: 'del_hb_1',
    title: "Mom's clothing",
    section: DeliveryChecklistSection.hospitalBag,
    isSampleData: true,
  ),
  DeliveryChecklistItem(
    id: 'del_hb_2',
    title: "Baby's clothing",
    section: DeliveryChecklistSection.hospitalBag,
    isSampleData: true,
  ),
  DeliveryChecklistItem(
    id: 'del_hb_3',
    title: 'Toiletries',
    section: DeliveryChecklistSection.hospitalBag,
    isSampleData: true,
  ),
  DeliveryChecklistItem(
    id: 'del_hb_4',
    title: 'Important documents',
    section: DeliveryChecklistSection.hospitalBag,
    isSampleData: true,
  ),
  DeliveryChecklistItem(
    id: 'del_hb_5',
    title: 'Medical records',
    section: DeliveryChecklistSection.hospitalBag,
    isSampleData: true,
  ),
  DeliveryChecklistItem(
    id: 'del_hb_6',
    title: 'Other essentials',
    section: DeliveryChecklistSection.hospitalBag,
    isSampleData: true,
  ),
  // B. Important Documents
  DeliveryChecklistItem(
    id: 'del_doc_1',
    title: 'Pregnancy medical records',
    section: DeliveryChecklistSection.importantDocuments,
    isSampleData: true,
  ),
  DeliveryChecklistItem(
    id: 'del_doc_2',
    title: 'Scan reports',
    section: DeliveryChecklistSection.importantDocuments,
    isSampleData: true,
  ),
  DeliveryChecklistItem(
    id: 'del_doc_3',
    title: 'Blood test reports',
    section: DeliveryChecklistSection.importantDocuments,
    isSampleData: true,
  ),
  DeliveryChecklistItem(
    id: 'del_doc_4',
    title: 'Hospital registration information',
    section: DeliveryChecklistSection.importantDocuments,
    isSampleData: true,
  ),
  DeliveryChecklistItem(
    id: 'del_doc_5',
    title: 'Identification documents',
    section: DeliveryChecklistSection.importantDocuments,
    isSampleData: true,
  ),
];

/// Session-local store for Delivery Preparation checklists, Birth Plan, and
/// Delivery Emergency Contacts.
class LocalDeliveryPreparationStore extends ChangeNotifier {
  LocalDeliveryPreparationStore()
    : _items = List.of(_defaultDeliveryChecklist());

  static final LocalDeliveryPreparationStore instance = _createInstance();

  static LocalDeliveryPreparationStore _createInstance() {
    final store = LocalDeliveryPreparationStore();
    AccountSessionCleanup.register(store, store.clearForAccountChange);
    return store;
  }

  List<DeliveryChecklistItem> _items;
  BirthPlanData _birthPlan = const BirthPlanData();
  final List<DeliveryEmergencyContact> _contacts = [];
  DateTime? _estimatedDueDate;

  List<DeliveryChecklistItem> get items => List.unmodifiable(_items);
  BirthPlanData get birthPlan => _birthPlan;
  List<DeliveryEmergencyContact> get contacts => List.unmodifiable(_contacts);
  DateTime? get estimatedDueDate => _estimatedDueDate;

  int get completedCount => _items.where((i) => i.isCompleted).length;
  double get progressRatio =>
      _items.isEmpty ? 0.0 : completedCount / _items.length;
  int get progressPercent => (progressRatio * 100).round();

  void setEstimatedDueDate(DateTime? date) {
    _estimatedDueDate = date;
    notifyListeners();
  }

  void toggleItem(String id) {
    final idx = _items.indexWhere((i) => i.id == id);
    if (idx != -1) {
      _items[idx] = _items[idx].copyWith(isCompleted: !_items[idx].isCompleted);
      notifyListeners();
    }
  }

  void addItem({
    required String title,
    required DeliveryChecklistSection section,
  }) {
    _items.add(
      DeliveryChecklistItem(
        id: 'del_custom_${DateTime.now().microsecondsSinceEpoch}',
        title: title,
        section: section,
      ),
    );
    notifyListeners();
  }

  void updateItem(DeliveryChecklistItem updated) {
    final idx = _items.indexWhere((i) => i.id == updated.id);
    if (idx != -1) {
      _items[idx] = updated;
      notifyListeners();
    }
  }

  void deleteItem(String id) {
    _items.removeWhere((i) => i.id == id);
    notifyListeners();
  }

  void updateBirthPlan(BirthPlanData plan) {
    _birthPlan = plan;
    notifyListeners();
  }

  void addEmergencyContact({
    required String name,
    required String relationship,
    required String phoneNumber,
  }) {
    _contacts.add(
      DeliveryEmergencyContact(
        id: 'del_ec_${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        relationship: relationship,
        phoneNumber: phoneNumber,
      ),
    );
    notifyListeners();
  }

  void updateEmergencyContact(DeliveryEmergencyContact updated) {
    final idx = _contacts.indexWhere((c) => c.id == updated.id);
    if (idx != -1) {
      _contacts[idx] = updated;
      notifyListeners();
    }
  }

  void deleteEmergencyContact(String id) {
    _contacts.removeWhere((c) => c.id == id);
    notifyListeners();
  }

  void resetForTest() {
    clearForAccountChange();
  }

  Map<String, dynamic> careSnapshot() => {
    'items': _items.map((e) => e.toCareJson()).toList(),
    'contacts': _contacts.map((e) => e.toCareJson()).toList(),
    'birthPlan': _birthPlan.toCareJson(),
  };

  void restoreCare(Map<String, dynamic> data) {
    _items
      ..clear()
      ..addAll(
        (data['items'] as List).map(
          (row) =>
              DeliveryChecklistItem.fromCareJson(row as Map<String, dynamic>),
        ),
      );
    _contacts
      ..clear()
      ..addAll(
        (data['contacts'] as List).map(
          (row) => DeliveryEmergencyContact.fromCareJson(
            row as Map<String, dynamic>,
          ),
        ),
      );
    _birthPlan = BirthPlanData.fromCareJson(
      data['birthPlan'] as Map<String, dynamic>,
    );
    notifyListeners();
  }

  void clearForAccountChange() {
    _items = List.of(_defaultDeliveryChecklist());
    _birthPlan = const BirthPlanData();
    _contacts.clear();
    _estimatedDueDate = null;
    notifyListeners();
  }
}
