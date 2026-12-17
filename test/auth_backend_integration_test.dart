import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:momcareai/core/network/api_client.dart';
import 'package:momcareai/core/security/token_storage.dart';
import 'package:momcareai/features/authentication/auth_controller.dart';
import 'package:momcareai/features/authentication/auth_models.dart';
import 'package:momcareai/features/authentication/auth_repository.dart';
import 'package:momcareai/features/authentication/backend_auth_api.dart';
import 'package:momcareai/features/authentication/firebase_auth_gateway.dart';

class _RecordedRequest {
  _RecordedRequest({
    required this.method,
    required this.uri,
    this.headers,
    this.body,
  });

  final String method;
  final Uri uri;
  final Map<String, String>? headers;
  final Map<String, dynamic>? body;
}

class _FakeHttpJsonClient implements HttpJsonClient {
  final List<_RecordedRequest> requests = [];
  final Map<String, Future<Map<String, dynamic>> Function(_RecordedRequest)>
  handlers = {};

  @override
  Future<Map<String, dynamic>> requestJson({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    final req = _RecordedRequest(
      method: method,
      uri: uri,
      headers: headers,
      body: body,
    );
    requests.add(req);

    for (final entry in handlers.entries) {
      if (uri.toString().contains(entry.key)) {
        return entry.value(req);
      }
    }
    return <String, dynamic>{};
  }
}

void main() {
  group('FirebaseRestAuthGateway', () {
    late _FakeHttpJsonClient httpClient;
    late FirebaseRestAuthGateway gateway;

    setUp(() {
      httpClient = _FakeHttpJsonClient();
      gateway = FirebaseRestAuthGateway(
        httpClient: httpClient,
        apiKey: 'test-firebase-api-key',
      );
    });

    test(
      'signInWithEmailPassword authenticates and looks up account',
      () async {
        httpClient.handlers['accounts:signInWithPassword'] = (_) async => {
          'idToken': 'fb-id-token',
          'refreshToken': 'fb-refresh-token',
          'expiresIn': '3600',
        };
        httpClient.handlers['accounts:lookup'] = (_) async => {
          'users': [
            {
              'localId': 'uid-1',
              'email': 'mom@example.com',
              'emailVerified': true,
              'displayName': 'Kavitha',
            },
          ],
        };

        final tokens = await gateway.signInWithEmailPassword(
          email: 'mom@example.com',
          password: 'Password123!',
        );

        expect(tokens.uid, 'uid-1');
        expect(tokens.idToken, 'fb-id-token');
        expect(tokens.refreshToken, 'fb-refresh-token');
        expect(tokens.emailVerified, isTrue);
        expect(tokens.displayName, 'Kavitha');
      },
    );

    test(
      'signInWithEmailPassword maps invalid credentials to AuthException',
      () async {
        httpClient.handlers['accounts:signInWithPassword'] = (_) async {
          throw const ApiException(
            message: 'INVALID_LOGIN_CREDENTIALS',
            statusCode: 400,
            code: 'INVALID_LOGIN_CREDENTIALS',
          );
        };

        expect(
          () => gateway.signInWithEmailPassword(
            email: 'mom@example.com',
            password: 'wrong',
          ),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              'INVALID_CREDENTIALS',
            ),
          ),
        );
      },
    );

    test(
      'signUpWithEmailPassword registers user and updates displayName',
      () async {
        httpClient.handlers['accounts:signUp'] = (_) async => {
          'localId': 'uid-new',
          'idToken': 'new-id-token',
          'refreshToken': 'new-refresh-token',
          'expiresIn': '3600',
        };
        httpClient.handlers['accounts:update'] = (_) async => {};

        final tokens = await gateway.signUpWithEmailPassword(
          email: 'newmom@example.com',
          password: 'Password123!',
          displayName: 'Ananya',
        );

        expect(tokens.uid, 'uid-new');
        expect(tokens.emailVerified, isFalse);
        expect(tokens.displayName, 'Ananya');
        expect(
          httpClient.requests.any(
            (r) => r.uri.path.contains('accounts:update'),
          ),
          isTrue,
        );
      },
    );

    test(
      'refreshIdToken exchanges refresh token and looks up account',
      () async {
        httpClient.handlers['securetoken.googleapis.com'] = (_) async => {
          'id_token': 'refreshed-id-token',
          'refresh_token': 'rotated-refresh-token',
          'expires_in': '3600',
        };
        httpClient.handlers['accounts:lookup'] = (_) async => {
          'users': [
            {
              'localId': 'uid-1',
              'email': 'mom@example.com',
              'emailVerified': true,
            },
          ],
        };

        final tokens = await gateway.refreshIdToken(
          refreshToken: 'old-refresh-token',
        );

        expect(tokens.idToken, 'refreshed-id-token');
        expect(tokens.refreshToken, 'rotated-refresh-token');
        expect(tokens.emailVerified, isTrue);
      },
    );

    test(
      'sendEmailVerification and sendPasswordResetEmail call sendOobCode',
      () async {
        httpClient.handlers['accounts:sendOobCode'] = (_) async => {};

        await gateway.sendEmailVerification(idToken: 'fb-id-token');
        await gateway.sendPasswordResetEmail(email: 'mom@example.com');

        expect(httpClient.requests.length, 2);
        expect(httpClient.requests[0].body?['requestType'], 'VERIFY_EMAIL');
        expect(httpClient.requests[1].body?['requestType'], 'PASSWORD_RESET');
      },
    );
  });

  group('FastApiBackendAuthApi', () {
    late _FakeHttpJsonClient httpClient;
    late FastApiBackendAuthApi api;

    setUp(() {
      httpClient = _FakeHttpJsonClient();
      api = FastApiBackendAuthApi(
        httpClient: httpClient,
        baseUrl: 'http://10.0.2.2:8000/api/v1',
      );
    });

    test('attaches Bearer token for /auth/me, /auth/verification-status, /auth/logout', () async {
      httpClient.handlers['/auth/me'] = (_) async => {'success': true};
      httpClient.handlers['/auth/verification-status'] = (_) async => {
        'uid': 'uid-1',
        'email': 'mom@example.com',
        'email_verified': true,
        'disabled': false,
        'needs_token_refresh': false,
      };
      httpClient.handlers['/auth/logout'] = (_) async => {
        'success': true,
        'message': 'Logged out successfully.',
        'uid': 'uid-1',
      };

      final me = await api.getAuthMe(idToken: 'token-123');
      final status = await api.getVerificationStatus(idToken: 'token-123');
      await api.logout(idToken: 'token-123');

      expect(me['success'], isTrue);
      expect(status.emailVerified, isTrue);
      expect(httpClient.requests.length, 3);
      for (final req in httpClient.requests) {
        expect(req.headers?['Authorization'], 'Bearer token-123');
      }
    });

    test('maps HTTP 401, 403, and network errors to AuthException', () async {
      httpClient.handlers['/auth/me'] = (_) async {
        throw const ApiException(message: 'Unauthorized', statusCode: 401);
      };
      expect(
        () => api.getAuthMe(idToken: 'expired'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.isExpiredSession, 'isExpiredSession', isTrue)
              .having((e) => e.code, 'code', 'UNAUTHORIZED'),
        ),
      );

      httpClient.handlers['/users/mom/dashboard'] = (_) async {
        throw const ApiException(message: 'Forbidden', statusCode: 403);
      };
      expect(
        () => api.verifyPortalAuthorization(
          idToken: 'dad-token',
          role: AuthPortalRole.mom,
        ),
        throwsA(
          isA<AuthException>().having((e) => e.code, 'code', 'FORBIDDEN'),
        ),
      );

      httpClient.handlers['/auth/logout'] = (_) async {
        throw const ApiException(
          message: 'Unable to reach server',
          code: 'NETWORK_UNAVAILABLE',
        );
      };
      expect(
        () => api.logout(idToken: 'token'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.isNetworkError,
            'isNetworkError',
            isTrue,
          ),
        ),
      );
    });
  });

  group('AuthRepository integration with REST + FastAPI mocks', () {
    late _FakeHttpJsonClient httpClient;
    late InMemoryTokenStorage tokenStorage;
    late AuthRepository repository;
    late AuthController controller;

    setUp(() {
      httpClient = _FakeHttpJsonClient();
      tokenStorage = InMemoryTokenStorage();
      repository = AuthRepository(
        firebaseGateway: FirebaseRestAuthGateway(
          httpClient: httpClient,
          apiKey: 'test-firebase-api-key',
        ),
        backendApi: FastApiBackendAuthApi(
          httpClient: httpClient,
          baseUrl: 'http://10.0.2.2:8000/api/v1',
        ),
        tokenStorage: tokenStorage,
      );
      controller = AuthController(repository: repository);
    });

    test(
      'unverified user is routed to emailVerification, not dashboard',
      () async {
        httpClient.handlers['accounts:signInWithPassword'] = (_) async => {
          'idToken': 'fb-id-token',
          'refreshToken': 'fb-refresh-token',
          'expiresIn': '3600',
        };
        httpClient.handlers['accounts:lookup'] = (_) async => {
          'users': [
            {
              'localId': 'uid-unverified',
              'email': 'unverified@example.com',
              'emailVerified': false,
            },
          ],
        };
        httpClient.handlers['/users/profile'] = (_) async => {
          'uid': 'uid-unverified',
          'email': 'unverified@example.com',
          'display_name': 'Mom',
          'role': 'mom',
        };

        final destination = await controller.login(
          email: 'unverified@example.com',
          password: 'Password123!',
          selectedRole: AuthPortalRole.mom,
          rememberMe: true,
        );

        expect(destination, AuthDestination.emailVerification);
        // Should not have called portal authorization for unverified user.
        expect(
          httpClient.requests.any((r) => r.uri.path.contains('/mom/dashboard')),
          isFalse,
        );
      },
    );

    test('getValidIdToken refreshes expired token automatically', () async {
      await tokenStorage.saveSession(
        PersistedAuthSession(
          uid: 'uid-1',
          email: 'mom@example.com',
          idToken: 'stale-token',
          refreshToken: 'refresh-1',
          expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch - 1000,
          emailVerified: true,
          rememberMe: true,
        ),
      );
      httpClient.handlers['securetoken.googleapis.com'] = (_) async => {
        'id_token': 'fresh-token',
        'refresh_token': 'refresh-2',
        'expires_in': '3600',
      };
      httpClient.handlers['accounts:lookup'] = (_) async => {
        'users': [
          {
            'localId': 'uid-1',
            'email': 'mom@example.com',
            'emailVerified': true,
          },
        ],
      };

      final token = await repository.getValidIdToken();
      expect(token, 'fresh-token');
      final saved = await tokenStorage.readSession();
      expect(saved?.idToken, 'fresh-token');
      expect(saved?.refreshToken, 'refresh-2');
    });

    test(
      'late token refresh cannot overwrite a newly signed-in account',
      () async {
        await tokenStorage.saveSession(
          PersistedAuthSession(
            uid: 'mom-a-uid',
            email: 'mom-a@example.test',
            idToken: 'mom-a-old-token',
            refreshToken: 'mom-a-refresh-token',
            expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch + 3600000,
            emailVerified: true,
            rememberMe: true,
          ),
        );
        final refreshStarted = Completer<void>();
        final refreshResponse = Completer<Map<String, dynamic>>();
        httpClient.handlers['securetoken.googleapis.com'] = (_) {
          refreshStarted.complete();
          return refreshResponse.future;
        };
        httpClient.handlers['accounts:lookup'] = (_) async => {
          'users': [
            {
              'localId': 'mom-a-uid',
              'email': 'mom-a@example.test',
              'emailVerified': true,
            },
          ],
        };

        final pendingRefresh = repository.getValidIdToken(forceRefresh: true);
        await refreshStarted.future;
        await tokenStorage.saveSession(
          PersistedAuthSession(
            uid: 'mom-b-uid',
            email: 'mom-b@example.test',
            idToken: 'mom-b-token',
            refreshToken: 'mom-b-refresh-token',
            expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch + 3600000,
            emailVerified: true,
            rememberMe: true,
          ),
        );
        refreshResponse.complete({
          'id_token': 'mom-a-refreshed-token',
          'refresh_token': 'mom-a-rotated-refresh-token',
          'expires_in': '3600',
        });

        await expectLater(
          pendingRefresh,
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              'SESSION_CHANGED',
            ),
          ),
        );
        expect((await tokenStorage.readSession())?.uid, 'mom-b-uid');
        expect((await tokenStorage.readSession())?.idToken, 'mom-b-token');
      },
    );

    test('logout calls backend /auth/logout and clears session even on network failure', () async {
      await tokenStorage.saveSession(
        PersistedAuthSession(
          uid: 'uid-1',
          email: 'mom@example.com',
          idToken: 'active-token',
          refreshToken: 'refresh-1',
          expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch + 3600000,
          emailVerified: true,
          rememberMe: true,
        ),
      );
      httpClient.handlers['/auth/logout'] = (_) async {
        throw const ApiException(
          message: 'Network unavailable',
          code: 'NETWORK_UNAVAILABLE',
        );
      };

      await controller.logout();

      expect(
        httpClient.requests.any((r) => r.uri.path.endsWith('/auth/logout')),
        isTrue,
      );
      expect(await tokenStorage.readSession(), isNull);
      expect(controller.currentUser, isNull);
    });

    test('signUp and sendVerificationEmail trigger Firebase REST VERIFY_EMAIL when backend returns dev_link', () async {
      httpClient.handlers['accounts:signUp'] = (_) async => {
        'localId': 'uid-new',
        'idToken': 'new-id-token',
        'refreshToken': 'new-refresh-token',
        'expiresIn': '3600',
      };
      httpClient.handlers['accounts:update'] = (_) async => {};
      httpClient.handlers['/users/profile'] = (_) async => {
        'uid': 'uid-new',
        'email': 'newmom@example.com',
        'display_name': 'Ananya',
        'role': 'mom',
      };
      httpClient.handlers['/auth/send-verification-email'] = (_) async => {
        'success': true,
        'message': 'Email delivery is not configured.',
        'email': 'newmom@example.com',
        'email_verified': false,
        'delivery_method': 'dev_link',
        'verification_link': 'https://example.com/hidden-oob-link',
      };
      httpClient.handlers['accounts:sendOobCode'] = (_) async => {};

      await controller.signUp(
        fullName: 'Ananya',
        email: 'newmom@example.com',
        password: 'Password123!',
        selectedRole: AuthPortalRole.mom,
      );

      final sendOobCallsDuringSignUp = httpClient.requests
          .where(
            (r) =>
                r.uri.path.contains('accounts:sendOobCode') &&
                r.body?['requestType'] == 'VERIFY_EMAIL',
          )
          .toList();
      expect(sendOobCallsDuringSignUp.length, 1);

      final resendResult = await controller.sendVerificationEmail();
      expect(resendResult.success, isTrue);
      expect(resendResult.deliveryMethod, 'firebase_oob');
      expect(resendResult.verificationLink, isNull);

      final totalSendOobCalls = httpClient.requests
          .where(
            (r) =>
                r.uri.path.contains('accounts:sendOobCode') &&
                r.body?['requestType'] == 'VERIFY_EMAIL',
          )
          .length;
      expect(totalSendOobCalls, 2);
    });

    test('sendVerificationEmail preserves SMTP delivery without duplicate Firebase email', () async {
      await tokenStorage.saveSession(
        PersistedAuthSession(
          uid: 'uid-1',
          email: 'mom@example.com',
          idToken: 'active-token',
          refreshToken: 'refresh-1',
          expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch + 3600000,
          emailVerified: false,
          rememberMe: true,
        ),
      );
      httpClient.handlers['/auth/send-verification-email'] = (_) async => {
        'success': true,
        'message': 'Verification email sent successfully.',
        'email': 'mom@example.com',
        'email_verified': false,
        'delivery_method': 'smtp',
        'verification_link': null,
      };

      final result = await controller.sendVerificationEmail();

      expect(result.success, isTrue);
      expect(result.deliveryMethod, 'smtp');
      expect(
        httpClient.requests.any(
          (r) => r.uri.path.contains('accounts:sendOobCode'),
        ),
        isFalse,
      );
    });

    test(
      'sendVerificationEmail surfaces Firebase delivery failure gracefully',
      () async {
        await tokenStorage.saveSession(
          PersistedAuthSession(
            uid: 'uid-1',
            email: 'mom@example.com',
            idToken: 'active-token',
            refreshToken: 'refresh-1',
            expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch + 3600000,
            emailVerified: false,
            rememberMe: true,
          ),
        );
        httpClient.handlers['/auth/send-verification-email'] = (_) async => {
          'success': true,
          'message': 'Email delivery is not configured.',
          'email': 'mom@example.com',
          'email_verified': false,
          'delivery_method': 'dev_link',
          'verification_link': 'https://example.com/hidden-oob-link',
        };
        httpClient.handlers['accounts:sendOobCode'] = (_) async {
          throw const ApiException(
            message: 'TOO_MANY_ATTEMPTS_TRY_LATER',
            statusCode: 400,
            code: 'TOO_MANY_ATTEMPTS_TRY_LATER',
          );
        };

        expect(
          () => controller.sendVerificationEmail(),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              'TOO_MANY_ATTEMPTS',
            ),
          ),
        );
      },
    );

    test(
      'refreshVerificationStatus refreshes token and updates verified status',
      () async {
        await tokenStorage.saveSession(
          PersistedAuthSession(
            uid: 'uid-1',
            email: 'mom@example.com',
            idToken: 'old-token',
            refreshToken: 'refresh-1',
            expiresAtEpochMs: DateTime.now().millisecondsSinceEpoch + 3600000,
            emailVerified: false,
            rememberMe: true,
            role: 'mom',
          ),
        );
        httpClient.handlers['securetoken.googleapis.com'] = (_) async => {
          'id_token': 'fresh-verified-token',
          'refresh_token': 'refresh-2',
          'expires_in': '3600',
        };
        httpClient.handlers['accounts:lookup'] = (_) async => {
          'users': [
            {
              'localId': 'uid-1',
              'email': 'mom@example.com',
              'emailVerified': true,
            },
          ],
        };
        httpClient.handlers['/auth/verification-refresh'] = (_) async => {
          'success': true,
          'message': 'Email verification confirmed and ID token is up to date.',
          'email_verified': true,
          'token_email_verified': true,
          'token_refreshed': true,
        };

        final user = await controller.refreshVerificationStatus();

        expect(user.emailVerified, isTrue);
        final saved = await tokenStorage.readSession();
        expect(saved?.idToken, 'fresh-verified-token');
        expect(saved?.emailVerified, isTrue);
      },
    );
  });
}
