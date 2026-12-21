import 'package:flutter/foundation.dart';

import '../../../core/security/account_session_cleanup.dart';

enum AppNotificationCategory {
  all,
  appointments,
  pregnancyUpdates,
  babyDevelopment,
  health,
  family,
}

class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.description,
    required this.timeLabel,
    required this.category,
    this.isRead = false,
  });

  final String id;
  final String title;
  final String description;
  final String timeLabel;
  final AppNotificationCategory category;
  final bool isRead;

  AppNotificationItem copyWith({bool? isRead}) {
    return AppNotificationItem(
      id: id,
      title: title,
      description: description,
      timeLabel: timeLabel,
      category: category,
      isRead: isRead ?? this.isRead,
    );
  }
}

class NotificationCategoryPreferences {
  const NotificationCategoryPreferences({
    this.appointmentUpdates = true,
    this.pregnancyUpdates = true,
    this.babyDevelopmentUpdates = true,
    this.healthReminders = true,
    this.familyActivityUpdates = true,
  });

  final bool appointmentUpdates;
  final bool pregnancyUpdates;
  final bool babyDevelopmentUpdates;
  final bool healthReminders;
  final bool familyActivityUpdates;

  NotificationCategoryPreferences copyWith({
    bool? appointmentUpdates,
    bool? pregnancyUpdates,
    bool? babyDevelopmentUpdates,
    bool? healthReminders,
    bool? familyActivityUpdates,
  }) {
    return NotificationCategoryPreferences(
      appointmentUpdates: appointmentUpdates ?? this.appointmentUpdates,
      pregnancyUpdates: pregnancyUpdates ?? this.pregnancyUpdates,
      babyDevelopmentUpdates:
          babyDevelopmentUpdates ?? this.babyDevelopmentUpdates,
      healthReminders: healthReminders ?? this.healthReminders,
      familyActivityUpdates:
          familyActivityUpdates ?? this.familyActivityUpdates,
    );
  }
}

List<AppNotificationItem> _defaultMockNotifications() => const [
  AppNotificationItem(
    id: 'notif_appt_1',
    title: 'Checkup Preview Reminder',
    description: 'Sample preview: Routine prenatal visit preparation checklist is ready.',
    timeLabel: 'Today · 9:00 AM',
    category: AppNotificationCategory.appointments,
  ),
  AppNotificationItem(
    id: 'notif_preg_1',
    title: 'New Pregnancy Week Milestone',
    description:
        'Sample preview: Explore what is new in your current week overview.',
    timeLabel: 'Today · 8:15 AM',
    category: AppNotificationCategory.pregnancyUpdates,
  ),
  AppNotificationItem(
    id: 'notif_baby_1',
    title: 'Baby Development Update',
    description:
        'Sample preview: Baby movement patterns and weekly size comparison.',
    timeLabel: 'Yesterday',
    category: AppNotificationCategory.babyDevelopment,
  ),
  AppNotificationItem(
    id: 'notif_health_1',
    title: 'Hydration & Wellness Check-In',
    description:
        'Sample preview: Log your daily water glasses and mood check-in.',
    timeLabel: 'Yesterday',
    category: AppNotificationCategory.health,
    isRead: true,
  ),
  AppNotificationItem(
    id: 'notif_family_1',
    title: 'Family Sharing Preview',
    description:
        'Sample preview: Review which categories are enabled for Partner View.',
    timeLabel: '2 days ago',
    category: AppNotificationCategory.family,
  ),
];

/// Session-local store for the Notifications Center and Notification Settings.
class LocalNotificationsStore extends ChangeNotifier {
  LocalNotificationsStore() : _items = List.of(_defaultMockNotifications());

  static final LocalNotificationsStore instance = _createInstance();

  static LocalNotificationsStore _createInstance() {
    final store = LocalNotificationsStore();
    AccountSessionCleanup.register(store, store.clearForAccountChange);
    return store;
  }

  List<AppNotificationItem> _items;
  NotificationCategoryPreferences _preferences =
      const NotificationCategoryPreferences();

  List<AppNotificationItem> get items => List.unmodifiable(_items);
  NotificationCategoryPreferences get preferences => _preferences;

  int get unreadCount => _items.where((e) => !e.isRead).length;

  void markAsRead(String id) {
    final index = _items.indexWhere((e) => e.id == id);
    if (index != -1 && !_items[index].isRead) {
      _items[index] = _items[index].copyWith(isRead: true);
      notifyListeners();
    }
  }

  void markAsUnread(String id) {
    final index = _items.indexWhere((e) => e.id == id);
    if (index != -1 && _items[index].isRead) {
      _items[index] = _items[index].copyWith(isRead: false);
      notifyListeners();
    }
  }

  void markAllAsRead() {
    _items = _items.map((e) => e.copyWith(isRead: true)).toList();
    notifyListeners();
  }

  void deleteNotification(String id) {
    _items = _items.where((e) => e.id != id).toList();
    notifyListeners();
  }

  void clearAll() {
    _items = [];
    notifyListeners();
  }

  void updatePreferences(NotificationCategoryPreferences updated) {
    _preferences = updated;
    notifyListeners();
  }

  void resetMockDataForTest() {
    _items = List.of(_defaultMockNotifications());
    _preferences = const NotificationCategoryPreferences();
    notifyListeners();
  }

  void clearForAccountChange() {
    _items = [];
    _preferences = const NotificationCategoryPreferences();
    notifyListeners();
  }
}
