import '../../../core/network/authenticated_api_client.dart';
import '../../../core/notifications/notification_scheduler.dart';
import '../../authentication/auth_controller.dart';

class StandaloneReminder {
  const StandaloneReminder({
    required this.id,
    required this.title,
    required this.note,
    required this.remindAt,
    required this.completed,
  });

  final String id;
  final String title;
  final String note;
  final DateTime remindAt;
  final bool completed;

  factory StandaloneReminder.fromJson(Map<String, dynamic> json) =>
      StandaloneReminder(
        id: json['id'] as String,
        title: json['title'] as String,
        note: json['note'] as String? ?? '',
        remindAt: DateTime.parse(json['remind_at'] as String).toLocal(),
        completed: json['completed'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'note': note,
    'remind_at': remindAt.toUtc().toIso8601String(),
    'completed': completed,
  };

  StandaloneReminder copyWith({
    String? title,
    String? note,
    DateTime? remindAt,
    bool? completed,
  }) => StandaloneReminder(
    id: id,
    title: title ?? this.title,
    note: note ?? this.note,
    remindAt: remindAt ?? this.remindAt,
    completed: completed ?? this.completed,
  );
}

class StandaloneReminderRepository {
  StandaloneReminderRepository({AuthenticatedApiClient? api})
    : _api = api ?? AuthenticatedApiClient();

  final AuthenticatedApiClient _api;

  Future<List<StandaloneReminder>> fetch() async {
    final result = await _api.getJson('/reminders');
    final reminders = (result['reminders'] as List)
        .where((item) => (item as Map<String, dynamic>)['id'] != null)
        .map(
          (item) => StandaloneReminder.fromJson(item as Map<String, dynamic>),
        )
        .toList();
    for (final reminder in reminders) {
      await _syncLocalNotification(reminder);
    }
    return reminders;
  }

  Future<StandaloneReminder> create(StandaloneReminder reminder) async {
    final result = await _api.postJson('/reminders', body: reminder.toJson());
    final saved = StandaloneReminder.fromJson(
      result['reminder'] as Map<String, dynamic>,
    );
    await _syncLocalNotification(saved);
    return saved;
  }

  Future<StandaloneReminder> update(StandaloneReminder reminder) async {
    final result = await _api.patchJson(
      '/reminders/${reminder.id}',
      body: reminder.toJson(),
    );
    final saved = StandaloneReminder.fromJson(
      result['reminder'] as Map<String, dynamic>,
    );
    await _syncLocalNotification(saved);
    return saved;
  }

  Future<void> delete(String id) async {
    await _api.deleteJson('/reminders/$id');
    final uid = AuthController.instance.currentUser?.uid;
    if (uid != null) {
      try {
        await NotificationScheduler.instance.cancel(scope: uid, key: id);
      } catch (_) {}
    }
  }

  Future<void> _syncLocalNotification(StandaloneReminder reminder) async {
    final uid = AuthController.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      if (reminder.completed) {
        await NotificationScheduler.instance.cancel(
          scope: uid,
          key: reminder.id,
        );
      } else {
        final local = reminder.remindAt.toLocal();
        final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
        final minute = local.minute.toString().padLeft(2, '0');
        final period = local.hour >= 12 ? 'PM' : 'AM';
        final timeStr = '$hour:$minute $period';
        final note = reminder.note.trim();
        await NotificationScheduler.instance.schedule(
          scope: uid,
          key: reminder.id,
          title: '⏰ ${reminder.title.trim()}',
          body: note.isNotEmpty
              ? '$note · Tap to open & mark as done'
              : 'Time for your $timeStr reminder · Tap to mark as done',
          at: reminder.remindAt,
          payloadPrefix: 'reminder',
        );
      }
    } catch (_) {}
  }
}
