import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/core/data/backend_models.dart';
import 'package:momcareai/core/data/backend_repositories.dart';
import 'package:momcareai/core/data/family_context_store.dart';
import 'package:momcareai/core/data/pregnancy_calculations.dart';
import 'package:momcareai/core/network/api_client.dart';
import 'package:momcareai/core/network/authenticated_api_client.dart';
import 'package:momcareai/features/mom/ai_assistant/mom_assistant_view.dart';
import 'package:momcareai/features/mom/health/pregnancy_tracker_screen.dart';
import 'package:momcareai/features/mom/home/mom_home_screen.dart';
import 'package:momcareai/features/mom/home/widgets/liquid_glass_bottom_nav.dart';

class _PregnancyFakeServer implements HttpJsonClient {
  Map<String, dynamic>? userProfile;
  Map<String, dynamic>? family;
  Map<String, dynamic>? pregnancyProfile;
  int createFamilyCalls = 0;
  int createPregnancyCalls = 0;
  int updatePregnancyCalls = 0;
  bool failNetwork = false;
  bool failAuth = false;

  @override
  Future<Map<String, dynamic>> requestJson({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    if (failNetwork) {
      throw const ApiException(
        message: 'Unable to reach the server.',
        code: 'NETWORK_UNAVAILABLE',
      );
    }
    if (failAuth) {
      throw const ApiException(
        message: 'Invalid token.',
        statusCode: 401,
      );
    }

    if (uri.path.endsWith('/users/profile')) {
      if (userProfile == null) {
        throw const ApiException(message: 'Not found', statusCode: 404);
      }
      return Map<String, dynamic>.from(userProfile!);
    }

    if (uri.path.endsWith('/families/')) {
      createFamilyCalls++;
      family = {
        'family_id': 'fam-100',
        'mom_uid': 'mom-1',
        'dad_uid': null,
        'status': 'pending',
        'created_at': '2026-12-16T00:00:00Z',
      };
      if (userProfile != null) {
        userProfile = {...userProfile!, 'family_id': 'fam-100'};
      }
      return Map<String, dynamic>.from(family!);
    }

    if (uri.path.endsWith('/families/fam-100')) {
      if (family == null) {
        throw const ApiException(message: 'Not found', statusCode: 404);
      }
      return Map<String, dynamic>.from(family!);
    }

    if (uri.path.endsWith('/families/fam-100/sharing')) {
      return {
        'success': true,
        'permissions': {'pregnancy_profile': true},
      };
    }

    if (uri.path.endsWith('/families/fam-100/pregnancy')) {
      if (method == 'GET') {
        if (pregnancyProfile == null) {
          throw const ApiException(message: 'Not found', statusCode: 404);
        }
        return {'success': true, 'profile': pregnancyProfile};
      }
      if (method == 'POST') {
        createPregnancyCalls++;
        pregnancyProfile = {
          'family_id': 'fam-100',
          ...?body,
          'created_at': '2026-12-16T00:00:00Z',
          'updated_at': '2026-12-16T00:00:00Z',
          'pregnancy_progress': {
            'gestational_days': 112,
            'pregnancy_week': 16,
            'remaining_days': 168,
          },
        };
        return {'success': true, 'profile': pregnancyProfile};
      }
      if (method == 'PATCH') {
        updatePregnancyCalls++;
        pregnancyProfile = {
          ...?pregnancyProfile,
          ...?body,
          'updated_at': '2026-12-16T01:00:00Z',
        };
        return {'success': true, 'profile': pregnancyProfile};
      }
    }

    return <String, dynamic>{};
  }
}

FamilyContextStore _buildStore(_PregnancyFakeServer server) {
  final client = AuthenticatedApiClient(
    httpClient: server,
    baseUrl: 'http://10.0.2.2:8000/api/v1',
    tokenProvider: ({bool forceRefresh = false}) async => 'mom-token',
  );
  return FamilyContextStore(
    userRepository: BackendUserProfileDataRepository(apiClient: client),
    familyRepository: BackendFamilyDataRepository(apiClient: client),
    pregnancyRepository: BackendPregnancyDataRepository(apiClient: client),
    sharingRepository: BackendSharingDataRepository(apiClient: client),
  );
}

void main() {
  test('PregnancyCalculations computes accurate week, trimester, and date boundaries', () {
    final lmp = DateTime(2026, 9, 1);
    final ref = DateTime(2026, 12, 22); // 112 days after Sept 1 = Week 16, Day 0
    final stats = PregnancyCalculations.calculate(
      lastMenstrualPeriod: lmp,
      referenceDate: ref,
    );

    expect(stats.currentWeek, 16);
    expect(stats.dayInWeek, 0);
    expect(stats.trimesterLabel, '2nd Trimester');
    expect(stats.daysRemaining, 168);

    // 1st Trimester check
    final early = PregnancyCalculations.calculate(
      lastMenstrualPeriod: DateTime(2026, 11, 1),
      referenceDate: DateTime(2026, 12, 13),
    );
    expect(early.currentWeek, 6);
    expect(early.trimesterLabel, '1st Trimester');

    // 3rd Trimester check
    final late = PregnancyCalculations.calculate(
      lastMenstrualPeriod: DateTime(2026, 5, 1),
      referenceDate: DateTime(2026, 12, 11),
    );
    expect(late.currentWeek, 32);
    expect(late.trimesterLabel, '3rd Trimester');
  });

  test('savePregnancyFromSetup initializes family once, prevents duplicate family, and updates existing pregnancy', () async {
    final server = _PregnancyFakeServer()
      ..userProfile = {
        'uid': 'mom-1',
        'display_name': 'Kavitha',
        'role': 'mom',
        'family_id': null,
        'created_at': '2026-12-16T00:00:00Z',
        'updated_at': '2026-12-16T00:00:00Z',
      };
    final store = _buildStore(server);

    final req1 = PregnancyCreateRequest.fromSetupDates(
      lmpDate: DateTime(2026, 8, 1),
      expectedDueDate: DateTime(2027, 5, 8),
      localExtras: const PregnancySetupExtras(
        pregnancyType: 'singleton',
        pregnancyConfirmation: 'doctorOrScan',
        isFirstPregnancy: true,
        notes: 'Healthy checkup',
      ),
    );

    final saved1 = await store.savePregnancyFromSetup(
      req1,
      partnerEmail: 'dad@example.com',
    );
    expect(server.createFamilyCalls, 1);
    expect(server.createPregnancyCalls, 1);
    expect(saved1.familyId, 'fam-100');
    expect(saved1.localExtras?.pregnancyType, 'singleton');

    // Saving again reuses family_id (no duplicate family creation) and uses PATCH
    final req2 = PregnancyCreateRequest.fromSetupDates(
      lmpDate: DateTime(2026, 8, 5),
      expectedDueDate: DateTime(2027, 5, 12),
    );
    await store.savePregnancyFromSetup(req2, partnerEmail: 'dad@example.com');
    expect(server.createFamilyCalls, 1);
    expect(server.updatePregnancyCalls, 1);
  });

  testWidgets('MomHomeScreen shows incomplete setup, error/retry, real week, and passes real week to MomAssistantView',
      (WidgetTester tester) async {
    final server = _PregnancyFakeServer()
      ..userProfile = {
        'uid': 'mom-1',
        'display_name': 'Kavitha',
        'role': 'mom',
        'family_id': 'fam-100',
        'created_at': '2026-12-16T00:00:00Z',
        'updated_at': '2026-12-16T00:00:00Z',
      }
      ..family = {
        'family_id': 'fam-100',
        'mom_uid': 'mom-1',
        'status': 'active',
        'created_at': '2026-12-16T00:00:00Z',
      }
      ..failNetwork = true;

    final store = _buildStore(server);

    await tester.pumpWidget(
      MaterialApp(
        home: MomHomeScreen(familyContextStore: store),
      ),
    );
    await tester.pumpAndSettle();

    // Network error shows Try Again
    expect(find.text('Try Again'), findsOneWidget);

    // Retry when pregnancy is not yet set up -> empty/incomplete-setup state
    server.failNetwork = false;
    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();

    expect(find.text('No pregnancy profile yet'), findsOneWidget);
    expect(find.text('Set Up Pregnancy'), findsOneWidget);

    // Save real pregnancy profile (16 weeks ago) -> dashboard updates dynamically (never Week 24)
    final lmp16WeeksAgo = DateTime.now().subtract(const Duration(days: 112));
    await store.savePregnancyFromSetup(
      PregnancyCreateRequest.fromSetupDates(lmpDate: lmp16WeeksAgo),
    );
    await tester.pumpAndSettle();

    expect(find.text('Week 16'), findsOneWidget);
    expect(find.text('Week 24'), findsNothing);
    expect(find.text('Sample Preview'), findsNothing);

    // Navigate to AI tab -> MomAssistantView receives real week 16 context
    await tester.tap(
      find.descendant(
        of: find.byType(LiquidGlassBottomNavBar),
        matching: find.byIcon(Icons.auto_awesome_rounded),
      ),
    );
    await tester.pumpAndSettle();

    final aiView = tester.widget<MomAssistantView>(find.byType(MomAssistantView));
    expect(aiView.pregnancyContext?.week, 16);
    expect(aiView.pregnancyContext?.trimester, '2nd Trimester');
  });

  testWidgets('PregnancyTrackerScreen renders persisted backend pregnancy week and trimester',
      (WidgetTester tester) async {
    final lmp10WeeksAgo = DateTime.now().subtract(const Duration(days: 72));
    final server = _PregnancyFakeServer()
      ..userProfile = {
        'uid': 'mom-1',
        'display_name': 'Kavitha',
        'role': 'mom',
        'family_id': 'fam-100',
        'created_at': '2026-12-16T00:00:00Z',
        'updated_at': '2026-12-16T00:00:00Z',
      }
      ..family = {
        'family_id': 'fam-100',
        'mom_uid': 'mom-1',
        'status': 'active',
        'created_at': '2026-12-16T00:00:00Z',
      };
    final store = _buildStore(server);
    await store.savePregnancyFromSetup(
      PregnancyCreateRequest.fromSetupDates(lmpDate: lmp10WeeksAgo),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PregnancyTrackerScreen(familyContextStore: store),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Week 10'), findsOneWidget);
    expect(find.text('1st Trimester'), findsOneWidget);
  });
}
