import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/core/data/backend_models.dart';
import 'package:momcareai/core/data/backend_repositories.dart';
import 'package:momcareai/core/data/family_context_store.dart';
import 'package:momcareai/features/dad/mom_updates/dad_shared_health_records_view.dart';
import 'package:momcareai/features/mom/health/health_repositories.dart';
import 'package:momcareai/features/mom/health/health_tracking_store.dart';

class _RecordsRepository implements HealthRecordRepository {
  int fetchCalls = 0;
  int downloadCalls = 0;

  @override
  Future<List<MedicalRecordItem>> fetchRecords() async {
    fetchCalls++;
    return [
      MedicalRecordItem(
        id: 'shared-record-1',
        title: 'Shared scan',
        category: HealthRecordCategory.ultrasoundScanReports,
        recordDate: DateTime(2026, 12, 17),
        attachment: const RecordAttachment(
          fileName: 'scan.pdf',
          fileType: 'PDF',
          storagePath: 'health_records/mom-1/shared-record-1/file.pdf',
        ),
      ),
    ];
  }

  @override
  Future<Uint8List> downloadAttachment(String recordId) async {
    downloadCalls++;
    return Uint8List.fromList('%PDF synthetic'.codeUnits);
  }

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

FamilyContextStore _store({bool healthRecordsShared = false}) =>
    FamilyContextStore(
      userRepository: InMemoryUserProfileDataRepository(
        initialProfile: UserProfileModel(
          uid: 'dad-1',
          displayName: 'Dad',
          role: 'dad',
          familyId: 'family-1',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      ),
      familyRepository: InMemoryFamilyDataRepository(
        initialFamily: FamilyModel(
          familyId: 'family-1',
          momUid: 'mom-1',
          dadUid: 'dad-1',
          ownerUid: 'mom-1',
          status: 'active',
          createdAt: DateTime(2026),
        ),
      ),
      pregnancyRepository: InMemoryPregnancyDataRepository(),
      sharingRepository: InMemorySharingDataRepository(
        initialPermissions: SharingPermissionsModel(
          healthRecords: healthRecordsShared,
        ),
      ),
    );

void main() {
  testWidgets('Dad cannot fetch or see records until Mom enables sharing', (
    tester,
  ) async {
    final store = _store();
    final repository = _RecordsRepository();
    await store.loadAll();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DadSharedHealthRecordsView(
            familyContextStore: store,
            repository: repository,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mom has not shared health records.'), findsOneWidget);
    expect(find.text('Shared scan'), findsNothing);
    expect(repository.fetchCalls, 0);

    await store.updateSharing(
      'family-1',
      const SharingPermissionsModel(healthRecords: true),
    );
    await tester.pumpAndSettle();
    expect(find.text('Shared scan'), findsOneWidget);
    expect(repository.fetchCalls, 1);
  });

  testWidgets('Dad attachment button downloads through the authorized repo', (
    tester,
  ) async {
    const pdfChannel = MethodChannel('momcareai/pdf');
    final renderedPixel = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      pdfChannel,
      (call) async => <String, dynamic>{
        'count': 2,
        'image': Uint8List.fromList(renderedPixel),
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        pdfChannel,
        null,
      );
    });
    final store = _store(healthRecordsShared: true);
    final repository = _RecordsRepository();
    await store.loadAll();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DadSharedHealthRecordsView(
            familyContextStore: store,
            repository: repository,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open scan.pdf'));
    await tester.pumpAndSettle();

    expect(repository.downloadCalls, 1);
    expect(find.text('1 / 2'), findsOneWidget);
    await store.updateSharing('family-1', const SharingPermissionsModel());
    await tester.pumpAndSettle();
    expect(find.text('Open scan.pdf'), findsNothing);
    expect(find.text('scan.pdf'), findsNothing);
    expect(find.text('Shared scan'), findsNothing);
  });
}
