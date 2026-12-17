import 'dart:typed_data';

import 'health_tracking_store.dart';

String healthRecordCategoryApiValue(HealthRecordCategory category) => switch (category) {
      HealthRecordCategory.labReports => 'lab_reports',
      HealthRecordCategory.ultrasoundScanReports => 'ultrasound_scan_reports',
      HealthRecordCategory.prescriptions => 'prescriptions',
      HealthRecordCategory.doctorVisitNotes => 'doctor_visit_notes',
      HealthRecordCategory.bloodTestReports => 'blood_test_reports',
      HealthRecordCategory.otherDocuments => 'other_documents',
    };

HealthRecordCategory healthRecordCategoryFromApi(String value) => switch (value) {
      'lab_reports' => HealthRecordCategory.labReports,
      'ultrasound_scan_reports' => HealthRecordCategory.ultrasoundScanReports,
      'prescriptions' => HealthRecordCategory.prescriptions,
      'doctor_visit_notes' => HealthRecordCategory.doctorVisitNotes,
      'blood_test_reports' => HealthRecordCategory.bloodTestReports,
      _ => HealthRecordCategory.otherDocuments,
    };

String vitalKindApiValue(VitalKind kind) => switch (kind) {
      VitalKind.weight => 'weight',
      VitalKind.bloodPressure => 'blood_pressure',
      VitalKind.bloodSugar => 'blood_sugar',
      VitalKind.heartRate => 'heart_rate',
      VitalKind.temperature => 'temperature',
      VitalKind.other => 'other',
    };

VitalKind vitalKindFromApi(String value) => switch (value) {
      'weight' => VitalKind.weight,
      'blood_pressure' => VitalKind.bloodPressure,
      'blood_sugar' => VitalKind.bloodSugar,
      'heart_rate' => VitalKind.heartRate,
      'temperature' => VitalKind.temperature,
      _ => VitalKind.other,
    };

String _string(dynamic value) => value is String ? value : '';

DateTime _date(dynamic value, String fieldName) {
  final raw = _string(value).trim();
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    throw FormatException('Invalid $fieldName value: $raw');
  }
  return parsed.toLocal();
}

RecordAttachment? recordAttachmentFromApi(dynamic raw) {
  if (raw is! Map<String, dynamic>) return null;
  return RecordAttachment(
    fileName: _string(raw['file_name']),
    fileType: _string(raw['file_type']),
    contentType: raw['content_type'] as String?,
    sizeBytes: (raw['size_bytes'] as num?)?.toInt(),
    storagePath: raw['storage_path'] as String?,
  );
}

class BackendHealthRecord {
  const BackendHealthRecord({
    required this.id,
    required this.title,
    required this.category,
    required this.recordDate,
    required this.doctorOrHospital,
    required this.description,
    this.attachment,
  });

  final String id;
  final String title;
  final HealthRecordCategory category;
  final DateTime recordDate;
  final String doctorOrHospital;
  final String description;
  final RecordAttachment? attachment;

  factory BackendHealthRecord.fromJson(Map<String, dynamic> json) {
    return BackendHealthRecord(
      id: _string(json['record_id']),
      title: _string(json['title']),
      category: healthRecordCategoryFromApi(_string(json['category'])),
      recordDate: _date(json['record_date'], 'record_date'),
      doctorOrHospital: _string(json['doctor_or_hospital']),
      description: _string(json['description']),
      attachment: recordAttachmentFromApi(json['attachment']),
    );
  }

  MedicalRecordItem toUiModel() => MedicalRecordItem(
        id: id,
        title: title,
        category: category,
        recordDate: recordDate,
        doctorOrHospital: doctorOrHospital,
        description: description,
        attachment: attachment,
      );
}

class BackendVital {
  const BackendVital({
    required this.id,
    required this.kind,
    required this.value,
    required this.unit,
    required this.recordedAt,
    this.notes = '',
  });

  final String id;
  final VitalKind kind;
  final String value;
  final String unit;
  final DateTime recordedAt;
  final String notes;

  factory BackendVital.fromJson(Map<String, dynamic> json) {
    final kind = vitalKindFromApi(_string(json['vital_type']));
    final value = kind == VitalKind.bloodPressure
        ? '${json['systolic'] ?? ''}/${json['diastolic'] ?? ''}'
        : _string(json['text_value']).isNotEmpty
            ? _string(json['text_value'])
            : '${json['numeric_value'] ?? ''}';
    return BackendVital(
      id: _string(json['vital_id']),
      kind: kind,
      value: value,
      unit: _string(json['unit']),
      recordedAt: _date(json['recorded_at'], 'recorded_at'),
      notes: _string(json['notes']),
    );
  }

  VitalReadingEntry toUiModel() => VitalReadingEntry(
        id: id,
        kind: kind,
        value: value,
        unit: unit,
        recordedAt: recordedAt,
        notes: notes,
      );
}

class VitalPayload {
  const VitalPayload({
    required this.kind,
    required this.value,
    required this.unit,
    required this.recordedAt,
    this.notes = '',
  });

  final VitalKind kind;
  final String value;
  final String unit;
  final DateTime recordedAt;
  final String notes;

  Map<String, dynamic> toJson() {
    final trimmed = value.trim();
    final json = <String, dynamic>{
      'vital_type': vitalKindApiValue(kind),
      'unit': unit.trim(),
      'recorded_at': recordedAt.toUtc().toIso8601String(),
      'notes': notes.trim(),
    };
    if (kind == VitalKind.bloodPressure) {
      final parts = trimmed.split('/').map((part) => int.tryParse(part.trim()));
      final values = parts.toList();
      json['systolic'] = values.isNotEmpty ? values[0] : null;
      json['diastolic'] = values.length > 1 ? values[1] : null;
    } else if (kind == VitalKind.other) {
      json['text_value'] = trimmed;
    } else {
      json['numeric_value'] = double.tryParse(trimmed);
    }
    return json;
  }
}

Uint8List? attachmentBytes(RecordAttachment attachment) => attachment.bytes;
