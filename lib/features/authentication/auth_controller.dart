import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../app/localization/app_locale_controller.dart';
import '../../core/security/account_session_cleanup.dart';
import '../../core/notifications/firebase_messaging_service.dart';
import 'auth_models.dart';
import 'auth_repository.dart';

/// Application-wide authentication state controller.
class AuthController extends ChangeNotifier {
  AuthController({AuthRepository? repository})
    : _repository = repository ?? AuthRepository();

  static final AuthController instance = AuthController();

  final AuthRepository _repository;

  AuthUser? _currentUser;
  AuthLanguage _language = AppLocaleController.isTamil
      ? AuthLanguage.tamil
      : AuthLanguage.english;
  bool _isRestoring = false;

  AuthUser? get currentUser => _currentUser;
  AuthLanguage get language => _language;
  bool get isRestoring => _isRestoring;
  bool get isAuthenticated => _currentUser != null;

  void setLanguage(AuthLanguage language) {
    if (_language == language) return;
    _language = language;
    AppLocaleController.setTamil(language == AuthLanguage.tamil);
    notifyListeners();
  }

  Future<AuthDestination?> restoreSession() async {
    _isRestoring = true;
    notifyListeners();
    try {
      final restoredUser = await _repository.restoreSession();
      _currentUser = restoredUser;
      // The controller may not know the previous UID after process restore,
      // so invalidate account-bound caches before activating a restored user.
      _clearAccountScopedData();
      if (_currentUser == null) return null;
      unawaited(FirebaseMessagingService.instance.initialize());
      return resolveNextDestination(_currentUser!);
    } catch (_) {
      _currentUser = null;
      _clearAccountScopedData();
      return null;
    } finally {
      _isRestoring = false;
      notifyListeners();
    }
  }

  Future<AuthDestination> login({
    required String email,
    required String password,
    required AuthPortalRole selectedRole,
    required bool rememberMe,
  }) async {
    final user = await _repository.login(
      email: email,
      password: password,
      selectedRole: selectedRole,
      rememberMe: rememberMe,
    );
    _clearAccountScopedData();
    _currentUser = user;
    unawaited(FirebaseMessagingService.instance.initialize());
    notifyListeners();
    return resolveNextDestination(user, fallbackRole: selectedRole);
  }

  Future<AuthDestination> signUp({
    required String fullName,
    required String email,
    required String password,
    required AuthPortalRole selectedRole,
  }) async {
    final user = await _repository.signUp(
      fullName: fullName,
      email: email,
      password: password,
      selectedRole: selectedRole,
    );
    _clearAccountScopedData();
    _currentUser = user;
    unawaited(FirebaseMessagingService.instance.initialize());
    notifyListeners();
    return resolveNextDestination(user, fallbackRole: selectedRole);
  }

  Future<VerificationSendResult> sendVerificationEmail() {
    return _repository.sendVerificationEmail();
  }

  Future<AuthUser> refreshVerificationStatus() async {
    final user = await _repository.refreshVerificationStatus();
    _currentUser = user;
    notifyListeners();
    return user;
  }

  Future<void> sendPasswordResetEmail({required String email}) {
    return _repository.sendPasswordResetEmail(email: email);
  }

  Future<AuthDestination> completeProfileSetup({
    required String displayName,
    required AuthPortalRole role,
  }) async {
    final user = await _repository.completeProfileSetup(
      displayName: displayName,
      role: role,
    );
    _currentUser = user;
    notifyListeners();
    return resolveNextDestination(user, fallbackRole: role);
  }

  Future<AuthDestination> completePregnancySetup() async {
    final user = await _repository.markPregnancySetupCompleted();
    _currentUser = user;
    notifyListeners();
    return resolveNextDestination(user, fallbackRole: AuthPortalRole.mom);
  }

  Future<void> logout() async {
    _currentUser = null;
    await FirebaseMessagingService.instance.logout();
    _clearAccountScopedData();
    notifyListeners();
    // Clear the UI session and account-bound memory before attempting network
    // revocation, which may be slow or unavailable. The repository clears the
    // persisted token even when the best-effort server request fails.
    await _repository.logout();
  }

  Future<void> reauthenticate({required String password}) {
    return _repository.reauthenticate(password: password);
  }

  void _clearAccountScopedData() {
    AccountSessionCleanup.clearAll();
  }

  AuthDestination resolveNextDestination(
    AuthUser user, {
    AuthPortalRole? fallbackRole,
  }) {
    if (!user.emailVerified) {
      return AuthDestination.emailVerification;
    }
    if (!user.profileCompleted || user.role == null) {
      return AuthDestination.profileSetup;
    }
    final role = user.role ?? fallbackRole ?? AuthPortalRole.mom;
    if (role == AuthPortalRole.mom && !user.pregnancySetupCompleted) {
      return AuthDestination.pregnancySetup;
    }
    return role == AuthPortalRole.mom
        ? AuthDestination.momDashboard
        : AuthDestination.dadDashboard;
  }
}
