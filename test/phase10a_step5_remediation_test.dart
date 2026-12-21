import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/app/localization/app_localizations.dart';
import 'package:momcareai/core/network/authenticated_api_client.dart';
import 'package:momcareai/core/network/api_client.dart';
import 'package:momcareai/features/mom/health/backend_health_models.dart';
import 'package:momcareai/features/mom/health/health_entry_screen.dart';
import 'package:momcareai/features/mom/health/health_records_screen.dart';
import 'package:momcareai/features/mom/health/health_repositories.dart';
import 'package:momcareai/features/mom/health/health_tracking_store.dart';
import 'package:momcareai/features/mom/health/mom_health_data.dart';
import 'package:momcareai/features/mom/health/mom_health_view.dart';

Widget _app(Widget child) => MaterialApp(
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      theme: ThemeData.light(useMaterial3: true),
      home: Material(child: child),
    );

MedicalRecordItem _record({
  String title = 'Mom A report',
  String id = 'record-a',
}) => MedicalRecordItem(
      id: id,
      title: title,
      category: HealthRecordCategory.labReports,
      recordDate: DateTime(2026, 12, 1),
      attachment: const RecordAttachment(
        fileName: 'report.png',
        fileType: 'PNG',
        contentType: 'image/png',
        storagePath: 'private/should-never-be-opened-directly/report.png',
      ),
    );

class _FakeHealthRecordRepository implements HealthRecordRepository {
  _FakeHealthRecordRepository({
    this.records = const [],
    this.fetchError,
    this.fetchCompleter,
  });

  final List<MedicalRecordItem> records;
  final Object? fetchError;
  final Completer<List<MedicalRecordItem>>? fetchCompleter;
  int downloadCalls = 0;

  @override
  Future<List<MedicalRecordItem>> fetchRecords() async {
    if (fetchCompleter != null) return fetchCompleter!.future;
    if (fetchError != null) throw fetchError!;
    return records;
  }

  @override
  Future<MedicalRecordItem> createRecord(MedicalRecordItem record) async => record;

  @override
  Future<MedicalRecordItem> updateRecord(
    MedicalRecordItem record, {
    bool clearAttachment = false,
  }) async =>
      record;

  @override
  Future<void> deleteRecord(String recordId) async {}

  @override
  Future<MedicalRecordItem> uploadAttachment(
    String recordId,
    RecordAttachment attachment,
  ) async =>
      records.first;

  @override
  Future<Uint8List> downloadAttachment(String recordId) async {
    downloadCalls++;
    return Uint8List.fromList(const [
      137,
      80,
      78,
      71,
      13,
      10,
      26,
      10,
      0,
      0,
      0,
      13,
      73,
      72,
      68,
      82,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      1,
      8,
      6,
      0,
      0,
      0,
      31,
      21,
      196,
      137,
      0,
      0,
      0,
      13,
      73,
      68,
      65,
      84,
      8,
      215,
      99,
      248,
      207,
      240,
      31,
      0,
      5,
      0,
      1,
      255,
      137,
      153,
      61,
      29,
      0,
      0,
      0,
      0,
      73,
      69,
      78,
      68,
      174,
      66,
      96,
      130,
    ]);
  }

  @override
  Future<MedicalRecordItem> removeAttachment(String recordId) async => records.first;

  @override
  Future<MedicalRecordItem> analyzeRecord(
    String recordId, {
    String language = 'en',
    bool force = false,
  }) async =>
      records.firstWhere((r) => r.id == recordId, orElse: () => records.first);
}

class _FakeVitalsRepository implements VitalsRepository {
  final List<VitalReadingEntry> readings = [];
  Completer<List<VitalReadingEntry>>? fetchCompleter;
  int createCalls = 0;

  @override
  Future<List<VitalReadingEntry>> fetchVitals() =>
      fetchCompleter?.future ?? Future.value(List.of(readings));

  @override
  Future<VitalReadingEntry> createVital(VitalPayload payload) async {
    createCalls++;
    final reading = VitalReadingEntry(
      id: 'vital-$createCalls',
      kind: payload.kind,
      value: payload.value,
      unit: payload.unit,
      recordedAt: payload.recordedAt,
      notes: payload.notes,
    );
    readings.insert(0, reading);
    return reading;
  }

  @override
  Future<VitalReadingEntry> updateVital(
    String vitalId,
    VitalPayload payload,
  ) async {
    final index = readings.indexWhere((reading) => reading.id == vitalId);
    final updated = VitalReadingEntry(
      id: vitalId,
      kind: payload.kind,
      value: payload.value,
      unit: payload.unit,
      recordedAt: payload.recordedAt,
      notes: payload.notes,
    );
    if (index >= 0) readings[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteVital(String vitalId) async {
    readings.removeWhere((reading) => reading.id == vitalId);
  }
}

class _PagedJsonClient implements HttpJsonClient {
  _PagedJsonClient(this.pages);

  final List<Map<String, dynamic>> pages;
  final List<Uri> requests = [];

  @override
  Future<Map<String, dynamic>> requestJson({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    requests.add(uri);
    return pages[requests.length - 1];
  }
}

void main() {
  setUp(() => LocalHealthTrackingStore.instance.clearForAccountChange());

  testWidgets(
    'default records navigation passes the effective repository to attachment preview',
    (tester) async {
      final repository = _FakeHealthRecordRepository(records: [_record()]);
      await tester.pumpWidget(_app(HealthRecordsScreen(repository: repository)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mom A report'));
      await tester.pumpAndSettle();

      expect(repository.downloadCalls, 1);
      expect(find.byType(Image), findsOneWidget);
    },
  );

  testWidgets(
    'backend failure clears stale records instead of showing another account data',
    (tester) async {
      LocalHealthTrackingStore.instance.addMedicalRecord(_record());
      final repository = _FakeHealthRecordRepository(
        fetchError: StateError('backend unavailable'),
      );

      await tester.pumpWidget(_app(HealthRecordsScreen(repository: repository)));
      await tester.pumpAndSettle();

      expect(find.text('Mom A report'), findsNothing);
      expect(find.textContaining('Unable to sync records'), findsOneWidget);
      expect(LocalHealthTrackingStore.instance.medicalRecords, isEmpty);
    },
  );

  testWidgets(
    'account change clears screen cache and rejects an in-flight old-account response',
    (tester) async {
      final store = LocalHealthTrackingStore.instance;
      final fetchCompleter = Completer<List<MedicalRecordItem>>();
      final repository = _FakeHealthRecordRepository(
        fetchCompleter: fetchCompleter,
      );

      await tester.pumpWidget(_app(HealthRecordsScreen(repository: repository)));
      await tester.pump();

      // Simulate logout/account switch before Mom A's request finishes.
      store.clearForAccountChange();
      fetchCompleter.complete([_record()]);
      await tester.pumpAndSettle();

      expect(find.text('Mom A report'), findsNothing);
      expect(store.medicalRecords, isEmpty);
    },
  );

  testWidgets(
    'account change removes records already cached by a mounted screen',
    (tester) async {
      final store = LocalHealthTrackingStore.instance;
      final repository = _FakeHealthRecordRepository(records: [_record()]);

      await tester.pumpWidget(_app(HealthRecordsScreen(repository: repository)));
      await tester.pumpAndSettle();
      expect(find.text('Mom A report'), findsOneWidget);

      store.clearForAccountChange();
      await tester.pumpAndSettle();

      expect(find.text('Mom A report'), findsNothing);
      expect(store.medicalRecords, isEmpty);
    },
  );

  testWidgets(
    'medical record history reflects records added and deleted after loading',
    (tester) async {
      final store = LocalHealthTrackingStore.instance;
      final repository = _FakeHealthRecordRepository(records: [_record()]);

      await tester.pumpWidget(_app(HealthRecordsScreen(repository: repository)));
      await tester.pumpAndSettle();
      expect(find.text('Mom A report'), findsOneWidget);

      store.addMedicalRecord(
        _record(title: 'Recently added record', id: 'record-b'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Recently added record'), findsOneWidget);

      store.deleteMedicalRecord('record-a');
      await tester.pumpAndSettle();
      expect(find.text('Mom A report'), findsNothing);
      expect(find.text('Recently added record'), findsOneWidget);
    },
  );

  testWidgets(
    'Mom Health Reports history reflects record additions and deletions',
    (tester) async {
      final store = LocalHealthTrackingStore.instance;
      final tab = ValueNotifier<MomHealthTab>(MomHealthTab.reports);
      addTearDown(tab.dispose);

      await tester.pumpWidget(_app(MomHealthView(tabNotifier: tab)));
      await tester.pumpAndSettle();

      store.addMedicalRecord(
        _record(title: 'New report in history', id: 'record-b'),
      );
      await tester.pumpAndSettle();
      expect(find.text('New report in history'), findsOneWidget);

      store.deleteMedicalRecord('record-b');
      await tester.pumpAndSettle();
      expect(find.text('New report in history'), findsNothing);
    },
  );

  testWidgets(
    'Health Entry saves weight through the shared vitals repository',
    (tester) async {
      final repository = _FakeVitalsRepository();
      await tester.pumpWidget(
        _app(HealthEntryScreen(vitalsRepository: repository)),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Reading / Value *'),
        '72.3',
      );
      await tester.tap(find.text('Save Entry'));
      await tester.pumpAndSettle();

      expect(repository.createCalls, 1);
      expect(LocalHealthTrackingStore.instance.vitalReadings.single.value, '72.3');
      expect(find.textContaining('72.3 kg'), findsOneWidget);

      await tester.ensureVisible(find.byIcon(Icons.edit_outlined));
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Reading / Value *'),
        '73.1',
      );
      await tester.tap(find.text('Update Entry'));
      await tester.pumpAndSettle();

      expect(repository.readings.single.value, '73.1');
      expect(LocalHealthTrackingStore.instance.vitalReadings.single.value, '73.1');
      expect(find.textContaining('73.1 kg'), findsOneWidget);

      await tester.ensureVisible(find.byIcon(Icons.delete_outline_rounded));
      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.pumpAndSettle();
      expect(repository.readings, isEmpty);
      expect(LocalHealthTrackingStore.instance.vitalReadings, isEmpty);
    },
  );

  test('Mom Health tracker summary reads the latest saved backend vital', () async {
    final repository = _FakeVitalsRepository()
      ..readings.add(
        VitalReadingEntry(
          id: 'vital-from-health-entry',
          kind: VitalKind.weight,
          value: '72.3',
          unit: 'kg',
          recordedAt: DateTime(2026, 12, 17),
        ),
      );

    final summary = await MomHealthDataSource.loadBackendSummary(repository);

    expect(
      summary.vitals.firstWhere((metric) => metric.id == 'weight').value,
      '72.3',
    );
    expect(summary.vitalReadings.single.value, '72.3');
    expect(LocalHealthTrackingStore.instance.vitalReadings, isEmpty);
  });

  test('late health summary response cannot repopulate another account store', () async {
    final store = LocalHealthTrackingStore.instance;
    final repository = _FakeVitalsRepository()
      ..fetchCompleter = Completer<List<VitalReadingEntry>>();

    final pendingSummary = MomHealthDataSource.loadBackendSummary(repository);
    store.clearForAccountChange();
    store.replaceVitalReadings([
      VitalReadingEntry(
        id: 'mom-b-vital',
        kind: VitalKind.weight,
        value: '55',
        unit: 'kg',
        recordedAt: DateTime(2026, 12, 17),
      ),
    ]);
    repository.fetchCompleter!.complete([
      VitalReadingEntry(
        id: 'mom-a-vital',
        kind: VitalKind.weight,
        value: '72',
        unit: 'kg',
        recordedAt: DateTime(2026, 12, 16),
      ),
    ]);

    final lateSummary = await pendingSummary;

    expect(lateSummary.vitalReadings.single.id, 'mom-a-vital');
    expect(store.vitalReadings.single.id, 'mom-b-vital');
  });

  test('account-change clearing removes all in-memory health data', () {
    final store = LocalHealthTrackingStore.instance;
    store.addMedicalRecord(_record());
    store.addVitalReading(
      VitalReadingEntry(
        id: 'vital-a',
        kind: VitalKind.weight,
        value: '62',
        unit: 'kg',
        recordedAt: DateTime(2026, 12, 1),
      ),
    );

    store.clearForAccountChange();

    expect(store.medicalRecords, isEmpty);
    expect(store.vitalReadings, isEmpty);
  });

  test('invalid backend dates are rejected instead of replaced with now', () {
    expect(
      () => BackendHealthRecord.fromJson({
        'record_id': 'record-a',
        'title': 'Invalid',
        'category': 'lab_reports',
        'record_date': 'not-a-date',
      }),
      throwsFormatException,
    );
  });

  test('health record repository follows next_cursor pagination', () async {
    final client = _PagedJsonClient([
      {
        'records': [
          {
            'record_id': 'record-a',
            'title': 'A',
            'category': 'lab_reports',
            'record_date': '2026-12-01',
          },
        ],
        'next_cursor': 'record-a',
        'has_more': true,
      },
      {
        'records': [
          {
            'record_id': 'record-b',
            'title': 'B',
            'category': 'lab_reports',
            'record_date': '2026-12-02',
          },
        ],
        'next_cursor': null,
        'has_more': false,
      },
    ]);
    final api = AuthenticatedApiClient(
      httpClient: client,
      tokenProvider: ({bool forceRefresh = false}) async => 'test-token',
      baseUrl: 'https://example.test',
    );

    final records = await BackendHealthRecordRepository(apiClient: api).fetchRecords();

    expect(records.map((record) => record.id), ['record-a', 'record-b']);
    expect(client.requests[1].queryParameters['cursor'], 'record-a');
  });
}
