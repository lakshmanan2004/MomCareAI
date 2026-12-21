import '../../../core/network/authenticated_api_client.dart';
import '../../../core/notifications/notification_scheduler.dart';
import '../../authentication/auth_controller.dart';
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
    final appointments = items
        .map((e) => AppointmentItem.fromJson(e as Map<String, dynamic>))
        .toList();
    _store.replaceAppointments(appointments);
    final uid = AuthController.instance.currentUser?.uid;
    if (uid != null) {
      for (final appointment in appointments) {
        if (appointment.reminderAt != null &&
            appointment.status == AppointmentStatus.upcoming) {
          _scheduleLocal(uid, appointment);
        }
      }
    }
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
    final uid = AuthController.instance.currentUser?.uid;
    if (uid != null &&
        saved.reminderAt != null &&
        saved.status == AppointmentStatus.upcoming) {
      await _scheduleLocal(uid, saved);
    }
  }

  Future<void> _scheduleLocal(String uid, AppointmentItem appointment) async {
    try {
      final local = appointment.dateTime.toLocal();
      final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
      final minute = local.minute.toString().padLeft(2, '0');
      final period = local.hour >= 12 ? 'PM' : 'AM';
      final doctor = appointment.doctorName.trim();
      final hospital = appointment.hospitalName.trim();
      final title = doctor.isNotEmpty
          ? '📅 Visit with $doctor'
          : '📅 Upcoming Appointment';
      final body = hospital.isNotEmpty
          ? '$hospital · Today at $hour:$minute $period · Tap to view details'
          : 'Scheduled for ${local.day}/${local.month} at $hour:$minute $period · Tap to view details';
      await NotificationScheduler.instance.schedule(
        scope: uid,
        key: appointment.id,
        title: title,
        body: body,
        at: appointment.reminderAt!,
        payloadPrefix: 'appointment',
      );
    } catch (_) {}
  }

  Future<void> delete(String id) async {
    final generation = _store.accountGeneration;
    await _api.deleteJson('/appointments/${Uri.encodeComponent(id)}');
    if (_store.accountGeneration != generation) return;
    _revision++;
    _store.replaceAppointments(
      _store.appointments.where((a) => a.id != id).toList(),
    );
    final uid = AuthController.instance.currentUser?.uid;
    if (uid != null) {
      try {
        await NotificationScheduler.instance.cancel(scope: uid, key: id);
      } catch (_) {}
    }
  }
}
