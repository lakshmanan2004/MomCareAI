import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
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
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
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
                                    color: palette.trackColor
                                        .withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.calendar_today_rounded,
                                        size: 18,
                                        color: palette.accentColor,
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        _formatDate(_selectedDate),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: palette.titleColor,
                                        ),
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
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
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
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: Text(
                                    _editingEntryId != null
                                        ? 'Update Mood'
                                        : 'Save Mood',
                                    style: const TextStyle(
                                      color: Colors.white,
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
                        MomGlassCard(
                          palette: palette,
                          padding: const EdgeInsets.all(16),
                          child: weeklyEntries.isEmpty
                              ? Text(
                                  'No mood check-ins recorded this week yet.',
                                  style: TextStyle(color: palette.subtitleColor),
                                )
                              : Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: weeklyEntries
                                      .map(
                                        (e) => Chip(
                                          label: Text('${e.emoji} ${e.label}'),
                                          backgroundColor: palette.badgeFill,
                                          labelStyle: TextStyle(
                                            color: palette.titleColor,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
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
                                return Material(
                                  type: MaterialType.transparency,
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Text(
                                      entry.emoji,
                                      style: const TextStyle(fontSize: 26),
                                    ),
                                    title: Text(
                                      '${entry.label} · ${_formatDate(entry.recordedAt)}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    subtitle: entry.notes.isNotEmpty
                                        ? Text(
                                            entry.notes,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: palette.subtitleColor,
                                            ),
                                          )
                                        : null,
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
