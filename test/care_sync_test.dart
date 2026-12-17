import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:momcareai/core/data/care_sync.dart';
import 'package:momcareai/core/network/authenticated_api_client.dart';
import 'package:momcareai/core/security/account_session_cleanup.dart';
import 'package:momcareai/features/mom/health/health_tracking_store.dart';
import 'package:momcareai/features/postpartum/postpartum_store.dart';

typedef Json = Map<String, dynamic>;

class _Client extends AuthenticatedApiClient {
  final sections = <String, Json>{};
  int writes = 0;
  bool offline = false;
  Completer<void>? wait;
  @override
  Future<Json> getJson(
    String path, {
    Map<String, String>? queryParameters,
  }) async {
    await wait?.future;
    return {'uid': 'mom', 'sections': sections};
  }

  @override
  Future<Json> patchJson(String path, {Json? body}) async {
    writes++;
    if (offline) throw StateError('offline');
    final key = path.split('/').last;
    expect(body!['uid'], 'mom');
    final revision = sections[key]?['revision'] ?? 0;
    if (revision != body['revision']) {
      throw const BackendApiException(
        kind: BackendApiErrorKind.conflict,
        message: 'stale',
      );
    }
    return sections[key] = {'revision': revision + 1, 'data': body['data']};
  }
}

void main() {
  final health = LocalHealthTrackingStore.instance;
  final postpartum = LocalPostpartumStore.instance;
  late _Client client;
  late CareSync sync;
  setUp(() {
    client = _Client();
    sync = CareSync(client);
  });
  tearDown(AccountSessionCleanup.clearAll);

  test(
    'retry preserves edits and account reset does not write empty data',
    () async {
      await sync.load('mom', null, null);
      expect(postpartum.vaccinations, isEmpty);
      client.offline = true;
      health.addWaterEntry(3);
      await sync.flush();
      expect(sync.value, CareState.failed);
      expect(health.waterEntries.single.glasses, 3);
      client.offline = false;
      await sync.retry();
      expect(sync.value, CareState.ready);
      final writes = client.writes;
      AccountSessionCleanup.clearAll();
      await Future<void>.delayed(Duration.zero);
      expect(health.waterEntries, isEmpty);
      expect(client.writes, writes);
      await sync.load('mom', DateTime(2026, 1, 1), null);
      expect(health.waterEntries.single.glasses, 3);
      expect(postpartum.babyBirthDate, DateTime(2026, 1, 1));
    },
  );

  test('new remote version never overwrites a pending edit', () async {
    await sync.load('mom', null, null);
    client.sections['wellness'] = {
      'revision': 1,
      'data': health.careSnapshot(),
    };
    health.addWaterEntry();
    await sync.flush();
    await sync.retry();
    expect(sync.value, CareState.conflict);
    expect(health.waterEntries, isNotEmpty);
    expect(client.sections['wellness']!['revision'], 1);
    await sync.useRemote('wellness');
    expect(sync.value, CareState.ready);
    expect(health.waterEntries, isEmpty);
    health.addWaterEntry(2);
    await sync.flush();
    expect(client.sections['wellness']!['revision'], 2);
  });

  test('logout fences pending reads', () async {
    client.wait = Completer<void>();
    final pending = sync.load('mom', DateTime(2026), null);
    AccountSessionCleanup.clearAll();
    client.wait!.complete();
    await pending;
    expect(postpartum.deliveryDate, isNull);
    expect(sync.value, CareState.ready);
    expect(client.writes, 0);
  });
}
