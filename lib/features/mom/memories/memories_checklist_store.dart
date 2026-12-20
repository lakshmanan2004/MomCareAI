import 'package:flutter/foundation.dart';

import '../../../core/security/account_session_cleanup.dart';
import '../health/health_tracking_store.dart';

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
    this.completedDates = const [],
  });

  final String id;
  final String title;
  final ChecklistCategory category;
  final bool isCompleted;
  final bool isSampleData;
  /// ISO calendar dates on which a daily task was completed.
  /// Preparation tasks keep using [isCompleted] as their persistent state.
  final List<String> completedDates;

  ChecklistTaskItem copyWith({
    String? title,
    ChecklistCategory? category,
    bool? isCompleted,
    List<String>? completedDates,
  }) {
    return ChecklistTaskItem(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      isCompleted: isCompleted ?? this.isCompleted,
      isSampleData: isSampleData,
      completedDates: completedDates ?? this.completedDates,
    );
  }

  Map<String, dynamic> toCareJson() => {
    'id': id,
    'title': title,
    'category': category.name,
    'isCompleted': isCompleted,
    'completedDates': completedDates,
  };

  factory ChecklistTaskItem.fromCareJson(Map<String, dynamic> row) =>
      ChecklistTaskItem(
        id: row['id'] as String,
        title: row['title'] as String,
        category: ChecklistCategory.values.byName(row['category'] as String),
        isCompleted: row['isCompleted'] as bool,
        completedDates: (row['completedDates'] as List?)
                ?.whereType<String>()
                .toList() ??
            const [],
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
  // Baby preparation lives in Delivery Preparation to avoid duplicate checklists.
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
  String _appointmentFrequency = 'none';
  DateTime? _appointmentStartDate;
  String? _activeAppointmentKey;

  List<PregnancyMemoryItem> get memories => List.unmodifiable(_memories);
  List<ChecklistTaskItem> get tasks {
    _refreshDailyTasks();
    _refreshAppointmentTasks();
    return List.unmodifiable(_tasks);
  }

  static const Set<String> _removedLegacyBabyPrepIds = {
    'chk_bp_1',
    'chk_bp_2',
    'chk_bp_3',
    'chk_bp_4',
  };

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Returns live completion status for tasks derived from real health logs,
  /// or `null` for manual checkbox tasks.
  bool? autoCompletedForTask(ChecklistTaskItem task) {
    final health = LocalHealthTrackingStore.instance;
    final now = DateTime.now();
    return switch (task.id) {
      'chk_dw_1' =>
        health.todayWaterTotalGlasses >= health.waterTargetGlasses,
      'chk_dw_2' => health.mealEntries.any((e) => _isSameDay(e.mealTime, now)),
      'chk_dw_3' =>
        health.moodEntries.any((e) => _isSameDay(e.recordedAt, now)),
      'chk_dw_4' =>
        health.exerciseSessions.any((e) => _isSameDay(e.completedAt, now)),
      'chk_ap_3' => health.pendingDoctorQuestionsCount > 0,
      _ => null,
    };
  }

  bool isTaskEffectivelyCompleted(ChecklistTaskItem task) =>
      autoCompletedForTask(task) ?? task.isCompleted;

  int get completedTaskCount => tasks.where(isTaskEffectivelyCompleted).length;

  double get overallCompletionRatio =>
      tasks.isEmpty ? 0.0 : completedTaskCount / tasks.length;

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
    _refreshDailyTasks();
    final idx = _tasks.indexWhere((t) => t.id == id);
    if (idx != -1) {
      final task = _tasks[idx];
      if (task.category == ChecklistCategory.dailyWellness ||
          task.category == ChecklistCategory.appointments) {
        final period = task.category == ChecklistCategory.dailyWellness
            ? _todayKey()
            : _currentAppointmentPeriodKey();
        if (period == null) return;
        final dates = [...task.completedDates];
        if (task.isCompleted) {
          dates.remove(period);
        } else if (!dates.contains(period)) {
          dates.add(period);
        }
        _tasks[idx] = task.copyWith(
          isCompleted: !task.isCompleted,
          completedDates: dates,
        );
      } else {
        _tasks[idx] = task.copyWith(isCompleted: !task.isCompleted);
      }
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
    'tasks': tasks.map((e) => e.toCareJson()).toList(),
    'appointmentFrequency': _appointmentFrequency,
    if (_appointmentStartDate != null)
      'appointmentStartDate': _dateKey(_appointmentStartDate!),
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
        (data['tasks'] as List)
            .map(
              (row) => ChecklistTaskItem.fromCareJson(row as Map<String, dynamic>),
            )
            .where((task) => !_removedLegacyBabyPrepIds.contains(task.id)),
      );
    _appointmentFrequency = data['appointmentFrequency'] as String? ?? 'none';
    final appointmentDate = data['appointmentStartDate'] as String?;
    _appointmentStartDate = appointmentDate == null
        ? null
        : DateTime.tryParse(appointmentDate);
    _refreshDailyTasks();
    _refreshAppointmentTasks();
    notifyListeners();
  }

  String _todayKey() {
    final now = DateTime.now();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    return '${now.year}-$month-$day';
  }

  void _refreshDailyTasks() {
    final today = _todayKey();
    for (var i = 0; i < _tasks.length; i++) {
      final task = _tasks[i];
      if (task.category != ChecklistCategory.dailyWellness) continue;
      final completedToday = task.completedDates.contains(today);
      if (task.isCompleted != completedToday) {
        _tasks[i] = task.copyWith(isCompleted: completedToday);
      }
    }
  }

  void setAppointmentSchedule({
    required String frequency,
    DateTime? startDate,
  }) {
    _appointmentFrequency = frequency;
    _appointmentStartDate = startDate;
    _refreshAppointmentTasks();
    notifyListeners();
  }

  void setActiveAppointmentKey(String? appointmentId) {
    final normalized = (appointmentId == null || appointmentId.trim().isEmpty)
        ? null
        : 'visit:${appointmentId.trim()}';
    if (_activeAppointmentKey == normalized) return;
    _activeAppointmentKey = normalized;
    _refreshAppointmentTasks();
    notifyListeners();
  }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String? _currentAppointmentPeriodKey() {
    if (_activeAppointmentKey != null) {
      return _activeAppointmentKey;
    }
    final start = _appointmentStartDate;
    if (start == null || _appointmentFrequency == 'none') {
      return 'general';
    }
    final today = DateTime.now();
    final startDay = DateTime(start.year, start.month, start.day);
    final todayDay = DateTime(today.year, today.month, today.day);
    if (todayDay.isBefore(startDay)) return null;
    if (_appointmentFrequency == 'weekly') {
      final weeks = todayDay.difference(startDay).inDays ~/ 7;
      return 'week:${_dateKey(startDay.add(Duration(days: weeks * 7)))}';
    }
    var months = (todayDay.year - startDay.year) * 12 +
        todayDay.month - startDay.month;
    if (todayDay.day < startDay.day) months--;
    final periodStart = _addMonthsClamped(startDay, months);
    return 'month:${_dateKey(periodStart)}';
  }

  DateTime _addMonthsClamped(DateTime date, int months) {
    final firstOfTarget = DateTime(date.year, date.month + months, 1);
    final lastDay = DateTime(firstOfTarget.year, firstOfTarget.month + 1, 0).day;
    return DateTime(
      firstOfTarget.year,
      firstOfTarget.month,
      date.day > lastDay ? lastDay : date.day,
    );
  }

  void _refreshAppointmentTasks() {
    final period = _currentAppointmentPeriodKey();
    for (var i = 0; i < _tasks.length; i++) {
      final task = _tasks[i];
      if (task.category != ChecklistCategory.appointments) continue;
      final completed = period != null && task.completedDates.contains(period);
      if (task.isCompleted != completed) {
        _tasks[i] = task.copyWith(isCompleted: completed);
      }
    }
  }

  void clearForAccountChange() {
    _memories.clear();
    _tasks = List.of(_defaultChecklistTasks());
    _appointmentFrequency = 'none';
    _appointmentStartDate = null;
    _activeAppointmentKey = null;
    notifyListeners();
  }
}
