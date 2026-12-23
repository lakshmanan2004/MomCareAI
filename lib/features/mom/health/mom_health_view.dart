import 'dart:math' as math;
import 'dart:io';

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../authentication/auth_controller.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'appointments_screen.dart';
import 'exercise_wellness_view.dart';
import 'health_entry_screen.dart';
import 'health_records_screen.dart';
import 'health_tracking_store.dart';
import 'mom_health_data.dart';
import 'nutrition_diet_view.dart';
import 'backend_health_models.dart';
import 'health_repositories.dart';

/// Complete Health & Wellness view for the Mom Portal's Health tab.
class MomHealthView extends StatefulWidget {
  const MomHealthView({
    super.key,
    this.tabNotifier,
    this.vitalsRepository,
    this.healthRecordRepository,
  });

  final ValueNotifier<MomHealthTab>? tabNotifier;
  final VitalsRepository? vitalsRepository;
  final HealthRecordRepository? healthRecordRepository;

  @override
  State<MomHealthView> createState() => _MomHealthViewState();
}

class _MomHealthViewState extends State<MomHealthView> {
  MomHealthLoadStatus _status = MomHealthLoadStatus.loading;
  MomHealthSummaryData? _data;
  late MomHealthTab _selectedTab;
  String _selectedMoodId = 'calm';
  String? _promptMoodId;
  String? _savedMoodNote;
  String? _reportsError;
  int _observedAccountGeneration = 0;
  String? _observedUid;
  final TextEditingController _moodNoteController = TextEditingController();
  int? _reportDateFilterDays;
  HealthRecordCategory? _reportCategoryFilter;

  LocalHealthTrackingStore get _store => LocalHealthTrackingStore.instance;

  VitalsRepository get _vitalsRepository =>
      widget.vitalsRepository ?? BackendVitalsRepository();

  HealthRecordRepository get _healthRecordRepository =>
      widget.healthRecordRepository ?? BackendHealthRecordRepository();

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
    _selectedTab = widget.tabNotifier?.value ?? MomHealthTab.tracker;
    widget.tabNotifier?.addListener(_onExternalTabChange);
    _loadHealthData();
  }

  @override
  void dispose() {
    _store.removeListener(_onHealthStoreChanged);
    AuthController.instance.removeListener(_onAuthChanged);
    widget.tabNotifier?.removeListener(_onExternalTabChange);
    _moodNoteController.dispose();
    super.dispose();
  }

  void _onExternalTabChange() {
    final next = widget.tabNotifier?.value;
    if (next != null && next != _selectedTab && mounted) {
      setState(() => _selectedTab = next);
    }
  }

  void _onHealthStoreChanged() {
    if (!mounted) return;
    final generation = _store.accountGeneration;
    if (generation == _observedAccountGeneration) {
      _syncVitalSummaryFromStore();
      return;
    }
    _observedAccountGeneration = generation;
    setState(() {
      _data = null;
      _reportsError = null;
      _status = MomHealthLoadStatus.loading;
    });
  }

  void _syncVitalSummaryFromStore() {
    final current = _data;
    if (current == null || current.isSampleData) return;
    final readings = _store.vitalReadings;
    VitalKind? kindFor(String id) => switch (id) {
          'weight' => VitalKind.weight,
          'bp' => VitalKind.bloodPressure,
          'sugar' => VitalKind.bloodSugar,
          'heartRate' => VitalKind.heartRate,
          _ => null,
        };

    var changed = false;
    final updated = current.vitals.map((metric) {
      final kind = kindFor(metric.id);
      if (kind == null) return metric;
      final matching = readings.where((reading) => reading.kind == kind).toList()
        ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
      final latest = matching.isEmpty ? null : matching.first;
      final value = latest?.value ?? '—';
      final unit = latest?.unit ?? metric.unit;
      final status = latest == null ? 'No data' : 'Recorded';
      if (value == metric.value && unit == metric.unit && status == metric.statusLabel) {
        return metric;
      }
      changed = true;
      final trendPoints = latest == null
          ? <double>[]
          : [...metric.trendPoints, _computeTrendPoint(metric.id, latest.value, metric.trendPoints)];
      if (trendPoints.length > 7) trendPoints.removeAt(0);
      return HealthVitalMetric(
        id: metric.id,
        title: metric.title,
        value: value,
        unit: unit,
        statusLabel: status,
        badgeTone: latest == null ? VitalBadgeTone.normal : metric.badgeTone,
        timestampLabel: latest == null ? 'No readings yet' : 'Latest reading',
        trendPoints: trendPoints,
      );
    }).toList();
    if (!changed) return;
    setState(() {
      _data = MomHealthSummaryData(
        vitals: updated,
        moods: current.moods,
        initialMoodId: current.initialMoodId,
        nutritionHighlights: current.nutritionHighlights,
        alsoTryFoods: current.alsoTryFoods,
        avoidFoods: current.avoidFoods,
        isSampleData: false,
        vitalReadings: current.vitalReadings,
      );
    });
  }

  ManualHealthEntry _manualEntryFromVital(VitalReadingEntry reading) =>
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

  void _onAuthChanged() {
    final uid = AuthController.instance.currentUser?.uid;
    if (uid == _observedUid || !mounted) return;
    _observedUid = uid;
    if (uid == null) {
      setState(() {
        _data = null;
        _reportsError = null;
        _status = MomHealthLoadStatus.loading;
      });
      return;
    }
    _loadHealthData();
  }

  Future<void> _loadHealthData() async {
    final requestGeneration = _store.accountGeneration;
    setState(() {
      _status = MomHealthLoadStatus.loading;
    });

    try {
      final loaded = _shouldUseBackend
          ? await MomHealthDataSource.loadBackendSummary(_vitalsRepository)
          : await MomHealthDataSource.loadHealthSummary();
      if (!mounted || requestGeneration != _store.accountGeneration) return;
      if (_shouldUseBackend) {
        // Apply fetched readings only after the request is confirmed to belong
        // to the current account. Data sources must not mutate shared state.
        _store.replaceVitalReadings(loaded.vitalReadings);
        try {
          final reports = await _healthRecordRepository.fetchRecords();
          if (!mounted || requestGeneration != _store.accountGeneration) return;
          _store.replaceMedicalRecords(reports);
          _reportsError = null;
        } catch (error) {
          if (!mounted || requestGeneration != _store.accountGeneration) return;
          _store.replaceMedicalRecords(const []);
          _reportsError = error.toString();
        }
      }
      if (!mounted || requestGeneration != _store.accountGeneration) return;
      setState(() {
        _data = loaded;
        _selectedMoodId = loaded.initialMoodId;
        _status = MomHealthLoadStatus.ready;
      });
    } catch (_) {
      if (!mounted || requestGeneration != _store.accountGeneration) return;
      setState(() {
        _store.replaceMedicalRecords(const []);
        _status = MomHealthLoadStatus.error;
      });
    }
  }

  Future<void> _showLogSheet(
    MomDashboardPalette palette, {
    String? initialVitalId,
  }) async {
    final vitals = _data?.vitals;
    if (vitals == null || vitals.isEmpty) return;

    final result = await showModalBottomSheet<({String vitalId, String value})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _LogVitalBottomSheet(
        palette: palette,
        vitals: vitals,
        initialVitalId: initialVitalId ?? vitals.first.id,
      ),
    );

    if (result == null || !mounted || _data == null) return;
    _applyVitalUpdate(result.vitalId, result.value);
  }

  Future<void> _applyVitalUpdate(String vitalId, String rawValue) async {
    final currentData = _data;
    if (currentData == null) return;
    final isTamil = AppLocalizations.of(context).isTamil;

    final kind = switch (vitalId) {
      'weight' => VitalKind.weight,
      'bp' => VitalKind.bloodPressure,
      'sugar' => VitalKind.bloodSugar,
      _ => VitalKind.heartRate,
    };

    // 1. Prevent rapid duplicate entries of the same vital within 60 seconds.
    final now = DateTime.now();
    final sameKind = _store.vitalReadings.where((r) => r.kind == kind).toList()
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    final latestSame = sameKind.isNotEmpty ? sameKind.first : null;
    if (latestSame != null &&
        now.difference(latestSame.recordedAt).inSeconds.abs() < 60) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isTamil
                ? 'ஒரு நிமிடத்திற்கு முன்பே பதிவு செய்யப்பட்டுள்ளது. சற்று காத்திருந்து மீண்டும் பதிவு செய்யவும்.'
                : 'Already logged less than a minute ago. Please wait a moment before logging again.',
          ),
        ),
      );
      return;
    }

    // 2. Basic range validation & unusual weight-jump confirmation.
    final numeric = double.tryParse(
      rawValue.split('/').first.replaceAll(RegExp(r'[^0-9.]'), ''),
    );
    if (kind == VitalKind.weight) {
      if (numeric == null || numeric < 25 || numeric > 250) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isTamil
                  ? 'சரியான எடையை உள்ளிடவும் (25–250 kg).'
                  : 'Please enter a valid weight (25–250 kg).',
            ),
          ),
        );
        return;
      }
      if (latestSame != null) {
        final prevNum = double.tryParse(
          latestSame.value.replaceAll(RegExp(r'[^0-9.]'), ''),
        );
        if (prevNum != null) {
          final diff = (numeric - prevNum).abs();
          final hoursSince = now.difference(latestSame.recordedAt).inHours.abs();
          if ((hoursSince <= 48 && diff >= 5) || diff >= 10) {
            final confirmed = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(
                  isTamil
                      ? 'எடையில் பெரிய மாற்றம்'
                      : 'Unusual weight change',
                ),
                content: Text(
                  isTamil
                      ? 'முந்தைய பதிவு ${prevNum.toStringAsFixed(1)} kg, தற்போது ${numeric.toStringAsFixed(1)} kg (${diff.toStringAsFixed(1)} kg மாற்றம்). இது சரியா?'
                      : 'Your previous weight was ${prevNum.toStringAsFixed(1)} kg and you entered ${numeric.toStringAsFixed(1)} kg (${diff.toStringAsFixed(1)} kg change). Is this correct?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: Text(isTamil ? 'திருத்து' : 'Edit'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: Text(isTamil ? 'சேமி' : 'Save anyway'),
                  ),
                ],
              ),
            );
            if (confirmed != true || !mounted) return;
          }
        }
      }
    } else if (vitalId != 'hemoglobin' &&
        kind == VitalKind.heartRate &&
        (numeric == null || numeric < 30 || numeric > 220)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isTamil
                ? 'சரியான இதயத் துடிப்பை உள்ளிடவும் (30–220 bpm).'
                : 'Please enter a valid heart rate (30–220 bpm).',
          ),
        ),
      );
      return;
    } else if (kind == VitalKind.bloodSugar &&
        (numeric == null || numeric < 20 || numeric > 600)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isTamil
                ? 'சரியான இரத்த சர்க்கரை அளவை உள்ளிடவும் (20–600 mg/dL).'
                : 'Please enter a valid blood sugar value (20–600 mg/dL).',
          ),
        ),
      );
      return;
    }

    VitalReadingEntry persisted;
    try {
      persisted = _shouldUseBackend
          ? await _vitalsRepository.createVital(
              VitalPayload(
                kind: kind,
                value: rawValue,
                unit: currentData.vitals.firstWhere((v) => v.id == vitalId).unit,
                recordedAt: DateTime.now(),
              ),
            )
          : VitalReadingEntry(
              id: 'vital_${DateTime.now().microsecondsSinceEpoch}',
              kind: kind,
              value: rawValue,
              unit: currentData.vitals.firstWhere((v) => v.id == vitalId).unit,
              recordedAt: DateTime.now(),
            );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to save vital reading: $error')),
      );
      return;
    }

    final updatedVitals = currentData.vitals.map((metric) {
      if (metric.id != vitalId) return metric;
      final newPoint = _computeTrendPoint(vitalId, rawValue, metric.trendPoints);
      final nextPoints = [...metric.trendPoints, newPoint];
      if (nextPoints.length > 7) {
        nextPoints.removeAt(0);
      }
      return HealthVitalMetric(
        id: metric.id,
        title: metric.title,
        value: rawValue,
        unit: metric.unit,
        statusLabel: metric.statusLabel,
        badgeTone: metric.badgeTone,
        timestampLabel: 'Just now',
        trendPoints: nextPoints,
      );
    }).toList();

    setState(() {
      _data = MomHealthSummaryData(
        vitals: updatedVitals,
        moods: currentData.moods,
        initialMoodId: currentData.initialMoodId,
        nutritionHighlights: currentData.nutritionHighlights,
        alsoTryFoods: currentData.alsoTryFoods,
        avoidFoods: currentData.avoidFoods,
        isSampleData: false,
        vitalReadings: currentData.vitalReadings,
      );
    });

    LocalHealthTrackingStore.instance.addVitalReading(persisted);
  }

  double _computeTrendPoint(
    String vitalId,
    String rawValue,
    List<double> existing,
  ) {
    final firstNum = double.tryParse(
      rawValue.split('/').first.replaceAll(RegExp(r'[^0-9.]'), ''),
    );
    if (firstNum == null) {
      return existing.isNotEmpty ? existing.last : 0.6;
    }
    return switch (vitalId) {
      'weight' => ((firstNum - 45.0) / 45.0).clamp(0.15, 0.95),
      'bp' => ((firstNum - 90.0) / 60.0).clamp(0.15, 0.95),
      'sugar' => ((firstNum - 60.0) / 80.0).clamp(0.15, 0.95),
      'hemoglobin' => ((firstNum - 8.0) / 7.0).clamp(0.15, 0.95),
      _ => 0.65,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Health + Log Row.
              Row(
                children: [
                  Expanded(
                    child: Text(
                      AppLocalizations.of(context).healthTitle,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: palette.titleColor,
                      ),
                    ),
                  ),
                  Material(
                    color: palette.accentColor,
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _showLogSheet(palette),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.add_rounded,
                                size: 17, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              AppLocalizations.of(context).logButtonLabel,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildSegmentedTabs(palette, isDark),
              const SizedBox(height: 16),
              if (_status == MomHealthLoadStatus.loading)
                _buildLoadingState(palette)
              else if (_status == MomHealthLoadStatus.error)
                _buildErrorState(palette)
              else if (_status == MomHealthLoadStatus.empty || _data == null)
                _buildEmptyState(palette)
              else
                _buildTabBody(palette, isDark, _data!),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentedTabs(MomDashboardPalette palette, bool isDark) {
    final l10n = AppLocalizations.of(context);
    final tabs = [
      (tab: MomHealthTab.tracker, label: l10n.healthTabTracker),
      (tab: MomHealthTab.diet, label: l10n.healthTabDiet),
      (tab: MomHealthTab.exercise, label: l10n.healthTabExercise),
      (tab: MomHealthTab.reminders, label: l10n.healthTabReminders),
      (tab: MomHealthTab.reports, label: l10n.healthTabReports),
    ];

    final selectedIndex = tabs.indexWhere((e) => e.tab == _selectedTab);
    final textScaler = MediaQuery.textScalerOf(context);
    final weights = tabs.map((entry) {
      final painter = TextPainter(
        text: TextSpan(
          text: entry.label,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        maxLines: 1,
        textDirection: Directionality.of(context),
        textScaler: textScaler,
      )..layout();
      return painter.width + 20.0;
    }).toList();

    return LiquidGlassSlidingBar(
      itemCount: tabs.length,
      itemWeights: weights,
      selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
      height: 46,
      borderRadius: 999,
      pillBorderRadius: 999,
      padding: const EdgeInsets.all(4.5),
      palette: palette,
      isDark: isDark,
      onSelected: (index) {
        setState(() {
          _selectedTab = tabs[index].tab;
        });
      },
      itemBuilder: (context, index, isSelected) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tabs[index].label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? palette.accentColor : palette.titleColor,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTabBody(
    MomDashboardPalette palette,
    bool isDark,
    MomHealthSummaryData data,
  ) {
    return switch (_selectedTab) {
      MomHealthTab.tracker => _buildTrackerTab(palette, isDark, data),
      MomHealthTab.diet => NutritionDietSection(
          palette: palette,
          isDark: isDark,
          summaryData: data,
        ),
      MomHealthTab.exercise => ExerciseWellnessSection(
          palette: palette,
          isDark: isDark,
        ),
      MomHealthTab.reminders => RemindersSection(
          palette: palette,
          isDark: isDark,
        ),
      MomHealthTab.reports => _buildReportsSection(palette, isDark),
    };
  }

  Widget _buildTrackerTab(
    MomDashboardPalette palette,
    bool isDark,
    MomHealthSummaryData data,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 2x2 Vitals Grid.
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: data.vitals.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.96,
          ),
          itemBuilder: (context, index) {
            final metric = data.vitals[index];
            return _VitalMetricCard(
              palette: palette,
              isDark: isDark,
              metric: metric,
              onTap: () => _showLogSheet(palette, initialVitalId: metric.id),
            );
          },
        ),
        const SizedBox(height: 20),
        Text(
          'How are you feeling?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
        const SizedBox(height: 10),
        _buildMoodSelector(palette, isDark, data.moods),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: Text(
                'Eat well this week',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
            ),
            GestureDetector(
              onTap: () {
                setState(() {
                  _selectedTab = MomHealthTab.diet;
                });
              },
              child: Text(
                'Full plan',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: palette.accentColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _buildDietSection(palette, isDark, data),
      ],
    );
  }

  void _saveMoodReason(MoodOption selectedMood) {
    final note = _moodNoteController.text.trim();
    _store.addMoodEntry(
      MoodJournalEntry(
        id: 'mood_${DateTime.now().microsecondsSinceEpoch}',
        moodId: selectedMood.id,
        emoji: selectedMood.emoji,
        label: selectedMood.label,
        recordedAt: DateTime.now(),
        notes: note,
      ),
    );
    setState(() {
      _savedMoodNote = note.isEmpty ? null : note;
      _promptMoodId = null;
      _moodNoteController.clear();
    });
  }

  Widget _buildMoodSelector(
    MomDashboardPalette palette,
    bool isDark,
    List<MoodOption> moods,
  ) {
    final selectedIndex = moods.indexWhere((m) => m.id == _selectedMoodId);
    final safeIndex = selectedIndex < 0 ? 0 : selectedIndex;
    final selectedMood = moods.isNotEmpty ? moods[safeIndex] : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LiquidGlassSlidingBar(
          itemCount: moods.length,
          selectedIndex: safeIndex,
          height: 74,
          borderRadius: 24,
          pillBorderRadius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          palette: palette,
          isDark: isDark,
          onSelected: (index) {
            final mood = moods[index];
            setState(() {
              _selectedMoodId = mood.id;
              _promptMoodId = mood.id;
              _savedMoodNote = null;
            });
          },
          itemBuilder: (context, index, isSelected) {
            final mood = moods[index];
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  mood.emoji,
                  style: const TextStyle(fontSize: 24),
                ),
                const SizedBox(height: 4),
                Text(
                  mood.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? palette.accentColor
                        : palette.subtitleColor,
                  ),
                ),
              ],
            );
          },
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: (_promptMoodId != null && selectedMood != null)
              ? Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: MomGlassCard(
                    palette: palette,
                    borderRadius: 20,
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              selectedMood.emoji,
                              style: const TextStyle(fontSize: 18),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'What makes you feel ${selectedMood.label.toLowerCase()}?',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _promptMoodId = null;
                                });
                              },
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: palette.subtitleColor,
                              ),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _moodNoteController,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) =>
                                    _saveMoodReason(selectedMood),
                                decoration: InputDecoration(
                                  hintText:
                                      'Share what makes you feel this way...',
                                  hintStyle: TextStyle(
                                    fontSize: 13,
                                    color: palette.subtitleColor,
                                  ),
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  filled: true,
                                  fillColor: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.white.withValues(alpha: 0.72),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () => _saveMoodReason(selectedMood),
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.accentColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: const Text('Save'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              : (_savedMoodNote != null && selectedMood != null)
              ? Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Text(
                    'Note: $_savedMoodNote',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: palette.subtitleColor,
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildDietSection(
    MomDashboardPalette palette,
    bool isDark,
    MomHealthSummaryData data,
  ) {
    final goodHeadingColor =
        isDark ? const Color(0xFF4ADE80) : const Color(0xFF1E9B63);
    final avoidHeadingColor =
        isDark ? const Color(0xFFFF8A8A) : const Color(0xFFD64550);
    final avoidChipBg = isDark
        ? const Color(0xFFD64550).withValues(alpha: 0.18)
        : const Color(0xFFFDECEC);
    final innerTileColor = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.white.withValues(alpha: 0.65);

    return MomGlassCard(
      palette: palette,
      borderRadius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Good for you & baby',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: goodHeadingColor,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: data.nutritionHighlights.asMap().entries.map((entry) {
              final index = entry.key;
              final item = entry.value;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right:
                        index < data.nutritionHighlights.length - 1 ? 8 : 0,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: innerTileColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: palette.glassBorder.withValues(alpha: 0.55),
                        width: 0.9,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: item.badgeColor,
                          ),
                          child: Center(
                            child: Text(
                              item.code,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.benefit,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: palette.subtitleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Text(
            data.alsoTryFoods,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: palette.subtitleColor,
            ),
          ),
          const SizedBox(height: 16),
          if (data.avoidFoods.isNotEmpty) ...[
            Text(
              'Avoid for now',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: avoidHeadingColor,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: data.avoidFoods
                  .map(
                    (food) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: avoidChipBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.close_rounded,
                            size: 13,
                            color: avoidHeadingColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            food,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: avoidHeadingColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingState(MomDashboardPalette palette) {
    return MomGlassCard(
      palette: palette,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              minHeight: 6,
              backgroundColor: palette.trackColor,
              valueColor: AlwaysStoppedAnimation<Color>(palette.accentColor),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Loading Health Tracker...',
            style: TextStyle(fontSize: 14, color: palette.subtitleColor),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(MomDashboardPalette palette) {
    return MomGlassCard(
      palette: palette,
      padding: const EdgeInsets.all(24),
      child: Text(
        'No health logs recorded yet.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, color: palette.subtitleColor),
      ),
    );
  }

  Widget _buildErrorState(MomDashboardPalette palette) {
    return MomGlassCard(
      palette: palette,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            'Unable to load health tracker',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.titleColor,
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: _loadHealthData,
            child: Text(
              'Try Again',
              style: TextStyle(color: palette.accentColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportsSection(MomDashboardPalette palette, bool isDark) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();

    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final allEntries = <ManualHealthEntry>[
          ..._store.manualHealthEntries,
          ..._store.vitalReadings.map(_manualEntryFromVital),
        ]..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
        final entries = allEntries.where((entry) {
          if (_reportDateFilterDays == null) return true;
          return now.difference(entry.recordedAt).inDays <=
              _reportDateFilterDays!;
        }).toList();

        final sourceRecords = _store.medicalRecords;
        final records = sourceRecords.where((record) {
          if (_reportCategoryFilter != null &&
              record.category != _reportCategoryFilter) {
            return false;
          }
          if (_reportDateFilterDays == null) return true;
          return now.difference(record.recordDate).inDays <=
              _reportDateFilterDays!;
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_reportsError != null && _shouldUseBackend)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Unable to load reports. Retry the health page to try again.',
                  style: TextStyle(fontSize: 12, color: palette.subtitleColor),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => HealthRecordsScreen(
                          repository: _shouldUseBackend
                              ? _healthRecordRepository
                              : null,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.folder_copy_outlined, size: 18),
                    label: Text(l10n.healthRecordsTitle),
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accentColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HealthEntryScreen(),
                      ),
                    ),
                    icon: const Icon(Icons.edit_note_rounded, size: 18),
                    label: Text(l10n.logHealthEntryLabel),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Date-based filter chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final option in [
                    (days: null, label: 'All Dates'),
                    (days: 7, label: 'Last 7 Days'),
                    (days: 30, label: 'Last 30 Days'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(option.label),
                        selected: _reportDateFilterDays == option.days,
                        onSelected: (_) {
                          setState(() {
                            _reportDateFilterDays = option.days;
                          });
                        },
                        selectedColor:
                            palette.accentColor.withValues(alpha: 0.18),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: _reportDateFilterDays == option.days
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _reportDateFilterDays == option.days
                              ? palette.accentColor
                              : palette.titleColor,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Category-based filter chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(l10n.allCategoriesLabel),
                      selected: _reportCategoryFilter == null,
                      onSelected: (_) {
                        setState(() {
                          _reportCategoryFilter = null;
                        });
                      },
                      selectedColor:
                          palette.accentColor.withValues(alpha: 0.18),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: _reportCategoryFilter == null
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: _reportCategoryFilter == null
                            ? palette.accentColor
                            : palette.titleColor,
                      ),
                    ),
                  ),
                  ...HealthRecordCategory.values.map((category) {
                    final selected = _reportCategoryFilter == category;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          healthRecordCategoryLabel(category, l10n.isTamil),
                        ),
                        selected: selected,
                        onSelected: (_) {
                          setState(() {
                            _reportCategoryFilter = selected ? null : category;
                          });
                        },
                        selectedColor:
                            palette.accentColor.withValues(alpha: 0.18),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? palette.accentColor
                              : palette.titleColor,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Text(
              l10n.healthEntryHistoryLabel,
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: palette.titleColor,
              ),
            ),
            const SizedBox(height: 8),
            if (entries.isEmpty)
              MomGlassCard(
                palette: palette,
                borderRadius: 20,
                padding: const EdgeInsets.all(18),
                child: Text(
                  'No health entries match this filter yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                ),
              ),
            const SizedBox(height: 16),

            Text(
              l10n.medicalRecordHistoryLabel,
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: palette.titleColor,
              ),
            ),
            const SizedBox(height: 8),
            if (records.isEmpty)
              MomGlassCard(
                palette: palette,
                borderRadius: 20,
                padding: const EdgeInsets.all(18),
                child: Text(
                  'No medical records match this filter yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.subtitleColor,
                  ),
                ),
              )
            else
              ...records.map(
                (record) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: MomGlassCard(
                    palette: palette,
                    borderRadius: 18,
                    padding: const EdgeInsets.all(14),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            HealthRecordDetailsScreen(recordId: record.id),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          healthRecordCategoryIcon(record.category),
                          color: palette.accentColor,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                record.title,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              Text(
                                '${healthRecordCategoryLabel(record.category, l10n.isTamil)} · ${formatRecordDate(record.recordDate)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.subtitleColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: palette.subtitleColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _LogVitalBottomSheet extends StatefulWidget {
  const _LogVitalBottomSheet({
    required this.palette,
    required this.vitals,
    required this.initialVitalId,
  });

  final MomDashboardPalette palette;
  final List<HealthVitalMetric> vitals;
  final String initialVitalId;

  @override
  State<_LogVitalBottomSheet> createState() => _LogVitalBottomSheetState();
}

class _LogVitalBottomSheetState extends State<_LogVitalBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  late String _selectedVitalId;
  late final TextEditingController _valueController;

  static String _editableValue(String raw) {
    final v = raw.trim();
    if (v.isEmpty ||
        v == '—' ||
        v == '–' ||
        v == '-' ||
        v == '--' ||
        v.toLowerCase() == 'n/a') {
      return '';
    }
    return v;
  }

  static String _hintFor(String vitalId) {
    final id = vitalId.toLowerCase();
    if (id.contains('bp') || id.contains('pressure')) return 'e.g. 118/76';
    if (id.contains('weight')) return 'e.g. 64.5';
    if (id.contains('sugar') || id.contains('glucose')) return 'e.g. 92';
    if (id.contains('heart') || id.contains('hr') || id.contains('pulse')) {
      return 'e.g. 78';
    }
    if (id.contains('hb') || id.contains('hemo')) return 'e.g. 11.8';
    return 'Enter value';
  }

  @override
  void initState() {
    super.initState();
    _selectedVitalId = widget.initialVitalId;
    final current = widget.vitals.firstWhere((v) => v.id == _selectedVitalId);
    _valueController = TextEditingController(
      text: _editableValue(current.value),
    );
  }

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final selectedMetric =
        widget.vitals.firstWhere((v) => v.id == _selectedVitalId);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + 20),
      child: MomGlassCard(
        palette: palette,
        borderRadius: 26,
        padding: const EdgeInsets.all(22),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Log Health Entry',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _selectedVitalId,
                dropdownColor: palette.scaffoldBackground,
                style: TextStyle(color: palette.titleColor, fontSize: 14.5),
                decoration: InputDecoration(
                  labelText: 'Select Vital',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                items: widget.vitals
                    .map(
                      (v) => DropdownMenuItem(
                        value: v.id,
                        child: Text(v.title.replaceAll('\n', ' ')),
                      ),
                    )
                    .toList(),
                onChanged: (id) {
                  if (id == null) return;
                  final next = widget.vitals.firstWhere((v) => v.id == id);
                  setState(() {
                    _selectedVitalId = id;
                    _valueController.text = _editableValue(next.value);
                  });
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _valueController,
                style: TextStyle(color: palette.titleColor),
                decoration: InputDecoration(
                  labelText: selectedMetric.unit.isNotEmpty
                      ? 'Value (${selectedMetric.unit})'
                      : 'Value',
                  hintText: _hintFor(_selectedVitalId),
                  hintStyle: TextStyle(
                    color: palette.subtitleColor.withValues(alpha: 0.65),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                validator: (v) =>
                    _editableValue(v ?? '').isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton(
                  onPressed: () {
                    if (!(_formKey.currentState?.validate() ?? false)) return;
                    Navigator.of(context).pop((
                      vitalId: _selectedVitalId,
                      value: _valueController.text.trim(),
                    ));
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accentColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Save Entry',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HealthEntryScreen(),
                      ),
                    );
                  },
                  icon: Icon(
                    Icons.edit_note_rounded,
                    size: 18,
                    color: palette.accentColor,
                  ),
                  label: Text(
                    'Open Full Health Entry Form',
                    style: TextStyle(
                      color: palette.accentColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VitalMetricCard extends StatelessWidget {
  const _VitalMetricCard({
    required this.palette,
    required this.isDark,
    required this.metric,
    required this.onTap,
  });

  final MomDashboardPalette palette;
  final bool isDark;
  final HealthVitalMetric metric;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (badgeBg, badgeFg) = switch (metric.badgeTone) {
      VitalBadgeTone.positive || VitalBadgeTone.normal => (
          isDark
              ? const Color(0xFF1F9D63).withValues(alpha: 0.22)
              : const Color(0xFFE1F5EC),
          isDark ? const Color(0xFF6EE7B7) : const Color(0xFF1C8F5B),
        ),
      VitalBadgeTone.warning => (
          isDark
              ? const Color(0xFFD97706).withValues(alpha: 0.24)
              : const Color(0xFFFDEBD7),
          isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
        ),
    };

    return MomGlassCard(
      palette: palette,
      borderRadius: 22,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  metric.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                    color: palette.subtitleColor,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  metric.statusLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  metric.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: palette.titleColor,
                  ),
                ),
              ),
              if (metric.unit.isNotEmpty) ...[
                const SizedBox(width: 3),
                Text(
                  metric.unit,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: palette.subtitleColor,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: CustomPaint(
              size: const Size(double.infinity, double.infinity),
              painter: _SparklinePainter(
                points: metric.trendPoints,
                lineColor: palette.accentColor,
                fillColor: palette.accentColor.withValues(alpha: 0.14),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            metric.timestampLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: palette.subtitleColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({
    required this.points,
    required this.lineColor,
    required this.fillColor,
  });

  final List<double> points;
  final Color lineColor;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2 || size.width <= 0 || size.height <= 0) return;

    final linePath = Path();
    final fillPath = Path();

    final stepX = size.width / (points.length - 1);
    for (var i = 0; i < points.length; i++) {
      final x = i * stepX;
      final y = size.height - (points[i].clamp(0.0, 1.0) * (size.height - 6)) - 3;

      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );

    final lastX = size.width;
    final lastY =
        size.height - (points.last.clamp(0.0, 1.0) * (size.height - 6)) - 3;
    canvas.drawCircle(
      Offset(lastX - 1, lastY),
      2.5,
      Paint()..color = lineColor,
    );
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.lineColor != lineColor;
  }
}

/// Reusable spring-animated sliding Liquid Glass pill bar supporting both
/// tap selection and horizontal drag gestures.
class LiquidGlassSlidingBar extends StatefulWidget {
  const LiquidGlassSlidingBar({
    super.key,
    required this.itemCount,
    required this.selectedIndex,
    required this.onSelected,
    required this.itemBuilder,
    required this.height,
    required this.borderRadius,
    required this.pillBorderRadius,
    required this.padding,
    required this.palette,
    required this.isDark,
    this.itemWeights,
  });

  final int itemCount;
  final List<double>? itemWeights;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Widget Function(BuildContext context, int index, bool isSelected)
      itemBuilder;
  final double height;
  final double borderRadius;
  final double pillBorderRadius;
  final EdgeInsets padding;
  final MomDashboardPalette palette;
  final bool isDark;

  @override
  State<LiquidGlassSlidingBar> createState() => _LiquidGlassSlidingBarState();
}

class _LiquidGlassSlidingBarState extends State<LiquidGlassSlidingBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pillController;
  bool _isDragging = false;
  double _innerWidth = 0;

  static const SpringDescription _spring = SpringDescription(
    mass: 1.0,
    stiffness: 340.0,
    damping: 26.0,
  );

  double get _maxIndex => math.max(0, widget.itemCount - 1).toDouble();

  @override
  void initState() {
    super.initState();
    _pillController = AnimationController.unbounded(
      vsync: this,
      value: widget.selectedIndex.toDouble(),
    );
  }

  @override
  void didUpdateWidget(covariant LiquidGlassSlidingBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isDragging && widget.selectedIndex != oldWidget.selectedIndex) {
      _animatePillTo(widget.selectedIndex.toDouble());
    }
  }

  @override
  void dispose() {
    _pillController.dispose();
    super.dispose();
  }

  void _animatePillTo(double target, {double velocity = 0.0}) {
    final simulation = SpringSimulation(
      _spring,
      _pillController.value,
      target.clamp(0.0, _maxIndex),
      velocity,
    );
    _pillController.animateWith(simulation);
  }

  void _handleDragStart(DragStartDetails details) {
    _pillController.stop();
    setState(() {
      _isDragging = true;
    });
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_innerWidth <= 0 || widget.itemCount <= 0) {
      return;
    }
    final slotWidth = _innerWidth / widget.itemCount;
    if (slotWidth <= 0) {
      return;
    }
    final deltaIndex = details.delta.dx / slotWidth;
    _pillController.value =
        (_pillController.value + deltaIndex).clamp(0.0, _maxIndex);
  }

  void _handleDragEnd(DragEndDetails details) {
    final velocityPx = details.primaryVelocity ?? 0.0;
    final slotWidth = (_innerWidth > 0 && widget.itemCount > 0)
        ? _innerWidth / widget.itemCount
        : 60.0;
    final velocityInSlots = velocityPx / slotWidth;

    int targetIndex;
    if (velocityInSlots.abs() > 1.2) {
      targetIndex = velocityInSlots > 0
          ? _pillController.value.ceil()
          : _pillController.value.floor();
    } else {
      targetIndex = _pillController.value.round();
    }
    targetIndex = targetIndex.clamp(0, widget.itemCount - 1);

    setState(() {
      _isDragging = false;
    });

    _animatePillTo(targetIndex.toDouble(), velocity: velocityInSlots * 0.25);
    widget.onSelected(targetIndex);
  }

  void _handleDragCancel() {
    setState(() {
      _isDragging = false;
    });
    _animatePillTo(widget.selectedIndex.toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final activePillColor = widget.isDark
        ? Colors.white.withValues(alpha: 0.18)
        : Colors.white.withValues(alpha: 0.92);

    return LayoutBuilder(
      builder: (context, constraints) {
        const borderWidth = 1.1;
        _innerWidth = math.max(
          constraints.maxWidth - widget.padding.horizontal - (borderWidth * 2),
          0.0,
        );
        final weights = widget.itemWeights;
        final totalWeight = (weights != null && weights.length == widget.itemCount)
            ? weights.fold<double>(0.0, (a, b) => a + b)
            : widget.itemCount.toDouble();
        final slotWidths = List<double>.generate(widget.itemCount, (i) {
          if (_innerWidth <= 0 || totalWeight <= 0) return 0.0;
          final w = (weights != null && weights.length == widget.itemCount)
              ? weights[i]
              : 1.0;
          return _innerWidth * (w / totalWeight);
        });
        final slotOffsets = <double>[];
        double runningLeft = 0.0;
        for (final w in slotWidths) {
          slotOffsets.add(runningLeft);
          runningLeft += w;
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: _handleDragStart,
          onHorizontalDragUpdate: _handleDragUpdate,
          onHorizontalDragEnd: _handleDragEnd,
          onHorizontalDragCancel: _handleDragCancel,
          child: Container(
            height: widget.height,
            padding: widget.padding,
            decoration: BoxDecoration(
              color: widget.palette.glassFillGradient.first,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(
                color: widget.palette.glassBorder,
                width: borderWidth,
              ),
              boxShadow: [
                BoxShadow(
                  color: widget.palette.glassShadow.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: AnimatedBuilder(
              animation: _pillController,
              builder: (context, _) {
                final clamped = _pillController.value.clamp(0.0, _maxIndex);
                final highlightedIndex =
                    clamped.round().clamp(0, widget.itemCount - 1);
                final lowerIdx = clamped.floor().clamp(0, widget.itemCount - 1);
                final upperIdx = clamped.ceil().clamp(0, widget.itemCount - 1);
                final frac = clamped - lowerIdx;
                final pillLeft = slotWidths.isEmpty
                    ? 0.0
                    : slotOffsets[lowerIdx] +
                        (slotOffsets[upperIdx] - slotOffsets[lowerIdx]) * frac;
                final pillWidth = slotWidths.isEmpty
                    ? 0.0
                    : slotWidths[lowerIdx] +
                        (slotWidths[upperIdx] - slotWidths[lowerIdx]) * frac;

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (pillWidth > 0)
                      Positioned(
                        left: pillLeft,
                        top: 0,
                        bottom: 0,
                        width: pillWidth,
                        child: AnimatedScale(
                          scale: _isDragging ? 1.04 : 1.0,
                          duration: const Duration(milliseconds: 140),
                          curve: Curves.easeOutCubic,
                          child: Container(
                            decoration: BoxDecoration(
                              color: activePillColor,
                              borderRadius: BorderRadius.circular(
                                widget.pillBorderRadius,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: widget.palette.glassShadow.withValues(
                                    alpha: 0.10,
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: Row(
                        children: List.generate(widget.itemCount, (index) {
                          final isHighlighted = _isDragging
                              ? index == highlightedIndex
                              : index == widget.selectedIndex;
                          final flexWeight = (weights != null &&
                                  weights.length == widget.itemCount)
                              ? math.max(1, weights[index].round())
                              : 1;
                          return Expanded(
                            flex: flexWeight,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => widget.onSelected(index),
                              child: SizedBox.expand(
                                child: Center(
                                  child: widget.itemBuilder(
                                    context,
                                    index,
                                    isHighlighted,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}
