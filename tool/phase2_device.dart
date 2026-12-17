import 'package:momcareai/features/mom/health/private_pdf.dart';
// Isolated, read-only Android smoke test. The host holds the synthetic sessions.
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/core/data/backend_repositories.dart';
import 'package:momcareai/core/data/family_context_store.dart';
import 'package:momcareai/core/network/authenticated_api_client.dart';
import 'package:momcareai/features/mom/health/health_repositories.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      home: Scaffold(
        body: Center(child: Text('Checking synthetic family records…')),
      ),
    ),
  );
  const base = 'http://127.0.0.1:18947';
  AuthenticatedApiClient client(String role) => AuthenticatedApiClient(
    baseUrl: '$base/$role',
    tokenProvider: ({bool forceRefresh = false}) async => 'qa',
  );
  final control = client('check');
  try {
    String? family;
    DateTime? due;
    for (final role in ['mom', 'dad']) {
      final api = client(role);
      final store = FamilyContextStore(
        userRepository: BackendUserProfileDataRepository(apiClient: api),
        familyRepository: BackendFamilyDataRepository(apiClient: api),
        sharingRepository: BackendSharingDataRepository(apiClient: api),
        pregnancyRepository: BackendPregnancyDataRepository(apiClient: api),
      );
      await store.loadAll();
      final pregnancy = store.pregnancyProfile;
      if (store.errorMessage != null ||
          store.userProfile?.role != role ||
          store.family?.dadUid == null ||
          pregnancy == null ||
          pregnancy.expectedDueDate == null) {
        throw StateError('family');
      }
      if (role == 'mom') {
        family = pregnancy.familyId;
        due = pregnancy.expectedDueDate;
        if (pregnancy.localExtras?.notes != 'private') {
          throw StateError('private');
        }
      } else {
        if (pregnancy.familyId != family ||
            pregnancy.expectedDueDate != due ||
            pregnancy.localExtras != null) {
          throw StateError('sharing');
        }
        final records = BackendHealthRecordRepository(apiClient: api);
        final record = (await records.fetchRecords()).single;
        final data = await records.downloadAttachment(record.id);
        if (!String.fromCharCodes(data).startsWith('%PDF')) {
          throw StateError('file');
        }
        final (pages, png) = await renderPrivatePage(data, 0);
        if (pages != 1 || png.length < 100 || png.first != 137) {
          throw StateError('page');
        }
        png.fillRange(0, png.length, 0);
        data.fillRange(0, data.length, 0);
        await control.getJson('/revoke');
        await store.loadAll(forceRefresh: true);
        if (store.errorMessage != null ||
            store.sharingPermissions?.healthRecords != false ||
            store.pregnancyProfile != null) {
          throw StateError('revocation');
        }
        try {
          await records.downloadAttachment(record.id);
          throw StateError('download');
        } on BackendApiException catch (e) {
          if (e.statusCode != 403) rethrow;
        }
      }
      store.reset();
      if (store.userProfile != null ||
          store.family != null ||
          store.pregnancyProfile != null ||
          store.sharingPermissions != null) {
        throw StateError('reset');
      }
      store.dispose();
    }
    await control.getJson('/passed');
  } catch (e) {
    await control.getJson('/failed?kind=${e.runtimeType}');
  }
}
