import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../security/account_session_cleanup.dart';
import '../data/care_sync.dart';
import '../../app/router/app_router.dart';
import '../../features/authentication/auth_controller.dart';
import '../../features/authentication/auth_models.dart';
import '../../features/mom/health/appointments_screen.dart';
import '../../features/mom/notifications/family_activity_screen.dart';

/// Device-local scheduling for non-urgent, best-effort reminders.
///
/// Server inbox/push state remains authoritative; this layer only mirrors
/// authorized local reminders. Delivery timing is subject to Android Doze mode,
/// battery optimization, denied/revoked permissions, device restarts, and OEM
/// background restrictions. Never represent these reminders as guaranteed
/// emergency or critical medical alerts.
class NotificationScheduler {
  NotificationScheduler._();
  static final instance = NotificationScheduler._();

  final _plugin = FlutterLocalNotificationsPlugin();
  final Map<String, Set<String>> _scheduledKeys = {};
  final Set<String> _presentedRemoteIds = <String>{};
  bool _initialized = false;
  bool _permissionDenied = false;
  bool _cleanupRegistered = false;
  bool _launchChecked = false;

  Future<void> _ensureInitialized({bool handleLaunchIntent = false}) async {
    if (_initialized) return;
    if (!_cleanupRegistered) {
      AccountSessionCleanup.register(this, _clearAccountScopes);
      _cleanupRegistered = true;
    }
    tz_data.initializeTimeZones();
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
    } catch (_) {
      // Keep default UTC location in tests or if platform timezone is unavailable.
    }
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    final initialized = await _plugin.initialize(
      settings: const InitializationSettings(android: android),
      onDidReceiveNotificationResponse: _onResponse,
    );
    _initialized = initialized ?? false;
    if (!_initialized) return;
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    _permissionDenied =
        await androidPlugin?.requestNotificationsPermission() == false;
    if (handleLaunchIntent && !_launchChecked) {
      _launchChecked = true;
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true &&
          launch?.notificationResponse != null) {
        _onResponse(launch!.notificationResponse!);
      }
    }
  }

  void _onResponse(NotificationResponse response) {
    final payload = response.payload;
    final user = AuthController.instance.currentUser;
    if (user == null) return;
    final navigator = careNavigatorKey.currentState;
    if (navigator == null) {
      unawaited(Future<void>.delayed(const Duration(milliseconds: 500), () {
        _routeIfAuthorized(payload);
      }));
      return;
    }
    _routeIfAuthorized(payload);
  }

  void _routeIfAuthorized([String? payload]) {
    final user = AuthController.instance.currentUser;
    final navigator = careNavigatorKey.currentState;
    if (user == null || user.role == null || navigator == null) {
      return;
    }
    final isDad = user.role == AuthPortalRole.dad;
    final trimmed = (payload ?? '').trim();

    if (!isDad && trimmed.startsWith('appointment:')) {
      final id = trimmed.substring('appointment:'.length).trim();
      if (id.isNotEmpty) {
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => AppointmentDetailsScreen(appointmentId: id),
          ),
        );
        return;
      }
    }

    if (!isDad && trimmed.startsWith('reminder:')) {
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const PersonalRemindersScreen(),
        ),
      );
      return;
    }

    if (trimmed.startsWith('remote:')) {
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const FamilyActivityScreen(page: ActivityPage.inbox),
        ),
      );
      return;
    }

    final route = isDad ? AppRoutes.dadHome : AppRoutes.momHome;
    navigator.pushNamedAndRemoveUntil(route, (_) => false);
  }

  void _clearAccountScopes() {
    final scopes = List<String>.of(_scheduledKeys.keys);
    _scheduledKeys.clear();
    _presentedRemoteIds.clear();
    if (scopes.isNotEmpty) unawaited(_plugin.cancelAll());
  }

  /// Presents a foreground FCM message through the same local notification
  /// channel used by reminders. The server remains responsible for checking
  /// authorization and preferences; this client only renders non-sensitive
  /// payloads for the currently authenticated account.
  Future<bool> presentRemote({
    required String messageId,
    required String title,
    required String body,
    String? category,
  }) async {
    await _ensureInitialized();
    if (!_initialized || _permissionDenied ||
        _presentedRemoteIds.contains(messageId)) {
      return false;
    }
    final user = AuthController.instance.currentUser;
    if (user == null) return false;
    if (_presentedRemoteIds.length >= 200) {
      _presentedRemoteIds.remove(_presentedRemoteIds.first);
    }
    _presentedRemoteIds.add(messageId);
    await _plugin.show(
      id: _id('remote', messageId),
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'momcare_reminders_v2',
          'MomCare reminders',
          channelDescription: 'Personal care and appointment reminders',
          importance: Importance.high,
          priority: Priority.high,
          visibility: NotificationVisibility.private,
          subText: 'MomCare AI',
          styleInformation: BigTextStyleInformation(body),
          playSound: true,
        ),
      ),
      payload: 'remote:$messageId',
    );
    return true;
  }

  // Do not use Dart's String.hashCode here: its value is not a persistence
  // contract across isolates/process restarts. A stable ID lets refresh,
  // rescheduling, and logout cancellation address the same native alarm.
  int _id(String scope, String key) {
    var value = 0x811c9dc5;
    for (final unit in '$scope:$key'.codeUnits) {
      value ^= unit;
      value = (value * 0x01000193) & 0x7fffffff;
    }
    return value == 0 ? 1 : value;
  }

  Future<bool> schedule({
    required String scope,
    required String key,
    required String title,
    required String body,
    required DateTime at,
    String payloadPrefix = 'reminder',
  }) async {
    await _ensureInitialized();
    final now = DateTime.now();
    if (!_initialized || _permissionDenied || !at.isAfter(now)) {
      return false;
    }
    // Use UTC instant so scheduling stays accurate even without querying the
    // platform timezone name (tz.local defaults to UTC after initializeTimeZones).
    final when = tz.TZDateTime.from(at.toUtc(), tz.UTC);
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'momcare_reminders_v2',
        'MomCare reminders',
        channelDescription: 'Personal care and appointment reminders',
        importance: Importance.high,
        priority: Priority.high,
        visibility: NotificationVisibility.private,
        subText: 'MomCare AI',
        styleInformation: BigTextStyleInformation(body),
        playSound: true,
      ),
    );
    // DEF-006: Check exact-alarm capability before requesting exact scheduling.
    // Never request exact alarms automatically or fail when denied/revoked.
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    bool canScheduleExact = false;
    try {
      canScheduleExact =
          await androidPlugin?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      canScheduleExact = false;
    }

    if (canScheduleExact) {
      try {
        await _plugin.zonedSchedule(
          id: _id(scope, key),
          title: title,
          body: body,
          scheduledDate: when,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: '$payloadPrefix:$key',
        );
      } catch (_) {
        // Fallback cleanly if permission is revoked between check and schedule.
        await _plugin.zonedSchedule(
          id: _id(scope, key),
          title: title,
          body: body,
          scheduledDate: when,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: '$payloadPrefix:$key',
        );
      }
    } else {
      await _plugin.zonedSchedule(
        id: _id(scope, key),
        title: title,
        body: body,
        scheduledDate: when,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: '$payloadPrefix:$key',
      );
    }
    (_scheduledKeys[scope] ??= <String>{}).add(key);
    return true;
  }

  Future<void> cancel({required String scope, required String key}) async {
    await _ensureInitialized();
    if (_initialized) {
      await _plugin.cancel(id: _id(scope, key));
      _scheduledKeys[scope]?.remove(key);
    }
  }

  Future<void> cancelAllForScope(String scope, Iterable<String> keys) async {
    await _ensureInitialized();
    if (!_initialized) return;
    for (final key in keys) {
      await _plugin.cancel(id: _id(scope, key));
      _scheduledKeys[scope]?.remove(key);
    }
  }
}
