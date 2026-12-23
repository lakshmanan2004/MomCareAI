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

HealthRecordAIAnalysis? healthRecordAIAnalysisFromApi(dynamic raw) {
  if (raw is! Map<String, dynamic>) return null;
  final summary = _string(raw['summary']).trim();
  if (summary.isEmpty) return null;

  final rawValues = raw['key_values'];
  final keyValues = <HealthRecordExtractedValue>[];
  if (rawValues is List) {
    for (final item in rawValues) {
      if (item is Map<String, dynamic>) {
        final label = _string(item['label']).trim();
        final value = _string(item['value']).trim();
        if (label.isNotEmpty && value.isNotEmpty) {
          keyValues.add(
            HealthRecordExtractedValue(
              label: label,
              value: value,
              unit: _string(item['unit']).trim(),
              meaning: _string(item['meaning']).trim(),
              status: _string(item['status']).trim().isEmpty
                  ? 'info'
                  : _string(item['status']).trim().toLowerCase(),
            ),
          );
        }
      }
    }
  }

  List<String> stringList(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<String>()
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  final followUpDates = <HealthRecordFollowUpDate>[];
  final rawDates = raw['follow_up_dates'];
  if (rawDates is List) {
    for (final item in rawDates) {
      if (item is Map) {
        final dateStr = _string(item['date']).trim();
        final label = _string(item['label']).trim();
        final parsed = DateTime.tryParse(dateStr);
        if (parsed != null && label.isNotEmpty) {
          followUpDates.add(
            HealthRecordFollowUpDate(
              date: DateTime(parsed.year, parsed.month, parsed.day),
              label: label,
            ),
          );
        }
      }
    }
  }

  final analyzedRaw = _string(raw['analyzed_at']).trim();
  final analyzedAt = DateTime.tryParse(analyzedRaw)?.toLocal() ?? DateTime.now();

  return HealthRecordAIAnalysis(
    summary: summary,
    keyValues: keyValues,
    flagsToDiscuss: stringList(raw['flags_to_discuss']),
    suggestedQuestions: stringList(raw['suggested_questions']),
    followUpDates: followUpDates,
    mentionedMedications: stringList(raw['mentioned_medications']),
    disclaimer: _string(raw['disclaimer']).trim(),
    language: _string(raw['language']).trim().isEmpty
        ? 'en'
        : _string(raw['language']).trim(),
    analyzedAt: analyzedAt,
    hasUrgentWarning: raw['has_urgent_warning'] == true,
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
    this.aiAnalysis,
  });

  final String id;
  final String title;
  final HealthRecordCategory category;
  final DateTime recordDate;
  final String doctorOrHospital;
  final String description;
  final RecordAttachment? attachment;
  final HealthRecordAIAnalysis? aiAnalysis;

  factory BackendHealthRecord.fromJson(Map<String, dynamic> json) {
    return BackendHealthRecord(
      id: _string(json['record_id']),
      title: _string(json['title']),
      category: healthRecordCategoryFromApi(_string(json['category'])),
      recordDate: _date(json['record_date'], 'record_date'),
      doctorOrHospital: _string(json['doctor_or_hospital']),
      description: _string(json['description']),
      attachment: recordAttachmentFromApi(json['attachment']),
      aiAnalysis: healthRecordAIAnalysisFromApi(json['ai_analysis']),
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
        aiAnalysis: aiAnalysis,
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
    final rawUnit = unit.trim();
    final normalizedUnit = rawUnit.isNotEmpty
        ? rawUnit
        : switch (kind) {
            VitalKind.weight => 'kg',
            VitalKind.bloodPressure => 'mmHg',
            VitalKind.bloodSugar => 'mg/dL',
            VitalKind.heartRate => 'bpm',
            VitalKind.temperature => '°F',
            VitalKind.other => '',
          };
    final json = <String, dynamic>{
      'vital_type': vitalKindApiValue(kind),
      'unit': normalizedUnit,
      'recorded_at': recordedAt.toUtc().toIso8601String(),
      'notes': notes.trim(),
    };
    if (kind == VitalKind.bloodPressure) {
      final cleaned = trimmed.replaceAll(RegExp(r'[^0-9/]'), '');
      final parts = cleaned.split('/').map((part) => int.tryParse(part.trim()));
      final values = parts.toList();
      json['systolic'] = values.isNotEmpty ? values[0] : null;
      json['diastolic'] = values.length > 1 ? values[1] : null;
    } else if (kind == VitalKind.other) {
      json['text_value'] = trimmed;
    } else {
      final cleaned = trimmed.replaceAll(RegExp(r'[^0-9.]'), '');
      json['numeric_value'] = double.tryParse(cleaned);
    }
    return json;
  }
}

Uint8List? attachmentBytes(RecordAttachment attachment) => attachment.bytes;
