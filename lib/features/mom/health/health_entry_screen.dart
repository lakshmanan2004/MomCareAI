import 'dart:io';
import '../home/widgets/mom_themed_background.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/widgets/ios_cupertino_date_picker.dart';
import '../../authentication/auth_controller.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'backend_health_models.dart';
import 'health_repositories.dart';
import 'health_records_screen.dart';
import 'health_tracking_store.dart';

String healthEntryTypeLabel(HealthEntryType type, bool isTamil) {
  return switch (type) {
    HealthEntryType.weight => isTamil ? 'எடை' : 'Weight',
    HealthEntryType.bloodPressure => isTamil ? 'ரத்த அழுத்தம்' : 'Blood Pressure',
    HealthEntryType.bloodSugar => isTamil ? 'ரத்த சர்க்கரை' : 'Blood Sugar',
    HealthEntryType.heartRate => isTamil ? 'இதய துடிப்பு' : 'Heart Rate',
    HealthEntryType.temperature => isTamil ? 'உடல் வெப்பநிலை' : 'Temperature',
    HealthEntryType.other => isTamil ? 'மற்றவை' : 'Other',
  };
}

String defaultUnitForEntryType(HealthEntryType type) {
  return switch (type) {
    HealthEntryType.weight => 'kg',
    HealthEntryType.bloodPressure => 'mmHg',
    HealthEntryType.bloodSugar => 'mg/dL',
    HealthEntryType.heartRate => 'bpm',
    HealthEntryType.temperature => '°F',
    HealthEntryType.other => '',
  };
}

String formatEntryTime(DateTime dt) {
  final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final min = dt.minute.toString().padLeft(2, '0');
  final period = dt.hour >= 12 ? 'PM' : 'AM';
  return '$hour:$min $period';
}

/// Screen for manually recording health entries (Weight, Blood Pressure,
/// Blood Sugar, Heart Rate, Temperature, Other) and viewing/editing history.
class HealthEntryScreen extends StatefulWidget {
  const HealthEntryScreen({
    super.key,
    this.initialType = HealthEntryType.weight,
    this.vitalsRepository,
  });

  final HealthEntryType initialType;
  final VitalsRepository? vitalsRepository;

  @override
  State<HealthEntryScreen> createState() => _HealthEntryScreenState();
}

class _HealthEntryScreenState extends State<HealthEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  final LocalHealthTrackingStore _store = LocalHealthTrackingStore.instance;

  late HealthEntryType _selectedType;
  late final TextEditingController _valueController;
  late final TextEditingController _unitController;
  late final TextEditingController _notesController;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  ManualHealthEntry? _editingEntry;
  int _observedAccountGeneration = 0;
  String? _observedUid;
  String? _loadError;

  VitalsRepository get _vitalsRepository =>
      widget.vitalsRepository ?? BackendVitalsRepository();

  bool get _shouldUseBackend =>
      widget.vitalsRepository != null ||
      Platform.environment['FLUTTER_TEST'] != 'true';

  @override
  void initState() {
    super.initState();
    _observedAccountGeneration = _store.accountGeneration;
    _observedUid = AuthController.instance.currentUser?.uid;
    _store.addListener(_onHealthStoreChanged);
    AuthController.instance.addListener(_onAuthChanged);
    _selectedType = widget.initialType;
    _valueController = TextEditingController();
    _unitController = TextEditingController(
      text: defaultUnitForEntryType(_selectedType),
    );
    _notesController = TextEditingController();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _selectedTime = TimeOfDay.fromDateTime(now);
    if (_shouldUseBackend) _loadVitals();
  }

  @override
  void dispose() {
    _store.removeListener(_onHealthStoreChanged);
    AuthController.instance.removeListener(_onAuthChanged);
    _valueController.dispose();
    _unitController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _onHealthStoreChanged() {
    final generation = _store.accountGeneration;
    if (generation == _observedAccountGeneration || !mounted) return;
    _observedAccountGeneration = generation;
    setState(() => _loadError = null);
  }

  void _onAuthChanged() {
    final uid = AuthController.instance.currentUser?.uid;
    if (uid == _observedUid || !mounted) return;
    _observedUid = uid;
    if (uid != null && _shouldUseBackend) _loadVitals();
  }

  Future<void> _loadVitals() async {
    final requestGeneration = _store.accountGeneration;
    try {
      final readings = await _vitalsRepository.fetchVitals();
      if (!mounted || requestGeneration != _store.accountGeneration) return;
      _store.replaceVitalReadings(readings);
      setState(() => _loadError = null);
    } catch (error) {
      if (!mounted || requestGeneration != _store.accountGeneration) return;
      _store.replaceVitalReadings(const []);
      setState(() => _loadError = error.toString());
    }
  }

  void _onTypeChanged(HealthEntryType? next) {
    if (next == null) return;
    setState(() {
      _selectedType = next;
      _unitController.text = defaultUnitForEntryType(next);
    });
  }

  Future<void> _pickDate() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final picked = await showIosCupertinoDatePicker(
      context: context,
      initialDate: _selectedDate,
      minimumDate: DateTime(2020),
      maximumDate: DateTime.now().add(const Duration(days: 7)),
      surfaceColor: palette.scaffoldBackground,
      accentColor: palette.accentColor,
      textSecondaryColor: palette.subtitleColor,
      borderColor: palette.trackColor,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _pickTime() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final picked = await showIosCupertinoTimePicker(
      context: context,
      initialTime: _selectedTime,
      surfaceColor: palette.scaffoldBackground,
      accentColor: palette.accentColor,
      textSecondaryColor: palette.subtitleColor,
      borderColor: palette.trackColor,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  void _startEditing(ManualHealthEntry entry) {
    setState(() {
      _editingEntry = entry;
      _selectedType = entry.type;
      _valueController.text = entry.value;
      _unitController.text = entry.unit;
      _notesController.text = entry.notes;
      _selectedDate = DateTime(
        entry.recordedAt.year,
        entry.recordedAt.month,
        entry.recordedAt.day,
      );
      _selectedTime = TimeOfDay.fromDateTime(entry.recordedAt);
    });
  }

  void _cancelEditing() {
    setState(() {
      _editingEntry = null;
      _valueController.clear();
      _notesController.clear();
      _unitController.text = defaultUnitForEntryType(_selectedType);
    });
  }

  String? _validateValue(String? raw) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) {
      return 'Please enter a reading or value.';
    }
    if (_selectedType == HealthEntryType.bloodPressure) {
      final match = RegExp(r'^(\d{2,3})\s*/\s*(\d{2,3})$').firstMatch(value);
      if (match == null) {
        return 'Enter blood pressure as systolic/diastolic (e.g. 118/76).';
      }
      final systolic = int.tryParse(match.group(1)!) ?? 0;
      final diastolic = int.tryParse(match.group(2)!) ?? 0;
      if (systolic < 50 ||
          systolic > 260 ||
          diastolic < 30 ||
          diastolic > 160 ||
          diastolic >= systolic) {
        return 'Enter a realistic blood pressure reading (e.g. 118/76).';
      }
      return null;
    }
    if (_selectedType != HealthEntryType.other) {
      final numVal = double.tryParse(value);
      if (numVal == null || numVal <= 0) {
        return 'Please enter a valid positive number.';
      }
      switch (_selectedType) {
        case HealthEntryType.weight:
          if (numVal < 20 || numVal > 300) {
            return 'Enter a realistic weight reading (20–300).';
          }
          break;
        case HealthEntryType.bloodSugar:
          if (numVal < 20 || numVal > 600) {
            return 'Enter a realistic blood sugar reading (20–600).';
          }
          break;
        case HealthEntryType.heartRate:
          if (numVal < 30 || numVal > 240) {
            return 'Enter a realistic heart rate (30–240 bpm).';
          }
          break;
        case HealthEntryType.temperature:
          final unit = _unitController.text.trim().toLowerCase();
          final isFahrenheit = unit.contains('f');
          if (isFahrenheit ? (numVal < 90 || numVal > 113) : (numVal < 32 || numVal > 45)) {
            return isFahrenheit
                ? 'Enter a realistic temperature (90–113 °F).'
                : 'Enter a realistic temperature (32–45 °C).';
          }
          break;
        case HealthEntryType.bloodPressure:
        case HealthEntryType.other:
          break;
      }
    }
    return null;
  }

  Future<void> _saveEntry() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final recordedAt = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    final generation = _store.accountGeneration;
    final editing = _editingEntry;
    final value = _valueController.text.trim();
    final unit = _unitController.text.trim();
    final notes = _notesController.text.trim();

    if (editing == null) {
      final existing = _visibleEntries();
      final exactDuplicate = existing.where(
        (e) =>
            e.type == _selectedType &&
            e.recordedAt.difference(recordedAt).abs() <
                const Duration(minutes: 1),
      );
      if (exactDuplicate.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'A reading for this vital is already logged at this time. Edit the existing entry or pick a different time.',
            ),
          ),
        );
        return;
      }

      if (_selectedType == HealthEntryType.weight) {
        final sameDayWeight = existing.where(
          (e) =>
              e.type == HealthEntryType.weight &&
              e.recordedAt.year == recordedAt.year &&
              e.recordedAt.month == recordedAt.month &&
              e.recordedAt.day == recordedAt.day,
        );
        if (sameDayWeight.isNotEmpty) {
          final replace = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Weight already logged today'),
              content: Text(
                'You already logged ${sameDayWeight.first.value} ${sameDayWeight.first.unit} today. Update that entry instead?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Update'),
                ),
              ],
            ),
          );
          if (replace != true || !mounted) return;
          _editingEntry = sameDayWeight.first;
        }
      }
    }

    final effectiveEditing = _editingEntry;
    try {
      if (_shouldUseBackend) {
        final kind = _toVitalKind(_selectedType);
        final payload = VitalPayload(
          kind: kind,
          value: value,
          unit: unit,
          recordedAt: recordedAt,
          notes: notes,
        );
        final persisted = effectiveEditing == null
            ? await _vitalsRepository.createVital(payload)
            : await _vitalsRepository.updateVital(effectiveEditing.id, payload);
        if (!mounted || generation != _store.accountGeneration) return;
        if (effectiveEditing == null) {
          _store.addVitalReading(persisted);
        } else {
          _store.updateVitalReading(persisted);
        }
      } else if (effectiveEditing != null) {
        _store.updateManualHealthEntry(
          effectiveEditing.copyWith(
            type: _selectedType,
            value: value,
            unit: unit,
            recordedAt: recordedAt,
            notes: notes,
          ),
        );
      } else {
        _store.addManualHealthEntry(
          ManualHealthEntry(
            id: 'entry_${DateTime.now().microsecondsSinceEpoch}',
            type: _selectedType,
            value: value,
            unit: unit,
            recordedAt: recordedAt,
            notes: notes,
          ),
        );
      }

      if (effectiveEditing != null) {
        _cancelEditing();
      } else {
        _valueController.clear();
        _notesController.clear();
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to save health entry: $error')),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          effectiveEditing != null
              ? (_shouldUseBackend
                  ? 'Health entry updated in your account.'
                  : 'Health entry updated locally.')
              : (_shouldUseBackend
                  ? 'Health entry saved to your account.'
                  : 'Health entry saved locally for this session.'),
        ),
      ),
    );
  }

  Future<void> _deleteEntry(ManualHealthEntry entry) async {
    final generation = _store.accountGeneration;
    try {
      if (_shouldUseBackend) {
        await _vitalsRepository.deleteVital(entry.id);
        if (!mounted || generation != _store.accountGeneration) return;
        _store.deleteVitalReading(entry.id);
      } else {
        _store.deleteManualHealthEntry(entry.id);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to delete health entry: $error')),
      );
    }
  }

  List<ManualHealthEntry> _visibleEntries() {
    if (!_shouldUseBackend) return _store.manualHealthEntries;
    return _store.vitalReadings.map(_entryFromVital).toList();
  }

  void _retryLoadVitals() => _loadVitals();

  VitalKind _toVitalKind(HealthEntryType type) => switch (type) {
        HealthEntryType.weight => VitalKind.weight,
        HealthEntryType.bloodPressure => VitalKind.bloodPressure,
        HealthEntryType.bloodSugar => VitalKind.bloodSugar,
        HealthEntryType.heartRate => VitalKind.heartRate,
        HealthEntryType.temperature => VitalKind.temperature,
        HealthEntryType.other => VitalKind.other,
      };

  ManualHealthEntry _entryFromVital(VitalReadingEntry reading) =>
      ManualHealthEntry(
        id: reading.id,
        type: switch (reading.kind) {
          VitalKind.weight => HealthEntryType.weight,
          VitalKind.bloodPressure => HealthEntryType.bloodPressure,
          VitalKind.bloodSugar => HealthEntryType.bloodSugar,
          VitalKind.heartRate => HealthEntryType.heartRate,
          VitalKind.temperature => HealthEntryType.temperature,
          VitalKind.other => HealthEntryType.other,
        },
        value: reading.value,
        unit: reading.unit,
        recordedAt: reading.recordedAt,
        notes: reading.notes,
      );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          l10n.healthEntryTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
      ),
      body: MomThemedBackground(
        palette: palette,
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _store,
            builder: (context, _) {
              final entries = _visibleEntries();
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.healthEntryTitle,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.healthEntrySubtitle,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: palette.subtitleColor,
                          ),
                        ),
                        if (_loadError != null && _shouldUseBackend) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Unable to sync health readings. Please retry.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _retryLoadVitals,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),

                        MomGlassCard(
                          palette: palette,
                          borderRadius: 24,
                          padding: const EdgeInsets.all(20),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                DropdownButtonFormField<HealthEntryType>(
                                  initialValue: _selectedType,
                                  dropdownColor: palette.scaffoldBackground,
                                  style: TextStyle(
                                    color: palette.titleColor,
                                    fontSize: 14.5,
                                  ),
                                  decoration: InputDecoration(
                                    labelText: 'Entry Type *',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  items: HealthEntryType.values
                                      .map(
                                        (t) => DropdownMenuItem(
                                          value: t,
                                          child: Text(
                                            healthEntryTypeLabel(
                                              t,
                                              l10n.isTamil,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: _onTypeChanged,
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 2,
                                      child: TextFormField(
                                        controller: _valueController,
                                        style: TextStyle(
                                          color: palette.titleColor,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: 'Reading / Value *',
                                          hintText: _selectedType ==
                                                  HealthEntryType.bloodPressure
                                              ? 'e.g. 118/76'
                                              : 'Enter value',
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                        ),
                                        validator: _validateValue,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: TextFormField(
                                        controller: _unitController,
                                        readOnly: _selectedType !=
                                            HealthEntryType.other,
                                        style: TextStyle(
                                          color: palette.titleColor,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: 'Unit',
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: _pickDate,
                                        child: InputDecorator(
                                          decoration: InputDecoration(
                                            labelText: 'Date',
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                            suffixIcon: Icon(
                                              Icons.calendar_today_rounded,
                                              size: 16,
                                              color: palette.accentColor,
                                            ),
                                          ),
                                          child: Text(
                                            formatRecordDate(_selectedDate),
                                            style: TextStyle(
                                              color: palette.titleColor,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: _pickTime,
                                        child: InputDecorator(
                                          decoration: InputDecoration(
                                            labelText: 'Time',
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                            suffixIcon: Icon(
                                              Icons.access_time_rounded,
                                              size: 16,
                                              color: palette.accentColor,
                                            ),
                                          ),
                                          child: Text(
                                            _selectedTime.format(context),
                                            style: TextStyle(
                                              color: palette.titleColor,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _notesController,
                                  maxLines: 2,
                                  style: TextStyle(color: palette.titleColor),
                                  decoration: InputDecoration(
                                    labelText: 'Notes (Optional)',
                                    hintText: 'Add context for this reading...',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    if (_editingEntry != null) ...[
                                      OutlinedButton(
                                        onPressed: _cancelEditing,
                                        child: const Text('Cancel'),
                                      ),
                                      const SizedBox(width: 10),
                                    ],
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: _saveEntry,
                                        style: FilledButton.styleFrom(
                                          backgroundColor: palette.accentColor,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(16),
                                          ),
                                        ),
                                        child: Text(
                                          _editingEntry != null
                                              ? 'Update Entry'
                                              : 'Save Entry',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _shouldUseBackend
                              ? 'Health readings sync with your account and are not a medical diagnosis.'
                              : 'Entries are stored locally for personal tracking and are not a medical diagnosis.',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.subtitleColor,
                          ),
                        ),
                        const SizedBox(height: 20),

                        Text(
                          l10n.healthEntryHistoryLabel,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (entries.isEmpty)
                          MomGlassCard(
                            palette: palette,
                            borderRadius: 20,
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              _shouldUseBackend
                                  ? 'No health readings recorded yet.'
                                  : 'No manual health entries recorded yet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: palette.subtitleColor,
                              ),
                            ),
                          )
                        else
                          ...entries.map(
                            (entry) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: MomGlassCard(
                                palette: palette,
                                borderRadius: 18,
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${healthEntryTypeLabel(entry.type, l10n.isTamil)} · ${entry.value}${entry.unit.isNotEmpty ? ' ${entry.unit}' : ''}',
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${formatRecordDate(entry.recordedAt)} · ${formatEntryTime(entry.recordedAt)}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: palette.subtitleColor,
                                            ),
                                          ),
                                          if (entry.notes.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              entry.notes,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: palette.subtitleColor,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () => _startEditing(entry),
                                      icon: Icon(
                                        Icons.edit_outlined,
                                        size: 19,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          _deleteEntry(entry),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 19,
                                        color: Color(0xFFD9385A),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
