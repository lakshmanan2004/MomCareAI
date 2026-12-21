import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/network/ai_chat_api_client.dart';
import '../../../core/widgets/ios_cupertino_date_picker.dart';
import '../../../core/widgets/mom_ai_response_view.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'health_tracking_store.dart';

class _MoodChoice {
  const _MoodChoice(this.id, this.emoji, this.enLabel, this.taLabel);

  final String id;
  final String emoji;
  final String enLabel;
  final String taLabel;
}

/// Complete daily Mood Tracker with 8 moods, optional journal notes,
/// date picker, mood history (edit/delete), and weekly mood overview.
class MoodTrackerScreen extends StatefulWidget {
  const MoodTrackerScreen({
    super.key,
    this.store,
  });

  final LocalHealthTrackingStore? store;

  @override
  State<MoodTrackerScreen> createState() => _MoodTrackerScreenState();
}

class _MoodTrackerScreenState extends State<MoodTrackerScreen> {
  static const List<_MoodChoice> _moods = [
    _MoodChoice('happy', '😊', 'Happy', 'மகிழ்ச்சி'),
    _MoodChoice('calm', '😌', 'Calm', 'அமைதி'),
    _MoodChoice('loved', '🥰', 'Loved', 'அன்பு'),
    _MoodChoice('neutral', '😐', 'Neutral', 'சாதாரணம்'),
    _MoodChoice('anxious', '😟', 'Anxious', 'பதற்றம்'),
    _MoodChoice('sad', '😢', 'Sad', 'சோகம்'),
    _MoodChoice('stressed', '😣', 'Stressed', 'அழுத்தம்'),
    _MoodChoice('tired', '😴', 'Tired', 'சோர்வு'),
  ];

  final _notesController = TextEditingController();
  String? _selectedMoodId;
  DateTime _selectedDate = DateTime.now();
  String? _editingEntryId;

  LocalHealthTrackingStore get _store =>
      widget.store ?? LocalHealthTrackingStore.instance;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _pickDate() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final picked = await showIosCupertinoDatePicker(
      context: context,
      initialDate: _selectedDate,
      minimumDate: DateTime(2020),
      maximumDate: DateTime.now(),
      surfaceColor: palette.scaffoldBackground,
      accentColor: palette.accentColor,
      textSecondaryColor: palette.subtitleColor,
      borderColor: palette.trackColor,
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  void _saveMood(bool isTamil) {
    if (_selectedMoodId == null) return;
    final choice = _moods.firstWhere((m) => m.id == _selectedMoodId);
    final label = isTamil ? choice.taLabel : choice.enLabel;

    final entry = MoodJournalEntry(
      id: _editingEntryId ?? 'mood_${DateTime.now().microsecondsSinceEpoch}',
      moodId: choice.id,
      emoji: choice.emoji,
      label: label,
      recordedAt: _selectedDate,
      notes: _notesController.text.trim(),
    );

    if (_editingEntryId != null) {
      _store.updateMoodEntry(entry);
    } else {
      _store.addMoodEntry(entry);
    }

    setState(() {
      _editingEntryId = null;
      _selectedMoodId = null;
      _notesController.clear();
      _selectedDate = DateTime.now();
    });
  }

  void _startEdit(MoodJournalEntry entry) {
    setState(() {
      _editingEntryId = entry.id;
      _selectedMoodId = entry.moodId;
      _selectedDate = entry.recordedAt;
      _notesController.text = entry.notes;
    });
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
          l10n.moodTrackerTitle,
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
            animation: _store,
            builder: (context, _) {
              final entries = _store.moodEntries;
              final weekAgo = DateTime.now().subtract(const Duration(days: 7));
              final weeklyEntries = entries
                  .where((e) => !e.recordedAt.isBefore(weekAgo))
                  .toList();

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MomGlassCard(
                          palette: palette,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.howFeelingToday,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: _moods.map((mood) {
                                  final selected = _selectedMoodId == mood.id;
                                  final label = l10n.isTamil
                                      ? mood.taLabel
                                      : mood.enLabel;
                                  return ChoiceChip(
                                    label: Text('${mood.emoji} $label'),
                                    selected: selected,
                                    onSelected: (_) => setState(
                                      () => _selectedMoodId = mood.id,
                                    ),
                                    selectedColor: palette.accentColor,
                                    backgroundColor: palette.badgeFill,
                                    side: BorderSide(
                                      color: selected
                                          ? palette.accentColor
                                          : palette.accentColor
                                              .withValues(alpha: 0.18),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    labelStyle: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: selected
                                          ? Colors.white
                                          : palette.titleColor,
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 16),
                              InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _pickDate,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.white.withValues(alpha: 0.06)
                                        : Colors.white.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: palette.accentColor
                                          .withValues(alpha: 0.22),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.calendar_today_rounded,
                                        size: 17,
                                        color: palette.accentColor,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          _formatDate(_selectedDate),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: palette.titleColor,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 20,
                                        color: palette.accentColor,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _notesController,
                                minLines: 2,
                                maxLines: 4,
                                style: TextStyle(color: palette.titleColor),
                                decoration: InputDecoration(
                                  hintText: 'Optional journal note...',
                                  hintStyle: TextStyle(
                                    color: palette.subtitleColor,
                                  ),
                                  filled: true,
                                  fillColor: Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.white.withValues(alpha: 0.06)
                                      : Colors.white.withValues(alpha: 0.72),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: BorderSide(
                                      color: palette.accentColor
                                          .withValues(alpha: 0.22),
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: BorderSide(
                                      color: palette.accentColor
                                          .withValues(alpha: 0.22),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: BorderSide(
                                      color: palette.accentColor,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              SizedBox(
                                width: double.infinity,
                                height: 46,
                                child: FilledButton(
                                  onPressed: _selectedMoodId == null
                                      ? null
                                      : () => _saveMood(l10n.isTamil),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: palette.accentColor,
                                    foregroundColor: Colors.white,
                                    disabledBackgroundColor: palette.accentColor
                                        .withValues(alpha: 0.14),
                                    disabledForegroundColor:
                                        palette.subtitleColor,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: Text(
                                    _editingEntryId != null
                                        ? 'Update Mood'
                                        : 'Save Mood',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          l10n.weeklyMoodOverview,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: MomGlassCard(
                            palette: palette,
                            padding: const EdgeInsets.all(16),
                            child: weeklyEntries.isEmpty
                                ? Text(
                                    'No mood check-ins recorded this week yet.',
                                    style:
                                        TextStyle(color: palette.subtitleColor),
                                  )
                                : Builder(
                                    builder: (context) {
                                      final counts = <String, int>{};
                                      final meta = <String, MoodJournalEntry>{};
                                      for (final e in weeklyEntries) {
                                        counts[e.moodId] =
                                            (counts[e.moodId] ?? 0) + 1;
                                        meta.putIfAbsent(e.moodId, () => e);
                                      }
                                      final sorted = counts.entries.toList()
                                        ..sort(
                                          (a, b) => b.value.compareTo(a.value),
                                        );
                                      final total = weeklyEntries.length;
                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            l10n.isTamil
                                                ? 'இந்த வாரம் $total பதிவுகள்'
                                                : '$total check-in${total == 1 ? '' : 's'} this week',
                                            style: TextStyle(
                                              fontSize: 12.2,
                                              fontWeight: FontWeight.w600,
                                              color: palette.subtitleColor,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            children: sorted.map((item) {
                                              final e = meta[item.key]!;
                                              return Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 7,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: palette.badgeFill,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    999,
                                                  ),
                                                  border: Border.all(
                                                    color: palette.accentColor
                                                        .withValues(
                                                      alpha: 0.16,
                                                    ),
                                                  ),
                                                ),
                                                child: Text(
                                                  '${e.emoji} ${e.label} · ${item.value}',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    color: palette.titleColor,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _AiWellnessCheckinCard(
                          palette: palette,
                          store: _store,
                        ),
                        const SizedBox(height: 22),
                        Text(
                          l10n.moodHistoryLabel,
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
                            padding: const EdgeInsets.all(18),
                            child: Text(
                              'Your mood journal entries will appear here.',
                              style: TextStyle(color: palette.subtitleColor),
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
                              children: entries.map((entry) {
                                final timeStr =
                                    TimeOfDay.fromDateTime(entry.recordedAt)
                                        .format(context);
                                return Material(
                                  type: MaterialType.transparency,
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Text(
                                      entry.emoji,
                                      style: const TextStyle(fontSize: 26),
                                    ),
                                    title: Text(
                                      entry.label,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${_formatDate(entry.recordedAt)} · $timeStr',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: palette.subtitleColor,
                                          ),
                                        ),
                                        if (entry.notes.isNotEmpty) ...[
                                          const SizedBox(height: 2),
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
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                            color: palette.subtitleColor,
                                          ),
                                          onPressed: () => _startEdit(entry),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: Color(0xFFD9385A),
                                          ),
                                          onPressed: () =>
                                              _store.deleteMoodEntry(entry.id),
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
}

class _AiWellnessCheckinCard extends StatefulWidget {
  const _AiWellnessCheckinCard({
    required this.palette,
    required this.store,
  });

  final MomDashboardPalette palette;
  final LocalHealthTrackingStore store;

  @override
  State<_AiWellnessCheckinCard> createState() => _AiWellnessCheckinCardState();
}

class _AiWellnessCheckinCardState extends State<_AiWellnessCheckinCard> {
  bool _loading = false;
  String? _summary;
  String? _disclaimer;
  String? _error;

  Future<void> _generate() async {
    final isTamil = AppLocalizations.of(context).isTamil;
    final now = DateTime.now();
    final cutoff =
        DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
    final moods = widget.store.moodEntries
        .where((m) => !m.recordedAt.isBefore(cutoff))
        .map((m) => m.label)
        .toList();
    final exerciseCount = widget.store.exerciseSessions
        .where((e) => !e.completedAt.isBefore(cutoff))
        .length;
    final waterByDay = <String, num>{};
    for (final w in widget.store.waterEntries) {
      if (w.recordedAt.isBefore(cutoff)) continue;
      final key = '${w.recordedAt.year}-${w.recordedAt.month}-${w.recordedAt.day}';
      waterByDay[key] = (waterByDay[key] ?? 0) + w.glasses;
    }
    final avgWater = waterByDay.isEmpty
        ? 0.0
        : waterByDay.values.fold<num>(0, (a, b) => a + b) / waterByDay.length;

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await AiChatApiClient().generateWellnessCheckin(
        language: isTamil ? 'ta' : 'en',
        recentMoods: moods,
        exerciseSessionsCount: exerciseCount,
        avgWaterGlasses: avgWater,
        waterTargetGlasses: widget.store.waterTargetGlasses,
      );
      if (!mounted) return;
      setState(() {
        _summary = res['summary'] as String? ?? '';
        _disclaimer = res['disclaimer'] as String?;
      });
    } on AiChatApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = isTamil
            ? 'நலச் சுருக்கத்தை உருவாக்க முடியவில்லை.'
            : 'Unable to generate wellness check-in right now.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final isTamil = AppLocalizations.of(context).isTamil;
    return MomGlassCard(
      palette: palette,
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: palette.accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isTamil ? 'AI வாராந்திர நலப் பார்வை' : 'AI Weekly Check-in',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _loading ? null : _generate,
                icon: _loading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 16),
                label: Text(isTamil ? 'பார்' : 'Check-in'),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFFD9385A)),
            ),
          ],
          if (_summary != null && _summary!.isNotEmpty) ...[
            const SizedBox(height: 12),
            MomAiResponseView(
              content: _summary!,
              disclaimer: _disclaimer,
              textColor: palette.titleColor,
              subtitleColor: palette.subtitleColor,
              accentColor: palette.accentColor,
              baseFontSize: 13.5,
            ),
          ],
        ],
      ),
    );
  }
}
