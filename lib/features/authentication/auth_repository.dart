import '../../core/security/token_storage.dart';
import 'auth_models.dart';
import 'backend_auth_api.dart';
import 'firebase_auth_gateway.dart';

/// Coordinates Firebase Authentication, FastAPI backend authorization, and
/// secure session persistence.
class AuthRepository {
  AuthRepository({
    FirebaseAuthGateway? firebaseGateway,
    BackendAuthApi? backendApi,
    TokenStorage? tokenStorage,
  })  : _firebaseGateway = firebaseGateway ?? FirebaseRestAuthGateway(),
        _backendApi = backendApi ?? FastApiBackendAuthApi(),
        _tokenStorage = tokenStorage ?? LocalAuthTokenStorage();

  final FirebaseAuthGateway _firebaseGateway;
  final BackendAuthApi _backendApi;
  final TokenStorage _tokenStorage;

  Future<AuthUser?> restoreSession() async {
    final saved = await _tokenStorage.readSession();
    if (saved == null || saved.idToken.isEmpty) {
      return null;
    }

    try {
      var tokens = saved.isExpired && saved.refreshToken.isNotEmpty
          ? await _firebaseGateway.refreshIdToken(
              refreshToken: saved.refreshToken,
            )
          : await _firebaseGateway.lookupAccount(
              idToken: saved.idToken,
              refreshToken: saved.refreshToken,
              expiresAtEpochMs: saved.expiresAtEpochMs,
            );

      final profile = await _backendApi.getUserProfile(idToken: tokens.idToken);
      final role = profile?.role ??
          (saved.role != null ? AuthPortalRoleX.fromApi(saved.role) : null);

      final updatedSession = saved.copyWith(
        uid: tokens.uid,
        email: tokens.email,
        idToken: tokens.idToken,
        refreshToken: tokens.refreshToken,
        expiresAtEpochMs: tokens.expiresAtEpochMs,
        emailVerified: tokens.emailVerified,
        role: role?.apiValue,
        displayName: profile?.displayName ?? tokens.displayName ?? saved.displayName,
        profileCompleted: profile != null || saved.profileCompleted,
      );
      await _tokenStorage.saveSession(updatedSession);

      return AuthUser(
        uid: updatedSession.uid,
        email: updatedSession.email,
        emailVerified: updatedSession.emailVerified,
        displayName: updatedSession.displayName,
        role: role,
        profileCompleted: updatedSession.profileCompleted,
        profileCompletedAt: updatedSession.profileCompletedAtIso != null
            ? DateTime.tryParse(updatedSession.profileCompletedAtIso!)
            : null,
        pregnancySetupCompleted: updatedSession.pregnancySetupCompleted,
      );
    } on AuthException catch (e) {
      if (e.isExpiredSession) {
        await _tokenStorage.clearSession();
        return null;
      }
      rethrow;
    }
  }

  Future<AuthUser> login({
    required String email,
    required String password,
    required AuthPortalRole selectedRole,
    required bool rememberMe,
  }) async {
    final tokens = await _firebaseGateway.signInWithEmailPassword(
      email: email,
      password: password,
    );

    final profile = await _backendApi.getUserProfile(idToken: tokens.idToken);
    final resolvedRole = profile?.role ?? selectedRole;

    if (profile != null && tokens.emailVerified) {
      await _backendApi.verifyPortalAuthorization(
        idToken: tokens.idToken,
        role: resolvedRole,
      );
    }

    final session = PersistedAuthSession(
      uid: tokens.uid,
      email: tokens.email,
      idToken: tokens.idToken,
      refreshToken: tokens.refreshToken,
      expiresAtEpochMs: tokens.expiresAtEpochMs,
      emailVerified: tokens.emailVerified,
      rememberMe: rememberMe,
      role: resolvedRole.apiValue,
      displayName: profile?.displayName ?? tokens.displayName,
      profileCompleted: profile != null,
      pregnancySetupCompleted: profile != null && resolvedRole == AuthPortalRole.dad,
    );
    await _tokenStorage.saveSession(session);

    return AuthUser(
      uid: session.uid,
      email: session.email,
      emailVerified: session.emailVerified,
      displayName: session.displayName,
      role: resolvedRole,
      profileCompleted: session.profileCompleted,
      pregnancySetupCompleted: session.pregnancySetupCompleted,
    );
  }

  Future<AuthUser> signUp({
    required String fullName,
    required String email,
    required String password,
    required AuthPortalRole selectedRole,
  }) async {
    final tokens = await _firebaseGateway.signUpWithEmailPassword(
      email: email,
      password: password,
      displayName: fullName,
    );

    // Create the Firestore user profile via FastAPI (uses get_authenticated_token)
    // so backend verification endpoints and role checks work immediately.
    final profile = await _backendApi.createUserProfile(
      idToken: tokens.idToken,
      displayName: fullName,
      role: selectedRole,
    );

    final session = PersistedAuthSession(
      uid: tokens.uid,
      email: tokens.email,
      idToken: tokens.idToken,
      refreshToken: tokens.refreshToken,
      expiresAtEpochMs: tokens.expiresAtEpochMs,
      emailVerified: tokens.emailVerified,
      rememberMe: true,
      role: profile.role.apiValue,
      displayName: profile.displayName,
      profileCompleted: false,
      pregnancySetupCompleted: selectedRole == AuthPortalRole.dad,
    );
    await _tokenStorage.saveSession(session);

    // Trigger initial verification email via backend; if backend returns
    // `dev_link` (SMTP unconfigured) or fails, trigger Firebase REST OOB email.
    try {
      final sendResult = await _backendApi.sendVerificationEmail(
        idToken: tokens.idToken,
      );
      if (!sendResult.emailVerified && sendResult.deliveryMethod == 'dev_link') {
        await _firebaseGateway.sendEmailVerification(idToken: tokens.idToken);
      }
    } on AuthException {
      try {
        await _firebaseGateway.sendEmailVerification(idToken: tokens.idToken);
      } catch (_) {
        // User can retry from the Email Verification screen.
      }
    } catch (_) {
      // User can retry from the Email Verification screen.
    }

    return AuthUser(
      uid: session.uid,
      email: session.email,
      emailVerified: session.emailVerified,
      displayName: session.displayName,
      role: profile.role,
      profileCompleted: session.profileCompleted,
      pregnancySetupCompleted: session.pregnancySetupCompleted,
    );
  }

  Future<VerificationSendResult> sendVerificationEmail() async {
    final session = await _requireActiveSession();
    final activeIdToken = await getValidIdToken();
    try {
      final result = await _backendApi.sendVerificationEmail(
        idToken: activeIdToken,
      );
      if (result.emailVerified ||
          result.deliveryMethod == 'smtp' ||
          result.deliveryMethod == 'brevo') {
        return VerificationSendResult(
          success: result.success,
          message: result.message,
          email: result.email.isNotEmpty ? result.email : session.email,
          emailVerified: result.emailVerified,
          deliveryMethod: result.deliveryMethod,
        );
      }
      if (result.deliveryMethod == 'dev_link') {
        await _firebaseGateway.sendEmailVerification(idToken: activeIdToken);
        return VerificationSendResult(
          success: true,
          message: 'Verification email sent. Please check your inbox.',
          email: result.email.isNotEmpty ? result.email : session.email,
          emailVerified: false,
          deliveryMethod: 'firebase_oob',
        );
      }
      return VerificationSendResult(
        success: result.success,
        message: result.message,
        email: result.email.isNotEmpty ? result.email : session.email,
        emailVerified: result.emailVerified,
        deliveryMethod: result.deliveryMethod,
      );
    } on AuthException catch (e) {
      if (e.isNetworkError || e.isExpiredSession) rethrow;
      // Fallback to Firebase client OOB verification email when backend SMTP
      // is unavailable in non-dev environments.
      await _firebaseGateway.sendEmailVerification(idToken: activeIdToken);
      return VerificationSendResult(
        success: true,
        message: 'Verification email sent. Please check your inbox.',
        email: session.email,
        emailVerified: session.emailVerified,
        deliveryMethod: 'firebase_oob',
      );
    }
  }

  Future<AuthUser> refreshVerificationStatus() async {
    var session = await _requireActiveSession();

    // Force-refresh Firebase ID token so updated email_verified claim is fetched.
    final refreshedTokens = await _firebaseGateway.refreshIdToken(
      refreshToken: session.refreshToken,
    );

    final backendResult = await _backendApi.refreshVerificationStatus(
      idToken: refreshedTokens.idToken,
    );

    final isVerified =
        refreshedTokens.emailVerified || backendResult.emailVerified;

    session = session.copyWith(
      idToken: refreshedTokens.idToken,
      refreshToken: refreshedTokens.refreshToken,
      expiresAtEpochMs: refreshedTokens.expiresAtEpochMs,
      emailVerified: isVerified,
    );
    await _tokenStorage.saveSession(session);

    return AuthUser(
      uid: session.uid,
      email: session.email,
      emailVerified: isVerified,
      displayName: session.displayName,
      role: session.role != null ? AuthPortalRoleX.fromApi(session.role) : null,
      profileCompleted: session.profileCompleted,
      pregnancySetupCompleted: session.pregnancySetupCompleted,
    );
  }

  Future<void> sendPasswordResetEmail({required String email}) async {
    await _firebaseGateway.sendPasswordResetEmail(email: email);
  }

  Future<AuthUser> completeProfileSetup({
    required String displayName,
    required AuthPortalRole role,
  }) async {
    var session = await _requireActiveSession();
    if (session.isExpired && session.refreshToken.isNotEmpty) {
      final refreshed = await _firebaseGateway.refreshIdToken(
        refreshToken: session.refreshToken,
      );
      session = session.copyWith(
        idToken: refreshed.idToken,
        refreshToken: refreshed.refreshToken,
        expiresAtEpochMs: refreshed.expiresAtEpochMs,
      );
    }

    final existing = await _backendApi.getUserProfile(idToken: session.idToken);
    final profile = existing ??
        await _backendApi.createUserProfile(
          idToken: session.idToken,
          displayName: displayName,
          role: role,
        );

    final completedAt = DateTime.now().toUtc();
    final updatedSession = session.copyWith(
      displayName: profile.displayName,
      role: profile.role.apiValue,
      profileCompleted: true,
      profileCompletedAtIso: completedAt.toIso8601String(),
    );
    await _tokenStorage.saveSession(updatedSession);

    return AuthUser(
      uid: updatedSession.uid,
      email: updatedSession.email,
      emailVerified: updatedSession.emailVerified,
      displayName: updatedSession.displayName,
      role: profile.role,
      profileCompleted: true,
      profileCompletedAt: completedAt,
      pregnancySetupCompleted: updatedSession.pregnancySetupCompleted,
    );
  }

  Future<AuthUser> markPregnancySetupCompleted() async {
    final session = await _requireActiveSession();
    final updatedSession = session.copyWith(pregnancySetupCompleted: true);
    await _tokenStorage.saveSession(updatedSession);

    return AuthUser(
      uid: updatedSession.uid,
      email: updatedSession.email,
      emailVerified: updatedSession.emailVerified,
      displayName: updatedSession.displayName,
      role: updatedSession.role != null
          ? AuthPortalRoleX.fromApi(updatedSession.role)
          : AuthPortalRole.mom,
      profileCompleted: updatedSession.profileCompleted,
      pregnancySetupCompleted: true,
    );
  }

  Future<String> getValidIdToken({bool forceRefresh = false}) async {
    var session = await _requireActiveSession();
    if ((forceRefresh || session.isExpired) && session.refreshToken.isNotEmpty) {
      final refreshed = await _firebaseGateway.refreshIdToken(
        refreshToken: session.refreshToken,
      );
      session = session.copyWith(
        idToken: refreshed.idToken,
        refreshToken: refreshed.refreshToken,
        expiresAtEpochMs: refreshed.expiresAtEpochMs,
        emailVerified: refreshed.emailVerified,
      );
      await _tokenStorage.saveSession(session);
    }
    return session.idToken;
  }

  Future<void> logout() async {
    try {
      final session = await _tokenStorage.readSession();
      if (session != null && session.idToken.isNotEmpty) {
        var activeToken = session.idToken;
        if (session.isExpired && session.refreshToken.isNotEmpty) {
          final refreshed = await _firebaseGateway.refreshIdToken(
            refreshToken: session.refreshToken,
          );
          activeToken = refreshed.idToken;
        }
        await _backendApi.logout(idToken: activeToken);
      }
    } catch (_) {
      // Never block local sign-out if network or token revocation fails.
    } finally {
      try {
        await _firebaseGateway.signOut();
      } catch (_) {}
      await _tokenStorage.clearSession();
    }
  }

  Future<PersistedAuthSession> _requireActiveSession() async {
    final session = await _tokenStorage.readSession();
    if (session == null || session.idToken.isEmpty) {
      throw const AuthException(
        message: 'Your session has expired. Please sign in again.',
        code: 'NO_SESSION',
        isExpiredSession: true,
      );
    }
    return session;
  }
}
