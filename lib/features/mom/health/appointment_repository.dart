import '../../../core/network/authenticated_api_client.dart';
import 'health_tracking_store.dart';

class AppointmentRepository {
  AppointmentRepository({
    AuthenticatedApiClient? client,
    LocalHealthTrackingStore? store,
  }) : _api = client ?? AuthenticatedApiClient(),
       _store = store ?? LocalHealthTrackingStore.instance;

  static final shared = AppointmentRepository();
  final AuthenticatedApiClient _api;
  final LocalHealthTrackingStore _store;
  int _revision = 0;

  int startRead() => ++_revision;

  void apply(int revision, int generation, List<dynamic> items) {
    if (_store.accountGeneration != generation || _revision != revision) return;
    _store.replaceAppointments(
      items
          .map((e) => AppointmentItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<void> refresh() async {
    final generation = _store.accountGeneration;
    final revision = startRead();
    final response = await _api.getJson('/appointments');
    apply(revision, generation, response['appointments'] as List);
  }

  Future<void> save(AppointmentItem item, {required bool create}) async {
    final generation = _store.accountGeneration;
    final response = create
        ? await _api.postJson('/appointments', body: item.toJson())
        : await _api.patchJson(
            '/appointments/${Uri.encodeComponent(item.id)}',
            body: item.toJson(),
          );
    if (_store.accountGeneration != generation) return;
    final saved = AppointmentItem.fromJson(
      response['appointment'] as Map<String, dynamic>,
    );
    _revision++;
    _store.replaceAppointments([
      saved,
      ..._store.appointments.where((a) => a.id != saved.id),
    ]);
  }

  Future<void> delete(String id) async {
    final generation = _store.accountGeneration;
    await _api.deleteJson('/appointments/${Uri.encodeComponent(id)}');
    if (_store.accountGeneration != generation) return;
    _revision++;
    _store.replaceAppointments(
      _store.appointments.where((a) => a.id != id).toList(),
    );
  }
}
