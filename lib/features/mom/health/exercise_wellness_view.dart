import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'health_entry_screen.dart';
import 'health_records_screen.dart';
import 'health_tracking_store.dart';
import 'nutrition_diet_view.dart';

class ExerciseActivityGuide {
  const ExerciseActivityGuide({
    required this.category,
    required this.name,
    required this.shortDescription,
    required this.suggestedMinutes,
    required this.icon,
    required this.instructions,
  });

  final ExerciseCategory category;
  final String name;
  final String shortDescription;
  final int suggestedMinutes;
  final IconData icon;
  final List<String> instructions;
}

List<ExerciseActivityGuide> buildExerciseGuides(bool isTamil) {
  return [
    ExerciseActivityGuide(
      category: ExerciseCategory.walking,
      name: isTamil ? 'நடைப்பயிற்சி' : 'Walking',
      shortDescription: isTamil
          ? 'மென்மையான, சீரான வேகத்தில் நடை.'
          : 'Gentle, steady-paced outdoor or indoor walking.',
      suggestedMinutes: 20,
      icon: Icons.directions_walk_rounded,
      instructions: const [
        'Wear supportive footwear and walk on flat, even surfaces.',
        'Keep a comfortable pace where you can hold a conversation.',
        'Stay hydrated and stop immediately if you feel dizzy or uncomfortable.',
      ],
    ),
    ExerciseActivityGuide(
      category: ExerciseCategory.prenatalYoga,
      name: isTamil ? 'மகப்பேறு யோகா' : 'Prenatal Yoga',
      shortDescription: isTamil
          ? 'சமநிலை மற்றும் தளர்வுக்கான எளிய ஆசனங்கள்.'
          : 'Mindful posture and gentle mobility movements.',
      suggestedMinutes: 15,
      icon: Icons.self_improvement_rounded,
      instructions: const [
        'Use a supportive mat and props such as cushions or blocks.',
        'Avoid deep twists or lying flat on your back for long periods.',
        'Move slowly with steady breathing and stop if any strain occurs.',
      ],
    ),
    ExerciseActivityGuide(
      category: ExerciseCategory.breathingExercises,
      name: isTamil ? 'மூச்சுப் பயிற்சி' : 'Breathing Exercises',
      shortDescription: isTamil
          ? 'மன அமைதிக்கான மெதுவான மூச்சுப் பயிற்சி.'
          : 'Calm belly breathing to support relaxation.',
      suggestedMinutes: 10,
      icon: Icons.air_rounded,
      instructions: const [
        'Sit upright in a comfortable supported chair or cushion.',
        'Inhale slowly through your nose for 4 counts and exhale gently for 6 counts.',
        'Keep breaths effortless without holding your breath.',
      ],
    ),
    ExerciseActivityGuide(
      category: ExerciseCategory.gentleStretching,
      name: isTamil ? 'மென்மையான நீட்சி' : 'Gentle Stretching',
      shortDescription: isTamil
          ? 'தோள், கழுத்து மற்றும் கால் தசைகளுக்கான நீட்சி.'
          : 'Light stretches for shoulders, neck, and calves.',
      suggestedMinutes: 10,
      icon: Icons.accessibility_new_rounded,
      instructions: const [
        'Stretch only to mild tension, never into pain or overextension.',
        'Keep movements smooth without bouncing.',
        'Stop immediately if you notice cramping or discomfort.',
      ],
    ),
    ExerciseActivityGuide(
      category: ExerciseCategory.relaxation,
      name: isTamil ? 'மன தளர்வு' : 'Relaxation',
      shortDescription: isTamil
          ? 'உடல் மற்றும் மன ஓய்வுக்கான அமைதி நேரம்.'
          : 'Quiet guided rest and progressive muscle release.',
      suggestedMinutes: 15,
      icon: Icons.spa_outlined,
      instructions: const [
        'Rest on your left side with a pillow supporting your knees.',
        'Gently relax your jaw, shoulders, and hands.',
        'Focus on calm, unhurried rest.',
      ],
    ),
  ];
}

/// Standalone Exercise & Wellness screen.
class ExerciseWellnessScreen extends StatelessWidget {
  const ExerciseWellnessScreen({super.key});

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
          l10n.exerciseWellnessTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: ExerciseWellnessSection(
                  palette: palette,
                  isDark: isDark,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable Exercise & Wellness section embedded in Mom Health Exercise tab
/// and [ExerciseWellnessScreen].
class ExerciseWellnessSection extends StatelessWidget {
  const ExerciseWellnessSection({
    super.key,
    required this.palette,
    required this.isDark,
  });

  final MomDashboardPalette palette;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final store = LocalHealthTrackingStore.instance;
    final guides = buildExerciseGuides(l10n.isTamil);

    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final sessions = store.exerciseSessions;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MomGlassCard(
              palette: palette,
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.health_and_safety_outlined,
                    size: 20,
                    color: palette.accentColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.exerciseSafetyNote,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.exerciseWellnessTitle,
                    style: TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w700,
                      color: palette.titleColor,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const WellnessHistoryScreen(),
                    ),
                  ),
                  icon: Icon(
                    Icons.history_rounded,
                    size: 17,
                    color: palette.accentColor,
                  ),
                  label: Text(
                    l10n.wellnessHistoryTitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: palette.accentColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...guides.map(
              (guide) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: MomGlassCard(
                  palette: palette,
                  borderRadius: 22,
                  padding: const EdgeInsets.all(16),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ExerciseDetailsScreen(guide: guide),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: palette.badgeFill,
                        ),
                        child: Icon(
                          guide.icon,
                          size: 22,
                          color: palette.accentColor,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              guide.name,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: palette.titleColor,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              guide.shortDescription,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: palette.subtitleColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Suggested: ${guide.suggestedMinutes} min · View Details',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: palette.accentColor,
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
            const SizedBox(height: 8),
            Text(
              'Recorded Activity History',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: palette.titleColor,
              ),
            ),
            const SizedBox(height: 8),
            if (sessions.isEmpty)
              MomGlassCard(
                palette: palette,
                borderRadius: 20,
                padding: const EdgeInsets.all(18),
                child: Text(
                  'No exercise sessions recorded yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.subtitleColor,
                  ),
                ),
              )
            else
              ...sessions.map(
                (s) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: MomGlassCard(
                    palette: palette,
                    borderRadius: 18,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${s.activityName} · ${s.durationMinutes} min',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              Text(
                                '${formatRecordDate(s.completedAt)} · ${formatEntryTime(s.completedAt)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.subtitleColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => store.deleteExerciseSession(s.id),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: Color(0xFFD9385A),
                          ),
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

/// Activity details and manual session recording screen.
class ExerciseDetailsScreen extends StatefulWidget {
  const ExerciseDetailsScreen({
    super.key,
    required this.guide,
  });

  final ExerciseActivityGuide guide;

  @override
  State<ExerciseDetailsScreen> createState() => _ExerciseDetailsScreenState();
}

class _ExerciseDetailsScreenState extends State<ExerciseDetailsScreen> {
  bool _sessionActive = false;
  bool _paused = false;
  late int _durationMinutes;
  int _elapsedSeconds = 0;
  Timer? _timer;
  final TextEditingController _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _durationMinutes = widget.guide.suggestedMinutes;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _notesController.dispose();
    super.dispose();
  }

  int get _targetSeconds => _durationMinutes * 60;
  int get _remainingSeconds => (_targetSeconds - _elapsedSeconds).clamp(0, _targetSeconds);

  String _formatClock(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() {
      _sessionActive = true;
      _paused = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_paused) return;
      setState(() {
        _elapsedSeconds++;
      });
      if (_elapsedSeconds >= _targetSeconds) {
        timer.cancel();
        _saveSession(_durationMinutes);
      }
    });
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
  }

  void _stopTimer() {
    _timer?.cancel();
    setState(() {
      _sessionActive = false;
      _paused = false;
      _elapsedSeconds = 0;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Session stopped. Seek medical advice if you felt any discomfort.',
        ),
      ),
    );
  }

  void _completeTimedSession() {
    _timer?.cancel();
    final actualMinutes = _elapsedSeconds < 60
        ? 1
        : (_elapsedSeconds / 60).round().clamp(1, _durationMinutes);
    _saveSession(actualMinutes);
  }

  void _saveSession(int minutes) {
    LocalHealthTrackingStore.instance.addExerciseSession(
      ExerciseSessionEntry(
        id: 'ex_${DateTime.now().microsecondsSinceEpoch}',
        category: widget.guide.category,
        activityName: widget.guide.name,
        durationMinutes: minutes,
        completedAt: DateTime.now(),
        notes: _notesController.text.trim(),
      ),
    );
    setState(() {
      _sessionActive = false;
      _paused = false;
      _elapsedSeconds = 0;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${widget.guide.name} ($minutes min) added.',
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final guide = widget.guide;

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          guide.name,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MomGlassCard(
                      palette: palette,
                      borderRadius: 24,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  color: palette.badgeFill,
                                ),
                                child: Icon(
                                  guide.icon,
                                  size: 24,
                                  color: palette.accentColor,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      guide.name,
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    Text(
                                      'Suggested duration: ${guide.suggestedMinutes} min',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: palette.accentColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Instructions',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...guide.instructions.map(
                            (step) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '• ',
                                    style: TextStyle(
                                      color: palette.accentColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      step,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        height: 1.4,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    MomGlassCard(
                      palette: palette,
                      borderRadius: 22,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Session Duration: $_durationMinutes min',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                          Slider(
                            value: _durationMinutes.toDouble(),
                            min: 5,
                            max: 60,
                            divisions: 11,
                            activeColor: palette.accentColor,
                            onChanged: _sessionActive
                                ? null
                                : (val) {
                                    setState(() {
                                      _durationMinutes = val.round();
                                    });
                                  },
                          ),
                          if (_sessionActive) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: palette.badgeFill,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    _formatClock(_remainingSeconds),
                                    style: TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w800,
                                      color: palette.accentColor,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _paused
                                        ? 'Paused · Elapsed ${_formatClock(_elapsedSeconds)}'
                                        : 'Remaining · Elapsed ${_formatClock(_elapsedSeconds)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: palette.subtitleColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextField(
                            controller: _notesController,
                            decoration: InputDecoration(
                              labelText: 'Session Notes (Optional)',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (!_sessionActive)
                            FilledButton.icon(
                              onPressed: _startTimer,
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text('Start Session'),
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.accentColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            )
                          else
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.icon(
                                        onPressed: _completeTimedSession,
                                        icon: const Icon(Icons.check_rounded),
                                        label: const Text('Finish & Save'),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: palette.accentColor,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    OutlinedButton.icon(
                                      onPressed: _togglePause,
                                      icon: Icon(
                                        _paused
                                            ? Icons.play_arrow_rounded
                                            : Icons.pause_rounded,
                                        size: 18,
                                      ),
                                      label: Text(_paused ? 'Resume' : 'Pause'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: _stopTimer,
                                  child: const Text(
                                    'Stop & Discard',
                                    style: TextStyle(color: Color(0xFFD9385A)),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum WellnessHistoryCategory { all, meals, water, exercise }

/// Wellness History screen showing logged meals, water intake entries, and
/// completed exercise sessions with date & category filtering.
class WellnessHistoryScreen extends StatefulWidget {
  const WellnessHistoryScreen({super.key});

  @override
  State<WellnessHistoryScreen> createState() => _WellnessHistoryScreenState();
}

class _WellnessHistoryScreenState extends State<WellnessHistoryScreen> {
  WellnessHistoryCategory _category = WellnessHistoryCategory.all;
  int? _dateDaysFilter;

  bool _matchesDate(DateTime dt) {
    if (_dateDaysFilter == null) return true;
    return DateTime.now().difference(dt).inDays <= _dateDaysFilter!;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);
    final store = LocalHealthTrackingStore.instance;

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          l10n.wellnessHistoryTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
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
            animation: store,
            builder: (context, _) {
              final meals = (_category == WellnessHistoryCategory.all ||
                      _category == WellnessHistoryCategory.meals)
                  ? store.mealEntries
                      .where((m) => _matchesDate(m.mealTime))
                      .toList()
                  : const <MealEntry>[];
              final water = (_category == WellnessHistoryCategory.all ||
                      _category == WellnessHistoryCategory.water)
                  ? store.waterEntries
                      .where((w) => _matchesDate(w.recordedAt))
                      .toList()
                  : const <WaterIntakeEntry>[];
              final exercises = (_category == WellnessHistoryCategory.all ||
                      _category == WellnessHistoryCategory.exercise)
                  ? store.exerciseSessions
                      .where((e) => _matchesDate(e.completedAt))
                      .toList()
                  : const <ExerciseSessionEntry>[];

              final isEmpty = meals.isEmpty && water.isEmpty && exercises.isEmpty;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final cat in WellnessHistoryCategory.values)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(switch (cat) {
                                      WellnessHistoryCategory.all => 'All',
                                      WellnessHistoryCategory.meals => 'Meals',
                                      WellnessHistoryCategory.water => 'Water',
                                      WellnessHistoryCategory.exercise =>
                                        'Exercise',
                                    }),
                                    selected: _category == cat,
                                    onSelected: (_) =>
                                        setState(() => _category = cat),
                                    selectedColor: palette.accentColor
                                        .withValues(alpha: 0.18),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final d in [
                                (days: null, label: 'All Dates'),
                                (days: 0, label: 'Today'),
                                (days: 7, label: 'Last 7 Days'),
                              ])
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(d.label),
                                    selected: _dateDaysFilter == d.days,
                                    onSelected: (_) =>
                                        setState(() => _dateDaysFilter = d.days),
                                    selectedColor: palette.accentColor
                                        .withValues(alpha: 0.18),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (isEmpty)
                          MomGlassCard(
                            palette: palette,
                            borderRadius: 22,
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'No wellness history entries match this filter yet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: palette.subtitleColor,
                              ),
                            ),
                          )
                        else ...[
                          for (final meal in meals)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: MomGlassCard(
                                palette: palette,
                                borderRadius: 18,
                                padding: const EdgeInsets.all(14),
                                child: Text(
                                  'Meal (${mealSlotLabel(meal.slot, l10n.isTamil)}): ${meal.title} · ${formatRecordDate(meal.mealTime)}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.titleColor,
                                  ),
                                ),
                              ),
                            ),
                          for (final w in water)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: MomGlassCard(
                                palette: palette,
                                borderRadius: 18,
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Water: +${w.glasses} ${w.glasses == 1 ? 'glass' : 'glasses'} · ${formatEntryTime(w.recordedAt)}',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: palette.titleColor,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          store.removeWaterEntry(w.id),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                        color: Color(0xFFD9385A),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          for (final ex in exercises)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: MomGlassCard(
                                palette: palette,
                                borderRadius: 18,
                                padding: const EdgeInsets.all(14),
                                child: Text(
                                  'Exercise: ${ex.activityName} (${ex.durationMinutes} min) · ${formatRecordDate(ex.completedAt)}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.titleColor,
                                  ),
                                ),
                              ),
                            ),
                        ],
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
