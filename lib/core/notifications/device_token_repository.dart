import '../network/authenticated_api_client.dart';

/// Backend token lifecycle adapter. A platform-specific FCM provider may pass
/// a token here once Firebase Messaging is configured; this class never
/// creates or logs tokens and is safe to use during logout/account switching.
class DeviceTokenRepository {
  DeviceTokenRepository({AuthenticatedApiClient? client})
    : _client = client ?? AuthenticatedApiClient();

  final AuthenticatedApiClient _client;

  Future<void> register({required String token, required String platform}) async {
    if (token.trim().length < 20) return;
    await _client.postJson(
      '/notifications/device-tokens',
      body: {'token': token.trim(), 'platform': platform},
    );
  }

  Future<void> revoke({required String token, required String platform}) async {
    if (token.trim().length < 20) return;
    await _client.postJson(
      '/notifications/device-tokens/revoke',
      body: {'token': token.trim(), 'platform': platform},
    );
  }

  Future<void> revokeAll() async {
    await _client.deleteJson('/notifications/device-tokens/all');
  }
}
