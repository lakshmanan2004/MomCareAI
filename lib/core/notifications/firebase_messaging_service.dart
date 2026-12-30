import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../app/router/app_router.dart';
import '../../core/data/care_sync.dart';
import '../../features/authentication/auth_controller.dart';
import '../../features/authentication/auth_models.dart';
import 'device_token_repository.dart';
import 'notification_scheduler.dart';

/// DEF-017: Top-level FCM background isolate handler.
///
/// Notification payloads are displayed automatically by the OS in background/
/// terminated states; this ensures data-only messages initialize safely without
/// logging tokens or sensitive medical details.
@pragma('vm:entry-point')
Future<void> momCareFirebaseBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('FCM background init skipped: ${e.runtimeType}');
  }
}

/// Optional FCM bridge. It remains inert until native Firebase configuration
/// is installed; failures are treated as unavailable delivery, never success.
class FirebaseMessagingService {
  FirebaseMessagingService._();
  static final instance = FirebaseMessagingService._();

  final DeviceTokenRepository _tokens = DeviceTokenRepository();
  StreamSubscription<String>? _refreshSubscription;
  StreamSubscription<RemoteMessage>? _openSubscription;
  StreamSubscription<RemoteMessage>? _messageSubscription;
  final Set<String> _handledMessageIds = <String>{};
  String? _activeToken;
  bool _ready = false;

  /// DEF-016: Runtime platform detection; returns null on unsupported targets.
  static String? detectPlatform() {
    if (kIsWeb) return null;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => null,
    };
  }

  /// DEF-014: Bounded token registration retry without logging raw tokens.
  Future<void> _registerWithRetry({
    required String token,
    required String platform,
    int maxAttempts = 2,
  }) async {
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        await _tokens.register(token: token, platform: platform);
        return;
      } catch (e) {
        debugPrint(
          'FCM token register attempt $attempt/$maxAttempts failed: ${e.runtimeType}',
        );
        if (attempt < maxAttempts) {
          await Future<void>.delayed(Duration(milliseconds: 400 * attempt));
        }
      }
    }
  }

  Future<bool> initialize() async {
    if (_ready) return true;
    final platform = detectPlatform();
    if (platform == null) {
      return false;
    }
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(momCareFirebaseBackgroundHandler);
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      // The current plugin exposes getToken across supported Android SDKs;
      // retain it until the registered-token API is available in all targets.
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (token != null && AuthController.instance.currentUser != null) {
        _activeToken = token;
        await _registerWithRetry(token: token, platform: platform);
      }
      // ignore: deprecated_member_use
      _refreshSubscription = messaging.onTokenRefresh.listen((next) {
        if (AuthController.instance.currentUser == null) return;
        _activeToken = next;
        unawaited(_registerWithRetry(token: next, platform: platform));
      });
      _messageSubscription = FirebaseMessaging.onMessage.listen(_presentForeground);
      _openSubscription = FirebaseMessaging.onMessageOpenedApp.listen(_route);
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) _route(initial);
      _ready = true;
      return true;
    } catch (e) {
      // Missing google-services configuration, denied permission, or network
      // failure leaves the app fully usable without remote notifications.
      debugPrint('FCM initialization unavailable: ${e.runtimeType}');
      return false;
    }
  }

  Future<void> logout() async {
    final tokenToRevoke = _activeToken;
    final platform = detectPlatform() ?? 'android';
    _activeToken = null;
    await _refreshSubscription?.cancel();
    await _openSubscription?.cancel();
    await _messageSubscription?.cancel();
    _refreshSubscription = null;
    _openSubscription = null;
    _messageSubscription = null;
    _handledMessageIds.clear();
    _ready = false;
    try {
      if (tokenToRevoke != null && tokenToRevoke.isNotEmpty) {
        await _tokens.revoke(token: tokenToRevoke, platform: platform);
      }
    } catch (e) {
      debugPrint('FCM token revoke failed: ${e.runtimeType}');
    }
    try {
      // ignore: deprecated_member_use
      await FirebaseMessaging.instance.deleteToken();
    } catch (e) {
      debugPrint('FCM local token delete failed: ${e.runtimeType}');
    }
  }

  void _presentForeground(RemoteMessage message) {
    final id = message.messageId ?? message.data['event_id']?.toString();
    if (id == null || id.isEmpty || _handledMessageIds.contains(id)) return;
    if (_handledMessageIds.length >= 200) {
      _handledMessageIds.remove(_handledMessageIds.first);
    }
    _handledMessageIds.add(id);
    final title = message.notification?.title ?? 'MomCare AI';
    final body = message.notification?.body ?? 'You have a new update.';
    unawaited(
      NotificationScheduler.instance.presentRemote(
        messageId: id,
        title: title,
        body: body,
        category: message.data['category']?.toString(),
      ),
    );
  }

  void _route(RemoteMessage message) {
    final user = AuthController.instance.currentUser;
    final navigator = careNavigatorKey.currentState;
    if (user == null || navigator == null) return;
    final route = user.role?.apiValue == 'dad' ? AppRoutes.dadHome : AppRoutes.momHome;
    navigator.pushNamedAndRemoveUntil(route, (_) => false);
  }
}
