import 'dart:io';
import 'dart:typed_data';

import '../../../core/network/authenticated_api_client.dart';
import 'backend_health_models.dart';
import 'health_tracking_store.dart';

abstract class HealthRecordRepository {
  Future<List<MedicalRecordItem>> fetchRecords();
  Future<MedicalRecordItem> createRecord(MedicalRecordItem record);
  Future<MedicalRecordItem> updateRecord(
    MedicalRecordItem record, {
    bool clearAttachment = false,
  });
  Future<void> deleteRecord(String recordId);
  Future<MedicalRecordItem> uploadAttachment(
    String recordId,
    RecordAttachment attachment,
  );
  Future<Uint8List> downloadAttachment(String recordId);
  Future<MedicalRecordItem> removeAttachment(String recordId);
  Future<MedicalRecordItem> analyzeRecord(
    String recordId, {
    String language = 'en',
    bool force = false,
  });
}

class BackendHealthRecordRepository implements HealthRecordRepository {
  BackendHealthRecordRepository({AuthenticatedApiClient? apiClient})
      : _apiClient = apiClient ?? AuthenticatedApiClient();

  final AuthenticatedApiClient _apiClient;

  @override
  Future<List<MedicalRecordItem>> fetchRecords() async {
    final records = <MedicalRecordItem>[];
    String? cursor;
    while (true) {
      final query = <String, String>{'limit': '100'};
      if (cursor != null) query['cursor'] = cursor;
      final response = await _apiClient.getJson(
        '/health-records',
        queryParameters: query,
      );
      records.addAll(
        _list(response, 'records')
            .map(BackendHealthRecord.fromJson)
            .map((record) => record.toUiModel()),
      );
      final next = response['next_cursor'];
      final hasMore = response['has_more'] == true;
      if (!hasMore || next is! String || next.isEmpty || next == cursor) {
        return records;
      }
      cursor = next;
    }
  }

  @override
  Future<MedicalRecordItem> createRecord(MedicalRecordItem record) async {
    final response = await _apiClient.postJson(
      '/health-records',
      body: _recordBody(record),
    );
    var created = BackendHealthRecord.fromJson(_nested(response, 'record'))
        .toUiModel();
    final attachment = record.attachment;
    if (_isLocalAttachment(attachment)) {
      created = await uploadAttachment(created.id, attachment!);
    }
    return created;
  }

  @override
  Future<MedicalRecordItem> updateRecord(
    MedicalRecordItem record, {
    bool clearAttachment = false,
  }) async {
    final body = _recordBody(record);
    if (clearAttachment) body['clear_attachment'] = true;
    final response = await _apiClient.patchJson(
      '/health-records/${Uri.encodeComponent(record.id)}',
      body: body,
    );
    var updated = BackendHealthRecord.fromJson(_nested(response, 'record'))
        .toUiModel();
    final attachment = record.attachment;
    if (_isLocalAttachment(attachment)) {
      updated = await uploadAttachment(updated.id, attachment!);
    }
    return updated;
  }

  @override
  Future<void> deleteRecord(String recordId) async {
    await _apiClient.deleteJson(
      '/health-records/${Uri.encodeComponent(recordId)}',
    );
  }

  @override
  Future<MedicalRecordItem> uploadAttachment(
    String recordId,
    RecordAttachment attachment,
  ) async {
    final bytes = await _readAttachment(attachment);
    final response = await _apiClient.postMultipart(
      path: '/health-records/${Uri.encodeComponent(recordId)}/attachment',
      fieldName: 'file',
      fileName: attachment.fileName,
      contentType: _contentType(attachment),
      bytes: bytes,
    );
    return BackendHealthRecord.fromJson(_nested(response, 'record'))
        .toUiModel();
  }

  @override
  Future<Uint8List> downloadAttachment(String recordId) {
    return _apiClient.getBytes(
      '/health-records/${Uri.encodeComponent(recordId)}/attachment',
    );
  }

  @override
  Future<MedicalRecordItem> removeAttachment(String recordId) async {
    final response = await _apiClient.deleteJson(
      '/health-records/${Uri.encodeComponent(recordId)}/attachment',
    );
    return BackendHealthRecord.fromJson(_nested(response, 'record'))
        .toUiModel();
  }

  @override
  Future<MedicalRecordItem> analyzeRecord(
    String recordId, {
    String language = 'en',
    bool force = false,
  }) async {
    final response = await _apiClient.postJson(
      '/health-records/${Uri.encodeComponent(recordId)}/analyze',
      body: {
        'language': language == 'ta' ? 'ta' : 'en',
        'force': force,
      },
    );
    return BackendHealthRecord.fromJson(_nested(response, 'record'))
        .toUiModel();
  }

  Map<String, dynamic> _recordBody(MedicalRecordItem record) => {
        'title': record.title.trim(),
        'category': healthRecordCategoryApiValue(record.category),
        'record_date': _dateOnly(record.recordDate),
        'doctor_or_hospital': record.doctorOrHospital.trim(),
        'description': record.description.trim(),
      };

  String _dateOnly(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  bool _isLocalAttachment(RecordAttachment? attachment) =>
      attachment != null &&
      !attachment.isRemote &&
      (attachment.bytes != null || attachment.localPath != null);

  Future<Uint8List> _readAttachment(RecordAttachment attachment) async {
    if (attachment.bytes != null) return attachment.bytes!;
    final path = attachment.localPath;
    if (path == null || path.isEmpty) {
      throw const FileSystemException('Attachment file is not available.');
    }
    return Uint8List.fromList(await File(path).readAsBytes());
  }

  String _contentType(RecordAttachment attachment) {
    if (attachment.contentType != null && attachment.contentType!.isNotEmpty) {
      return attachment.contentType!;
    }
    return switch (attachment.fileType.toUpperCase()) {
      'PDF' => 'application/pdf',
      'PNG' => 'image/png',
      'WEBP' => 'image/webp',
      _ => 'image/jpeg',
    };
  }
}

abstract class VitalsRepository {
  Future<List<VitalReadingEntry>> fetchVitals();
  Future<VitalReadingEntry> createVital(VitalPayload payload);
  Future<VitalReadingEntry> updateVital(String vitalId, VitalPayload payload);
  Future<void> deleteVital(String vitalId);
}

class BackendVitalsRepository implements VitalsRepository {
  BackendVitalsRepository({AuthenticatedApiClient? apiClient})
      : _apiClient = apiClient ?? AuthenticatedApiClient();

  final AuthenticatedApiClient _apiClient;

  @override
  Future<List<VitalReadingEntry>> fetchVitals() async {
    final vitals = <VitalReadingEntry>[];
    String? cursor;
    while (true) {
      final query = <String, String>{'limit': '100'};
      if (cursor != null) query['cursor'] = cursor;
      final response = await _apiClient.getJson(
        '/vitals',
        queryParameters: query,
      );
      vitals.addAll(
        _list(response, 'vitals')
            .map(BackendVital.fromJson)
            .map((vital) => vital.toUiModel()),
      );
      final next = response['next_cursor'];
      final hasMore = response['has_more'] == true;
      if (!hasMore || next is! String || next.isEmpty || next == cursor) {
        return vitals;
      }
      cursor = next;
    }
  }

  @override
  Future<VitalReadingEntry> createVital(VitalPayload payload) async {
    final response = await _apiClient.postJson(
      '/vitals',
      body: payload.toJson(),
    );
    return BackendVital.fromJson(_nested(response, 'vital')).toUiModel();
  }

  @override
  Future<VitalReadingEntry> updateVital(
    String vitalId,
    VitalPayload payload,
  ) async {
    final response = await _apiClient.patchJson(
      '/vitals/${Uri.encodeComponent(vitalId)}',
      body: payload.toJson(),
    );
    return BackendVital.fromJson(_nested(response, 'vital')).toUiModel();
  }

  @override
  Future<void> deleteVital(String vitalId) async {
    await _apiClient.deleteJson('/vitals/${Uri.encodeComponent(vitalId)}');
  }
}

List<Map<String, dynamic>> _list(Map<String, dynamic> response, String key) {
  final raw = response[key];
  if (raw is! List) return const [];
  return raw.whereType<Map<String, dynamic>>().toList();
}

Map<String, dynamic> _nested(Map<String, dynamic> response, String key) {
  final value = response[key];
  if (value is Map<String, dynamic>) return value;
  return response;
}
