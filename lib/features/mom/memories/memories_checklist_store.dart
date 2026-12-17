import 'package:flutter/foundation.dart';

import '../../../core/security/account_session_cleanup.dart';

enum MemoryCategory {
  pregnancyMilestone,
  babyMovement,
  doctorVisit,
  specialMoment,
  personalJournal,
  other,
}

class MemoryPhoto {
  const MemoryPhoto({
    required this.id,
    required this.fileName,
    this.localPath,
    this.bytes,
  });

  final String id;
  final String fileName;
  final String? localPath;
  final Uint8List? bytes;

  Map<String, dynamic> toCareJson() => {'id': id, 'fileName': fileName};

  factory MemoryPhoto.fromCareJson(Map<String, dynamic> row) =>
      MemoryPhoto(id: row['id'] as String, fileName: row['fileName'] as String);
}

class PregnancyMemoryItem {
  const PregnancyMemoryItem({
    required this.id,
    required this.title,
    required this.date,
    required this.category,
    this.description = '',
    this.photos = const [],
    this.isSampleData = false,
  });

  final String id;
  final String title;
  final DateTime date;
  final MemoryCategory category;
  final String description;
  final List<MemoryPhoto> photos;
  final bool isSampleData;

  PregnancyMemoryItem copyWith({
    String? title,
    DateTime? date,
    MemoryCategory? category,
    String? description,
    List<MemoryPhoto>? photos,
  }) {
    return PregnancyMemoryItem(
      id: id,
      title: title ?? this.title,
      date: date ?? this.date,
      category: category ?? this.category,
      description: description ?? this.description,
      photos: photos ?? this.photos,
      isSampleData: isSampleData,
    );
  }

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'title': title,
    'date': date.toIso8601String().split('T').first,
    'category': category.name,
    'description': description,
    'photos': photos.map((e) => e.toCareJson()).toList(),
  };

  factory PregnancyMemoryItem.fromCareJson(Map<String, dynamic> row) =>
      PregnancyMemoryItem(
        id: row['id'] as String,
        title: row['title'] as String,
        date: DateTime.parse(row['date'] as String),
        category: MemoryCategory.values.byName(row['category'] as String),
        description: row['description'] as String,
        photos: (row['photos'] as List)
            .map((e) => MemoryPhoto.fromCareJson(e as Map<String, dynamic>))
            .toList(),
      );
}

enum ChecklistCategory {
  dailyWellness,
  appointments,
  babyPreparation,
  personalPreparation,
  custom,
}

enum ChecklistFilterMode { all, daily, preparation, custom }

enum ChecklistStatusFilter { all, pending, completed }

class ChecklistTaskItem {
  const ChecklistTaskItem({
    required this.id,
    required this.title,
    required this.category,
    this.isCompleted = false,
    this.isSampleData = false,
  });

  final String id;
  final String title;
  final ChecklistCategory category;
  final bool isCompleted;
  final bool isSampleData;

  ChecklistTaskItem copyWith({
    String? title,
    ChecklistCategory? category,
    bool? isCompleted,
  }) {
    return ChecklistTaskItem(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      isCompleted: isCompleted ?? this.isCompleted,
      isSampleData: isSampleData,
    );
  }

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'title': title,
    'category': category.name,
    'isCompleted': isCompleted,
  };

  factory ChecklistTaskItem.fromCareJson(Map<String, dynamic> row) =>
      ChecklistTaskItem(
        id: row['id'] as String,
        title: row['title'] as String,
        category: ChecklistCategory.values.byName(row['category'] as String),
        isCompleted: row['isCompleted'] as bool,
      );
}

List<ChecklistTaskItem> _defaultChecklistTasks() => const [
  // Daily Wellness
  ChecklistTaskItem(
    id: 'chk_dw_1',
    title: 'Drink water',
    category: ChecklistCategory.dailyWellness,
    isSampleData: true,
  ),
  ChecklistTaskItem(
    id: 'chk_dw_2',
    title: 'Follow planned meals',
    category: ChecklistCategory.dailyWellness,
    isSampleData: true,
  ),
  ChecklistTaskItem(
    id: 'chk_dw_3',
    title: 'Record daily mood',
    category: ChecklistCategory.dailyWellness,
    isSampleData: true,
  ),
  ChecklistTaskItem(
    id: 'chk_dw_4',
    title: 'Complete suitable physical activity',
    category: ChecklistCategory.dailyWellness,
    isSampleData: true,
  ),
  ChecklistTaskItem(
    id: 'chk_dw_5',
    title: "Take prescribed supplements or medication according to the doctor's instructions",
    category: ChecklistCategory.dailyWellness,
    isSampleData: true,
  ),
  // Appointments
  ChecklistTaskItem(
    id: 'chk_ap_1',
    title: 'Prepare for upcoming doctor visits',
    category: ChecklistCategory.appointments,
    isSampleData: true,
  ),
  ChecklistTaskItem(
    id: 'chk_ap_2',
    title: 'Keep medical records organized',
    category: ChecklistCategory.appointments,
    isSampleData: true,
  ),
  ChecklistTaskItem(
    id: 'chk_ap_3',
    title: 'Note questions for the doctor',
    category: ChecklistCategory.appointments,
    isSampleData: true,
  ),
  // Baby Preparation
  ChecklistTaskItem(
    id: 'chk_bp_1',
    title: 'Prepare baby essentials',
    category: ChecklistCategory.babyPreparation,
    isSampleData: true,
  ),
  ChecklistTaskItem(
    id: 'chk_bp_2',
    title: 'Organize baby clothes',
    category: ChecklistCategory.babyPreparation,
    isSampleData: true,
  ),
  ChecklistTaskItem(
    id: 'chk_bp_3',
    title: 'Prepare hospital bag',
    category: ChecklistCategory.babyPreparation,
    isSampleData: true,
  ),
  ChecklistTaskItem(
    id: 'chk_bp_4',
    title: 'Review delivery preparation items',
    category: ChecklistCategory.babyPreparation,
    isSampleData: true,
  ),
  // Personal Preparation
  ChecklistTaskItem(
    id: 'chk_pp_1',
    title: 'Maintain pregnancy journal',
    category: ChecklistCategory.personalPreparation,
    isSampleData: true,
  ),
  ChecklistTaskItem(
    id: 'chk_pp_2',
    title: 'Spend time relaxing',
    category: ChecklistCategory.personalPreparation,
    isSampleData: true,
  ),
  ChecklistTaskItem(
    id: 'chk_pp_3',
    title: 'Prepare questions for healthcare providers',
    category: ChecklistCategory.personalPreparation,
    isSampleData: true,
  ),
];

/// Session-local store for Pregnancy Memories and Pregnancy Checklist.
class LocalMemoriesChecklistStore extends ChangeNotifier {
  LocalMemoriesChecklistStore() : _tasks = List.of(_defaultChecklistTasks());

  static final LocalMemoriesChecklistStore instance = _createInstance();

  static LocalMemoriesChecklistStore _createInstance() {
    final store = LocalMemoriesChecklistStore();
    AccountSessionCleanup.register(store, store.clearForAccountChange);
    return store;
  }

  final List<PregnancyMemoryItem> _memories = [];
  List<ChecklistTaskItem> _tasks;

  List<PregnancyMemoryItem> get memories => List.unmodifiable(_memories);
  List<ChecklistTaskItem> get tasks => List.unmodifiable(_tasks);

  int get completedTaskCount => _tasks.where((t) => t.isCompleted).length;

  double get overallCompletionRatio =>
      _tasks.isEmpty ? 0.0 : completedTaskCount / _tasks.length;

  int get overallCompletionPercent => (overallCompletionRatio * 100).round();

  void addMemory(PregnancyMemoryItem memory) {
    _memories.insert(0, memory);
    notifyListeners();
  }

  void updateMemory(PregnancyMemoryItem updated) {
    final idx = _memories.indexWhere((m) => m.id == updated.id);
    if (idx != -1) {
      _memories[idx] = updated;
      notifyListeners();
    }
  }

  void deleteMemory(String id) {
    _memories.removeWhere((m) => m.id == id);
    notifyListeners();
  }

  void toggleTask(String id) {
    final idx = _tasks.indexWhere((t) => t.id == id);
    if (idx != -1) {
      _tasks[idx] = _tasks[idx].copyWith(isCompleted: !_tasks[idx].isCompleted);
      notifyListeners();
    }
  }

  void addTask({required String title, required ChecklistCategory category}) {
    _tasks.add(
      ChecklistTaskItem(
        id: 'chk_custom_${DateTime.now().microsecondsSinceEpoch}',
        title: title,
        category: category,
      ),
    );
    notifyListeners();
  }

  void updateTask(ChecklistTaskItem updated) {
    final idx = _tasks.indexWhere((t) => t.id == updated.id);
    if (idx != -1) {
      _tasks[idx] = updated;
      notifyListeners();
    }
  }

  void deleteTask(String id) {
    _tasks.removeWhere((t) => t.id == id);
    notifyListeners();
  }

  void resetForTest() {
    clearForAccountChange();
  }

  Map<String, dynamic> careSnapshot() => {
    'memories': _memories.map((e) => e.toCareJson()).toList(),
    'tasks': _tasks.map((e) => e.toCareJson()).toList(),
  };

  void restoreCare(Map<String, dynamic> data) {
    _memories
      ..clear()
      ..addAll(
        (data['memories'] as List).map(
          (row) =>
              PregnancyMemoryItem.fromCareJson(row as Map<String, dynamic>),
        ),
      );
    _tasks
      ..clear()
      ..addAll(
        (data['tasks'] as List).map(
          (row) => ChecklistTaskItem.fromCareJson(row as Map<String, dynamic>),
        ),
      );
    notifyListeners();
  }

  void clearForAccountChange() {
    _memories.clear();
    _tasks = List.of(_defaultChecklistTasks());
    notifyListeners();
  }
}
