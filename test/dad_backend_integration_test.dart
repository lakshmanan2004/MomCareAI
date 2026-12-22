import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momcareai/core/data/backend_repositories.dart';
import 'package:momcareai/core/data/family_context_store.dart';
import 'package:momcareai/core/network/api_client.dart';
import 'package:momcareai/core/network/authenticated_api_client.dart';
import 'package:momcareai/features/dad/ai_chat/dad_ai_assistant_view.dart';
import 'package:momcareai/features/dad/ai_chat/dad_assistant_service.dart';
import 'package:momcareai/features/dad/home/dad_home_screen.dart';
import 'package:momcareai/features/dad/profile/dad_profile_view.dart';
import 'package:momcareai/features/mom/home/widgets/liquid_glass_bottom_nav.dart';

class _DadFakeServer implements HttpJsonClient {
  Map<String, dynamic>? dadProfile;
  Map<String, dynamic>? family;
  Map<String, dynamic>? pregnancyProfile;
  bool pregnancySharingEnabled = false;
  int createFamilyCalls = 0;
  int patchUserCalls = 0;

  @override
  Future<Map<String, dynamic>> requestJson({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    if (uri.path.endsWith('/users/profile')) {
      if (method == 'GET') {
        if (dadProfile == null) {
          throw const ApiException(message: 'Not found', statusCode: 404);
        }
        return Map<String, dynamic>.from(dadProfile!);
      }
      if (method == 'PATCH') {
        patchUserCalls++;
        dadProfile = {
          ...?dadProfile,
          ...?body,
          'updated_at': '2026-12-16T01:00:00Z',
        };
        return Map<String, dynamic>.from(dadProfile!);
      }
    }

    if (uri.path.endsWith('/families/')) {
      createFamilyCalls++;
      throw const ApiException(message: 'Forbidden for dad', statusCode: 403);
    }

    if (uri.path.endsWith('/families/fam-1')) {
      if (family == null) {
        throw const ApiException(message: 'Not found', statusCode: 404);
      }
      return Map<String, dynamic>.from(family!);
    }

    if (uri.path.endsWith('/families/fam-1/sharing')) {
      return {
        'success': true,
        'permissions': {'pregnancy_profile': pregnancySharingEnabled},
      };
    }

    if (uri.path.endsWith('/families/fam-1/pregnancy')) {
      if (!pregnancySharingEnabled) {
        throw const ApiException(
          message: 'Mom has not allowed pregnancy profile sharing.',
          statusCode: 403,
        );
      }
      if (pregnancyProfile == null) {
        throw const ApiException(
          message: 'Pregnancy profile not found.',
          statusCode: 404,
        );
      }
      return {'success': true, 'profile': pregnancyProfile};
    }

    return <String, dynamic>{};
  }
}

FamilyContextStore _buildDadStore(_DadFakeServer server) {
  final client = AuthenticatedApiClient(
    httpClient: server,
    baseUrl: 'http://10.0.2.2:8000/api/v1',
    tokenProvider: ({bool forceRefresh = false}) async => 'dad-token',
  );
  return FamilyContextStore(
    userRepository: BackendUserProfileDataRepository(apiClient: client),
    familyRepository: BackendFamilyDataRepository(apiClient: client),
    pregnancyRepository: BackendPregnancyDataRepository(apiClient: client),
    sharingRepository: BackendSharingDataRepository(apiClient: client),
  );
}

void main() {
  testWidgets('Unlinked Dad sees unlinked empty state and never creates family or shows Week 24',
      (WidgetTester tester) async {
    final server = _DadFakeServer()
      ..dadProfile = {
        'uid': 'dad-1',
        'email': 'arun@example.com',
        'display_name': 'Arun',
        'role': 'dad',
        'family_id': null,
        'created_at': '2026-12-16T00:00:00Z',
        'updated_at': '2026-12-16T00:00:00Z',
      };
    final store = _buildDadStore(server);

    await tester.pumpWidget(
      MaterialApp(
        home: DadHomeScreen(
          aiService: const MockDadAssistantService(),
          familyContextStore: store,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Partner Not Linked Yet'), findsOneWidget);
    expect(find.text('Week 24'), findsNothing);
    expect(find.text('Sample Preview'), findsNothing);
    expect(server.createFamilyCalls, 0);
  });

  testWidgets('Linked Dad handles 403 disabled sharing, 404 missing pregnancy, and permitted live week + resume refresh',
      (WidgetTester tester) async {
    final lmp18WeeksAgo = DateTime.now().subtract(const Duration(days: 126));
    final lmpIso =
        '${lmp18WeeksAgo.year.toString().padLeft(4, '0')}-${lmp18WeeksAgo.month.toString().padLeft(2, '0')}-${lmp18WeeksAgo.day.toString().padLeft(2, '0')}';

    final server = _DadFakeServer()
      ..dadProfile = {
        'uid': 'dad-1',
        'email': 'arun@example.com',
        'display_name': 'Arun',
        'role': 'dad',
        'family_id': 'fam-1',
        'created_at': '2026-12-16T00:00:00Z',
        'updated_at': '2026-12-16T00:00:00Z',
      }
      ..family = {
        'family_id': 'fam-1',
        'mom_uid': 'mom-1',
        'dad_uid': 'dad-1',
        'status': 'active',
        'created_at': '2026-12-16T00:00:00Z',
      }
      ..pregnancySharingEnabled = false;

    final store = _buildDadStore(server);

    await tester.pumpWidget(
      MaterialApp(
        home: DadHomeScreen(
          aiService: const MockDadAssistantService(),
          familyContextStore: store,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 403 sharing disabled -> empty state
    expect(find.text('Pregnancy Profile Not Shared'), findsOneWidget);
    expect(find.text('Week 24'), findsNothing);

    // Mom enables sharing, but pregnancy not set up yet (404) -> empty state
    server.pregnancySharingEnabled = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Pregnancy Details Not Added Yet'), findsOneWidget);

    // Mom adds pregnancy profile -> resume refreshes and displays Week 18
    server.pregnancyProfile = {
      'family_id': 'fam-1',
      'last_menstrual_period': lmpIso,
      'created_at': '2026-12-16T00:00:00Z',
      'updated_at': '2026-12-16T00:00:00Z',
      'pregnancy_progress': {
        'gestational_days': 126,
        'pregnancy_week': 18,
        'remaining_days': 154,
      },
    };
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(store.pregnancyProfile, isNotNull);
    expect(find.text('Week 18'), findsOneWidget);
    expect(find.text('2nd Trimester'), findsOneWidget);
    expect(find.text('Week 24'), findsNothing);

    // AI tab receives real week 18
    await tester.tap(
      find.descendant(
        of: find.byType(LiquidGlassBottomNavBar),
        matching: find.byIcon(Icons.auto_awesome_rounded),
      ),
    );
    await tester.pumpAndSettle();
    final aiView = tester.widget<DadAiAssistantView>(
      find.byType(DadAiAssistantView),
    );
    expect(aiView.pregnancyWeek, 18);
  });

  testWidgets('DadProfileView loads from backend and persists PATCH updates',
      (WidgetTester tester) async {
    final server = _DadFakeServer()
      ..dadProfile = {
        'uid': 'dad-1',
        'email': 'arun@example.com',
        'display_name': 'Arun',
        'role': 'dad',
        'phone_number': '+91 9876500000',
        'city': 'Chennai',
        'family_id': null,
        'created_at': '2026-12-16T00:00:00Z',
        'updated_at': '2026-12-16T00:00:00Z',
      };
    final store = _buildDadStore(server);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DadProfileView(familyContextStore: store),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Arun'), findsOneWidget);
    expect(find.text('Dad Preview'), findsNothing);

    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Arun Kumar');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(server.patchUserCalls, 1);
    expect(server.dadProfile?['display_name'], 'Arun Kumar');
    expect(find.text('Arun Kumar'), findsOneWidget);
  });
}
