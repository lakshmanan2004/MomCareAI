import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/widgets/ios_cupertino_date_picker.dart';
import '../../../core/data/backend_models.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/data/pregnancy_calculations.dart';
import '../../authentication/auth_controller.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import '../profile/mom_profile_models.dart';
import 'health_tracking_store.dart';
import 'backend_health_models.dart';
import 'health_repositories.dart';

/// Complete Pregnancy Tracker screen with Pregnancy Overview, Health Vitals
/// (Weight, Blood Pressure, Blood Sugar, Heart Rate), and Progress History.
class PregnancyTrackerScreen extends StatefulWidget {
  const PregnancyTrackerScreen({
    super.key,
    this.store,
    this.pregnancyInfo,
    this.familyContextStore,
    this.vitalsRepository,
  });

  final LocalHealthTrackingStore? store;
  final MomPregnancyInfo? pregnancyInfo;
  final FamilyContextStore? familyContextStore;
  final VitalsRepository? vitalsRepository;

  @override
  State<PregnancyTrackerScreen> createState() => _PregnancyTrackerScreenState();
}

class _PregnancyTrackerScreenState extends State<PregnancyTrackerScreen> {
  LocalHealthTrackingStore get _store =>
      widget.store ?? LocalHealthTrackingStore.instance;

  bool get _useBackendStore =>
      widget.pregnancyInfo == null &&
      (widget.familyContextStore != null ||
          AuthController.instance.isAuthenticated);

  FamilyContextStore get _familyStore =>
      widget.familyContextStore ?? FamilyContextStore.shared;

  VitalsRepository get _vitalsRepository =>
      widget.vitalsRepository ?? BackendVitalsRepository();

  List<VitalReadingEntry>? _backendReadings;
  String? _vitalsError;
  int _observedAccountGeneration = 0;
  String? _observedUid;

  bool get _shouldUseVitalsBackend =>
      widget.vitalsRepository != null ||
      Platform.environment['FLUTTER_TEST'] != 'true';

  @override
  void initState() {
    super.initState();
    _observedAccountGeneration = _store.accountGeneration;
    _observedUid = AuthController.instance.currentUser?.uid;
    _store.addListener(_onHealthStoreChanged);
    AuthController.instance.addListener(_onAuthChanged);
    if (_useBackendStore) {
      _familyStore.addListener(_onFamilyStoreChanged);
      if (!_familyStore.hasLoaded && !_familyStore.isLoading) {
        _familyStore.loadAll();
      }
    }
    if (_shouldUseVitalsBackend) {
      _loadVitals();
    }
  }

  @override
  void dispose() {
    _store.removeListener(_onHealthStoreChanged);
    AuthController.instance.removeListener(_onAuthChanged);
    if (_useBackendStore) {
      _familyStore.removeListener(_onFamilyStoreChanged);
    }
    super.dispose();
  }

  void _onFamilyStoreChanged() {
    if (mounted) setState(() {});
  }

  void _onHealthStoreChanged() {
    final generation = _store.accountGeneration;
    if (!mounted) return;
    if (generation == _observedAccountGeneration) {
      if (_shouldUseVitalsBackend) {
        setState(() => _backendReadings = _store.vitalReadings);
      }
      return;
    }
    _observedAccountGeneration = generation;
    setState(() {
      _backendReadings = const [];
      _vitalsError = null;
    });
  }

  void _onAuthChanged() {
    final uid = AuthController.instance.currentUser?.uid;
    if (uid == _observedUid || !mounted) return;
    _observedUid = uid;
    if (uid == null) {
      setState(() {
        _backendReadings = const [];
        _vitalsError = null;
      });
      return;
    }
    if (_shouldUseVitalsBackend) _loadVitals();
    if (_useBackendStore) _familyStore.loadAll(forceRefresh: true);
  }

  Future<void> _loadVitals() async {
    final requestGeneration = _store.accountGeneration;
    try {
      final readings = await _vitalsRepository.fetchVitals();
      if (!mounted || requestGeneration != _store.accountGeneration) return;
      _store.replaceVitalReadings(readings);
      setState(() {
        _backendReadings = readings;
        _vitalsError = null;
      });
    } catch (error) {
      if (!mounted || requestGeneration != _store.accountGeneration) return;
      _store.replaceVitalReadings(const []);
      setState(() {
        _backendReadings = const [];
        _vitalsError = error.toString();
      });
    }
  }

  Future<void> _editDueDate(PregnancyProfileModel profile) async {
    final initial = profile.expectedDueDate ??
        PregnancyCalculations.shift(profile.lastMenstrualPeriod!, 280);
    final picked = await showIosCupertinoDatePicker(
      context: context,
      initialDate: initial,
      minimumDate: PregnancyCalculations.shift(initial, -280),
      maximumDate: PregnancyCalculations.shift(DateTime.now(), 280),
    );
    if (picked == null || !mounted) return;
    try {
    await _familyStore.updatePregnancy(
      profile.familyId,
      PregnancyUpdateRequest(expectedDueDate: picked),
    );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          AppLocalizations.of(context).isTamil ? 'தேதியைச் சரிபார்த்து மீண்டும் முயற்சிக்கவும்.' : 'Check the date and try again.')));
      }
    }
  }

  String _vitalTitle(VitalKind kind, bool isTamil) {
    return switch (kind) {
      VitalKind.weight => isTamil ? 'எடை' : 'Weight',
      VitalKind.bloodPressure => isTamil ? 'இரத்த அழுத்தம்' : 'Blood Pressure',
      VitalKind.bloodSugar => isTamil ? 'இரத்த சர்க்கரை' : 'Blood Sugar',
      VitalKind.heartRate => isTamil ? 'இதயத் துடிப்பு' : 'Heart Rate',
      VitalKind.temperature => isTamil ? 'உடல் வெப்பநிலை' : 'Temperature',
      VitalKind.other => isTamil ? 'மற்ற அளவீடு' : 'Other',
    };
  }

  String _vitalUnit(VitalKind kind) {
    return switch (kind) {
      VitalKind.weight => 'kg',
      VitalKind.bloodPressure => 'mmHg',
      VitalKind.bloodSugar => 'mg/dL',
      VitalKind.heartRate => 'bpm',
      VitalKind.temperature => '°F',
      VitalKind.other => '',
    };
  }

  IconData _vitalIcon(VitalKind kind) {
    return switch (kind) {
      VitalKind.weight => Icons.monitor_weight_outlined,
      VitalKind.bloodPressure => Icons.favorite_border_rounded,
      VitalKind.bloodSugar => Icons.water_drop_outlined,
      VitalKind.heartRate => Icons.monitor_heart_outlined,
      VitalKind.temperature => Icons.thermostat_outlined,
      VitalKind.other => Icons.health_and_safety_outlined,
    };
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _openVitalDialog(
    MomDashboardPalette palette, {
    VitalKind initialKind = VitalKind.weight,
    VitalReadingEntry? existing,
  }) async {
    final l10n = AppLocalizations.of(context);
    final saved = await showDialog<VitalReadingEntry>(
      context: context,
      builder: (ctx) => _VitalEntryDialog(
        palette: palette,
        isTamil: l10n.isTamil,
        title: existing == null ? l10n.addReadingLabel : 'Edit Reading',
        initialKind: existing?.kind ?? initialKind,
        existing: existing,
        vitalTitleBuilder: _vitalTitle,
        vitalUnitBuilder: _vitalUnit,
        dateFormatter: _formatDate,
      ),
    );

    if (saved == null) return;
    try {
      final persisted = _shouldUseVitalsBackend
          ? existing == null
              ? await _vitalsRepository.createVital(
                  VitalPayload(
                    kind: saved.kind,
                    value: saved.value,
                    unit: saved.unit,
                    recordedAt: saved.recordedAt,
                  ),
                )
              : await _vitalsRepository.updateVital(
                  saved.id,
                  VitalPayload(
                    kind: saved.kind,
                    value: saved.value,
                    unit: saved.unit,
                    recordedAt: saved.recordedAt,
                  ),
                )
          : saved;
      if (existing != null) {
        _store.updateVitalReading(persisted);
      } else {
        _store.addVitalReading(persisted);
      }
      if (_backendReadings != null) {
        final next = [..._backendReadings!];
        final index = next.indexWhere((entry) => entry.id == persisted.id);
        if (index == -1) {
          next.insert(0, persisted);
        } else {
          next[index] = persisted;
        }
        setState(() => _backendReadings = next);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to save vital reading: $error')),
      );
    }
  }

  Future<void> _deleteVital(VitalReadingEntry entry) async {
    try {
      if (_shouldUseVitalsBackend) {
        await _vitalsRepository.deleteVital(entry.id);
      }
      _store.deleteVitalReading(entry.id);
      if (_backendReadings != null) {
        setState(() {
          _backendReadings =
              _backendReadings!.where((item) => item.id != entry.id).toList();
        });
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to delete vital reading: $error')),
      );
    }
  }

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
          l10n.pregnancyTrackerTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: () => _openVitalDialog(palette),
              icon: Icon(Icons.add_rounded, color: palette.accentColor),
              label: Text(
                l10n.addReadingLabel,
                style: TextStyle(
                  color: palette.accentColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: palette.backgroundGradient,
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _store,
            builder: (context, _) {
              final readings = _shouldUseVitalsBackend
                  ? (_backendReadings ?? const <VitalReadingEntry>[])
                  : _store.vitalReadings;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildOverviewCard(palette, l10n),
                        if (_vitalsError != null && _shouldUseVitalsBackend) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Unable to sync vital readings. Session data is still available.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _loadVitals,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 22),
                        Text(
                          l10n.healthVitalsLabel,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 12),
                        GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 1.25,
                          children: VitalKind.values.map((kind) {
                            final latest = readings
                                .where((r) => r.kind == kind)
                                .firstOrNull;
                            return MomGlassCard(
                              palette: palette,
                              padding: const EdgeInsets.all(14),
                              expand: true,
                              onTap: () => _openVitalDialog(
                                palette,
                                initialKind: kind,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        _vitalIcon(kind),
                                        size: 20,
                                        color: palette.accentColor,
                                      ),
                                      const Spacer(),
                                      Icon(
                                        Icons.add_circle_outline_rounded,
                                        size: 18,
                                        color: palette.subtitleColor,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    _vitalTitle(kind, l10n.isTamil),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: palette.titleColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    latest != null
                                        ? '${latest.value} ${latest.unit}'
                                        : 'No readings yet',
                                    style: TextStyle(
                                      fontSize: latest != null ? 15 : 12.5,
                                      fontWeight: latest != null
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: latest != null
                                          ? palette.accentColor
                                          : palette.subtitleColor,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          l10n.progressHistoryLabel,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (readings.isEmpty)
                          MomGlassCard(
                            palette: palette,
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              'No vital readings recorded yet. Tap any vital card or "Add Reading" to log your first entry.',
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.4,
                                color: palette.subtitleColor,
                              ),
                            ),
                          )
                        else
                          MomGlassCard(
                            palette: palette,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            child: Column(
                              children: readings.map((entry) {
                                return Material(
                                  type: MaterialType.transparency,
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: CircleAvatar(
                                      backgroundColor: palette.badgeFill,
                                      child: Icon(
                                        _vitalIcon(entry.kind),
                                        size: 18,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                    title: Text(
                                      '${_vitalTitle(entry.kind, l10n.isTamil)}: ${entry.value} ${entry.unit}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    subtitle: Text(
                                      _formatDate(entry.recordedAt),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                            color: palette.subtitleColor,
                                          ),
                                          onPressed: () => _openVitalDialog(
                                            palette,
                                            existing: entry,
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: Color(0xFFD9385A),
                                          ),
                                          onPressed: () => _deleteVital(entry),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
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

  Widget _buildOverviewCard(
    MomDashboardPalette palette,
    AppLocalizations l10n,
  ) {
    final backendProfile =
        _useBackendStore ? _familyStore.pregnancyProfile : null;
    final info = widget.pregnancyInfo;

    int? week;
    int dayInWeek = 0;
    String? trimester;
    DateTime? dueDate;

    if (backendProfile != null) {
      final stats = PregnancyCalculations.calculate(
        lastMenstrualPeriod: backendProfile.lastMenstrualPeriod,
        expectedDueDate: backendProfile.expectedDueDate,
      );
      week = stats.currentWeek;
      dayInWeek = stats.dayInWeek;
      trimester = stats.trimesterLabel;
      dueDate = stats.expectedDueDate;
    } else if (info != null && (info.lmpDate != null || info.dueDate != null)) {
      final stats = PregnancyCalculations.calculate(lastMenstrualPeriod: info.lmpDate, expectedDueDate: info.dueDate);
      week = stats.currentWeek;
      dayInWeek = stats.dayInWeek;
      trimester = stats.trimesterLabel;
      dueDate = stats.expectedDueDate;
    }

    if (week == null || dueDate == null) {
      return MomGlassCard(
        palette: palette,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pregnancy Overview',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: palette.titleColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Complete Pregnancy Information Setup to see your gestational week, trimester, and estimated due date here.',
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: palette.subtitleColor,
              ),
            ),
          ],
        ),
      );
    }

    final progress = ((week * 7 + dayInWeek) / 280).clamp(0.0, 1.0);

    return MomGlassCard(
      palette: palette,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.isTamil ? '$week வாரம் · $dayInWeek நாள்' : 'Week $week · Day $dayInWeek',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
              ),
              if (backendProfile != null)
                IconButton(
                  tooltip: 'Edit due date',
                  onPressed: () => _editDueDate(backendProfile),
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: palette.accentColor,
                  ),
                ),
              if (trimester != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.badgeFill,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    trimester,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: palette.accentColor,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Estimated Due Date: ${_formatDate(dueDate)}',
            style: TextStyle(
              fontSize: 13.5,
              color: palette.subtitleColor,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: palette.trackColor,
              valueColor: AlwaysStoppedAnimation<Color>(palette.accentColor),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Baby continues growing steadily this week — track your vitals below.',
            style: TextStyle(
              fontSize: 12.5,
              color: palette.subtitleColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _VitalEntryDialog extends StatefulWidget {
  const _VitalEntryDialog({
    required this.palette,
    required this.isTamil,
    required this.title,
    required this.initialKind,
    required this.vitalTitleBuilder,
    required this.vitalUnitBuilder,
    required this.dateFormatter,
    this.existing,
  });

  final MomDashboardPalette palette;
  final bool isTamil;
  final String title;
  final VitalKind initialKind;
  final VitalReadingEntry? existing;
  final String Function(VitalKind, bool) vitalTitleBuilder;
  final String Function(VitalKind) vitalUnitBuilder;
  final String Function(DateTime) dateFormatter;

  @override
  State<_VitalEntryDialog> createState() => _VitalEntryDialogState();
}

class _VitalEntryDialogState extends State<_VitalEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _valueController;
  late VitalKind _selectedKind;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _valueController =
        TextEditingController(text: widget.existing?.value ?? '');
    _selectedKind = widget.existing?.kind ?? widget.initialKind;
    _selectedDate = widget.existing?.recordedAt ?? DateTime.now();
  }

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    return AlertDialog(
      backgroundColor: palette.scaffoldBackground,
      title: Text(
        widget.title,
        style: TextStyle(
          color: palette.titleColor,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<VitalKind>(
              initialValue: _selectedKind,
              decoration: const InputDecoration(labelText: 'Vital Type'),
              items: VitalKind.values
                  .map(
                    (k) => DropdownMenuItem(
                      value: k,
                      child: Text(widget.vitalTitleBuilder(k, widget.isTamil)),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedKind = v);
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _valueController,
              style: TextStyle(color: palette.titleColor),
              decoration: InputDecoration(
                labelText: 'Value (${widget.vitalUnitBuilder(_selectedKind)})',
                hintText: _selectedKind == VitalKind.bloodPressure
                    ? '118/76'
                    : '62.5',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: () async {
                final picked = await showIosCupertinoDatePicker(
                  context: context,
                  initialDate: _selectedDate,
                  minimumDate: DateTime(2020),
                  maximumDate: DateTime.now(),
                );
                if (picked != null) setState(() => _selectedDate = picked);
              },
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_today_rounded,
                    size: 17,
                    color: palette.accentColor,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Date: ${widget.dateFormatter(_selectedDate)}',
                    style: TextStyle(
                      color: palette.titleColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel', style: TextStyle(color: palette.subtitleColor)),
        ),
        TextButton(
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            Navigator.of(context).pop(
              VitalReadingEntry(
                id: widget.existing?.id ??
                    'vital_${DateTime.now().microsecondsSinceEpoch}',
                kind: _selectedKind,
                value: _valueController.text.trim(),
                unit: widget.vitalUnitBuilder(_selectedKind),
                recordedAt: _selectedDate,
              ),
            );
          },
          child: Text(
            'Save',
            style: TextStyle(
              color: palette.accentColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
