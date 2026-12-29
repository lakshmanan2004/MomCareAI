import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../../../core/widgets/ios_cupertino_date_picker.dart';
import '../../../core/widgets/ios_segmented_control.dart';
import '../../authentication/auth_controller.dart';
import '../../dad/home/dad_dashboard_palette.dart';
import '../../dad/home/widgets/dad_themed_background.dart';
import '../family/connected_family_view.dart';
import '../health/appointments_screen.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/widgets/mom_filter_dropdown.dart';
import '../home/widgets/mom_themed_background.dart';

enum ActivityPage { tasks, inbox, settings }

/// Unified lightweight theme tokens so Notifications, Tasks, and Settings
/// automatically match the active Mom (pink) or Dad (blue) portal palette.
class _PortalStyle {
  const _PortalStyle({
    required this.scaffoldBackground,
    required this.backgroundGradient,
    required this.cardFill,
    required this.cardBorder,
    required this.titleColor,
    required this.subtitleColor,
    required this.accentColor,
    required this.badgeFill,
  });

  final Color scaffoldBackground;
  final List<Color> backgroundGradient;
  final Color cardFill;
  final Color cardBorder;
  final Color titleColor;
  final Color subtitleColor;
  final Color accentColor;
  final Color badgeFill;

  static _PortalStyle resolve(BuildContext context, bool isDad) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDad) {
      final p = DadDashboardPalette.fromBrightness(isDark);
      return _PortalStyle(
        scaffoldBackground: p.scaffoldBackground,
        backgroundGradient: p.backgroundGradient,
        cardFill: isDark
            ? Colors.white.withValues(alpha: 0.09)
            : Colors.white.withValues(alpha: 0.86),
        cardBorder: p.accentColor.withValues(alpha: isDark ? 0.24 : 0.16),
        titleColor: p.titleColor,
        subtitleColor: p.subtitleColor,
        accentColor: p.accentColor,
        badgeFill: p.badgeFill,
      );
    }
    final p = MomDashboardPalette.fromBrightness(isDark);
    return _PortalStyle(
      scaffoldBackground: p.scaffoldBackground,
      backgroundGradient: p.backgroundGradient,
      cardFill: isDark
          ? Colors.white.withValues(alpha: 0.08)
          : Colors.white.withValues(alpha: 0.86),
      cardBorder: p.accentColor.withValues(alpha: isDark ? 0.24 : 0.16),
      titleColor: p.titleColor,
      subtitleColor: p.subtitleColor,
      accentColor: p.accentColor,
      badgeFill: p.badgeFill,
    );
  }
}

class FamilyActivityScreen extends StatefulWidget {
  const FamilyActivityScreen({super.key, required this.page});
  final ActivityPage page;
  @override
  State<FamilyActivityScreen> createState() => _FamilyActivityScreenState();
}

class _FamilyActivityScreenState extends State<FamilyActivityScreen>
    with WidgetsBindingObserver {
  final store = FamilyContextStore.shared;
  final account = AuthController.instance.currentUser;
  final api = AuthenticatedApiClient();
  final draft = TextEditingController();
  final notesDraft = TextEditingController();
  String? editing;
  String _draftTaskType = 'once'; // 'once' | 'daily'
  String? _draftDueDate; // YYYY-MM-DD for 'once' tasks
  int _taskFilter = 0; // 0 = All, 1 = Pending, 2 = Completed

  static const _taskSuggestionPresetsEn = <({String text, bool isDaily})>[
    (text: 'Buy groceries', isDaily: false),
    (text: 'Buy prescribed medicines', isDaily: false),
    (text: 'Book a doctor appointment', isDaily: false),
    (text: 'Collect medical reports', isDaily: false),
    (text: 'Prepare the hospital bag', isDaily: false),
    (text: 'Give evening vitamins', isDaily: true),
    (text: 'Check water intake', isDaily: true),
    (text: 'Evening walk together', isDaily: true),
    (text: 'Help with household activities', isDaily: true),
  ];

  static const _taskSuggestionPresetsTa = <({String text, bool isDaily})>[
    (text: 'மளிகை பொருட்கள் வாங்க', isDaily: false),
    (text: 'பரிந்துரைத்த மருந்துகள் வாங்க', isDaily: false),
    (text: 'மருத்துவர் சந்திப்பு முன்பதிவு', isDaily: false),
    (text: 'மருத்துவ அறிக்கைகள் வாங்க', isDaily: false),
    (text: 'மருத்துவமனை பை தயார் செய்ய', isDaily: false),
    (text: 'மாலை வைட்டமின்கள் கொடுக்க', isDaily: true),
    (text: 'தண்ணீர் குடித்ததைப் பார்க்க', isDaily: true),
    (text: 'மாலையில் ஒன்றாக நடைபயிற்சி', isDaily: true),
    (text: 'வீட்டு வேலைகளில் உதவ', isDaily: true),
  ];
  bool saving = false;
  bool get active =>
      mounted &&
      account != null &&
      AuthController.instance.currentUser == account;
  String tr(String english, String tamil) =>
      AppLocalizations.of(context).isTamil ? tamil : english;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (active) _refresh();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    draft.dispose();
    notesDraft.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && active) _refresh();
  }

  Future<void> _refresh() => store.loadAll(forceRefresh: true);

  Future<bool> _save(Future<dynamic> Function() action) async {
    if (saving || !active) return false;
    if (store.userProfile?.uid != account?.uid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Still loading your profile. Please wait a second and try again.',
              'உங்கள் சுயவிவரம் ஏற்றப்படுகிறது. சற்று காத்திருந்து மீண்டும் முயலவும்.',
            ),
          ),
        ),
      );
      return false;
    }
    setState(() => saving = true);
    try {
      await action();
      if (active) await _refresh();
      return active;
    } on BackendApiException catch (e) {
      if (mounted && active) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.message.trim().isNotEmpty
                  ? e.message
                  : tr(
                      'Couldn’t save. Please try again.',
                      'சேமிக்க முடியவில்லை. மீண்டும் முயலவும்.',
                    ),
            ),
          ),
        );
      }
      return false;
    } catch (_) {
      if (mounted && active) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'Couldn’t save. Please try again.',
                'சேமிக்க முடியவில்லை. மீண்டும் முயலவும்.',
              ),
            ),
          ),
        );
      }
      return false;
    } finally {
      if (active) setState(() => saving = false);
    }
  }

  String _toDayKey(DateTime d) {
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = _draftDueDate != null
        ? (DateTime.tryParse(_draftDueDate!) ?? today)
        : today;
    final safeInitial = initial.isBefore(today) ? today : initial;
    final isDad = (store.userProfile?.role ?? account?.role) == 'dad';
    final style = _PortalStyle.resolve(context, isDad);
    final picked = await showIosCupertinoDatePicker(
      context: context,
      initialDate: safeInitial,
      minimumDate: today,
      maximumDate: today.add(const Duration(days: 365)),
      accentColor: style.accentColor,
      textSecondaryColor: style.subtitleColor,
      borderColor: style.cardBorder,
    );
    if (!mounted || picked == null) return;
    setState(() => _draftDueDate = _toDayKey(picked));
  }

  String _tomorrowKey() {
    final now = DateTime.now();
    return _toDayKey(DateTime(now.year, now.month, now.day + 1));
  }

  String _formatDueLabel(String dueKey) {
    final today = FamilyContextStore.todayKey();
    if (dueKey == today) return tr('Today', 'இன்று');
    if (dueKey == _tomorrowKey()) return tr('Tomorrow', 'நாளை');
    final parsed = DateTime.tryParse(dueKey);
    if (parsed == null) return dueKey;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final m = months[(parsed.month - 1).clamp(0, 11)];
    if (dueKey.compareTo(today) < 0) {
      return tr('Overdue · ${parsed.day} $m', 'தாமதம் · ${parsed.day} $m');
    }
    return tr('Due ${parsed.day} $m', '${parsed.day} $m');
  }

  String _taskGroupKey(Map<String, dynamic> task) {
    if (FamilyContextStore.isTaskDaily(task)) return 'every_day';
    final today = FamilyContextStore.todayKey();
    final dueRaw = task['due_date'];
    if (dueRaw is String && dueRaw.trim().isNotEmpty) {
      final due = dueRaw.trim();
      if (due == today) return 'today';
      if (due.compareTo(today) > 0) return 'upcoming';
      return 'earlier';
    }
    final tsRaw = FamilyContextStore.isTaskCompletedForDay(task)
        ? (task['completed_at'] ?? task['updated_at'] ?? task['created_at'])
        : task['created_at'];
    if (tsRaw is String && tsRaw.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(tsRaw.trim())?.toLocal();
      if (parsed != null) {
        final dayKey = _toDayKey(parsed);
        if (dayKey.compareTo(today) < 0) return 'earlier';
      }
    }
    return 'today';
  }

  String _taskGroupLabel(String key) => switch (key) {
        'every_day' => tr('Every day', 'தினமும்'),
        'upcoming' => tr('Upcoming', 'வரவிருப்பவை'),
        'earlier' => tr('Earlier', 'முந்தையவை'),
        _ => tr('Today', 'இன்று'),
      };

  List<({String? header, Map<String, dynamic> task})> _orderedTaskEntries(
    List<Map<String, dynamic>> tasks,
  ) {
    const order = ['today', 'every_day', 'upcoming', 'earlier'];
    final buckets = <String, List<Map<String, dynamic>>>{};
    for (final task in tasks) {
      final k = _taskGroupKey(task);
      buckets.putIfAbsent(k, () => <Map<String, dynamic>>[]).add(task);
    }
    final showHeaders = buckets.length > 1;
    final entries = <({String? header, Map<String, dynamic> task})>[];
    for (final k in order) {
      final group = buckets[k];
      if (group == null || group.isEmpty) continue;
      for (var i = 0; i < group.length; i++) {
        entries.add((
          header: (showHeaders && i == 0) ? _taskGroupLabel(k) : null,
          task: group[i],
        ));
      }
    }
    return entries;
  }

  String? _formatDisplayDate(dynamic raw, {required bool isCalendarDate}) {
    if (raw is! String || raw.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return null;
    final d = isCalendarDate ? parsed : parsed.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final m = months[(d.month - 1).clamp(0, 11)];
    return '${d.day} $m ${d.year}';
  }

  Future<void> _showTaskDetails(
    Map<String, dynamic> task, {
    required bool dad,
    required _PortalStyle style,
  }) async {
    final isDaily = FamilyContextStore.isTaskDaily(task);
    final isCancelled = FamilyContextStore.isTaskCancelled(task);
    final isDone = FamilyContextStore.isTaskCompletedForDay(task);
    final assignedText =
        _formatDisplayDate(
          task['assigned_at'] ?? task['created_at'],
          isCalendarDate: false,
        ) ??
        tr('Unavailable', 'கிடைக்கவில்லை');
    final dueText = isDaily
        ? tr('Every day', 'தினமும்')
        : (_formatDisplayDate(task['due_date'], isCalendarDate: true) ??
              tr('No due date', 'கடைசி தேதி இல்லை'));
    final finishedText = isCancelled
        ? tr('Cancelled', 'ரத்து செய்யப்பட்டது')
        : isDone
        ? (_formatDisplayDate(task['completed_at'], isCalendarDate: false) ??
              tr('Unavailable', 'கிடைக்கவில்லை'))
        : tr('Not completed yet', 'இன்னும் முடியவில்லை');
    final statusLabel = isCancelled
        ? tr('Cancelled', 'ரத்து செய்யப்பட்டது')
        : isDone
        ? (isDaily
              ? tr('Done today', 'இன்று முடிந்தது')
              : tr('Completed', 'முடிந்தது'))
        : tr('Pending', 'நிலுவையில்');
    final notesRaw = task['notes'];
    final hasNotes = notesRaw is String && notesRaw.trim().isNotEmpty;

    Widget row(IconData icon, String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: style.accentColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: style.subtitleColor),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: style.titleColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: _portalCard(
          style: style,
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                task['title'] as String? ?? '',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: style.titleColor,
                ),
              ),
              if (hasNotes) ...[
                const SizedBox(height: 6),
                Text(
                  notesRaw.trim(),
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: style.subtitleColor,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              row(Icons.info_outline_rounded, tr('Status', 'நிலை'), statusLabel),
              row(
                Icons.schedule_send_rounded,
                tr('Assigned date', 'ஒதுக்கப்பட்ட தேதி'),
                assignedText,
              ),
              row(
                Icons.event_rounded,
                tr('Due date', 'கடைசி தேதி'),
                dueText,
              ),
              row(
                isCancelled
                    ? Icons.cancel_outlined
                    : isDone
                    ? Icons.task_alt_rounded
                    : Icons.hourglass_bottom_rounded,
                tr('Finished date', 'முடிந்த தேதி'),
                finishedText,
              ),
              if (!dad && !isDone && !isCancelled) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetCtx);
                          final dueRaw = task['due_date'];
                          final hasDue =
                              !isDaily &&
                              dueRaw is String &&
                              dueRaw.trim().isNotEmpty;
                          setState(() {
                            editing = task['id'] as String;
                            draft.text = task['title'] as String;
                            notesDraft.text = hasNotes ? notesRaw.trim() : '';
                            _draftTaskType = isDaily ? 'daily' : 'once';
                            _draftDueDate = hasDue ? dueRaw.trim() : null;
                          });
                          _openTaskSheet();
                        },
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: Text(tr('Edit', 'திருத்து')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(sheetCtx),
                        style: FilledButton.styleFrom(
                          backgroundColor: style.accentColor,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(tr('Close', 'மூடு')),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openTaskSheet() async {
    final activeStyle = _PortalStyle.resolve(context, false);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
          final momPalette = MomDashboardPalette.fromBrightness(isDark);
          final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;
          final suggestionPresets = AppLocalizations.of(sheetCtx).isTamil
              ? _taskSuggestionPresetsTa
              : _taskSuggestionPresetsEn;
          final currentText = draft.text.trim();
          final matched = suggestionPresets.any((s) => s.text == currentText)
              ? currentText
              : '';
          final todayKey = FamilyContextStore.todayKey();
          final tomorrowKey = _tomorrowKey();
          final isEveryDay = _draftTaskType == 'daily';
          final isTodaySelected =
              !isEveryDay && (_draftDueDate == null || _draftDueDate == todayKey);
          final isTomorrowSelected = !isEveryDay && _draftDueDate == tomorrowKey;
          final isCustomDateSelected = !isEveryDay &&
              _draftDueDate != null &&
              _draftDueDate != todayKey &&
              _draftDueDate != tomorrowKey;

          return Padding(
            padding: EdgeInsets.fromLTRB(14, 0, 14, 16 + bottomInset),
            child: _portalCard(
              style: activeStyle,
              padding: const EdgeInsets.all(18),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          editing == null
                              ? Icons.add_task_rounded
                              : Icons.edit_outlined,
                          color: activeStyle.accentColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            editing == null
                                ? tr('Add Task', 'பணி சேர்')
                                : tr('Edit Task', 'பணியைத் திருத்து'),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: activeStyle.titleColor,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                          icon: Icon(
                            Icons.close_rounded,
                            color: activeStyle.subtitleColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: draft,
                      maxLength: 160,
                      autofocus: editing == null,
                      textInputAction: TextInputAction.next,
                      style: TextStyle(color: activeStyle.titleColor),
                      decoration: InputDecoration(
                        counterText: '',
                        labelText: tr(
                          'How can Dad help?',
                          'அப்பா எப்படி உதவலாம்?',
                        ),
                        labelStyle: TextStyle(color: activeStyle.subtitleColor),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: activeStyle.cardBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: activeStyle.cardBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: activeStyle.accentColor,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    if (editing == null) ...[
                      const SizedBox(height: 10),
                      MomFilterDropdown<String>(
                        palette: momPalette,
                        label: tr(
                          'Quick suggestions (optional)',
                          'விரைவுப் பரிந்துரைகள் (விருப்பம்)',
                        ),
                        value: matched,
                        options: [
                          MomFilterOption<String>(
                            value: '',
                            label: tr(
                              'Choose a suggestion…',
                              'ஒரு பரிந்துரையைத் தேர்வு செய்…',
                            ),
                          ),
                          for (final preset in suggestionPresets)
                            MomFilterOption<String>(
                              value: preset.text,
                              label: preset.isDaily
                                  ? '${preset.text} · ${tr('Every day', 'தினமும்')}'
                                  : preset.text,
                            ),
                        ],
                        onChanged: (value) {
                          if (saving) return;
                          final preset = suggestionPresets
                              .where((s) => s.text == value)
                              .firstOrNull;
                          setState(() {
                            draft.text = value;
                            if (preset != null) {
                              if (preset.isDaily) {
                                _draftTaskType = 'daily';
                                _draftDueDate = null;
                              } else {
                                _draftTaskType = 'once';
                                _draftDueDate = FamilyContextStore.todayKey();
                              }
                            }
                          });
                          setSheetState(() {});
                        },
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: notesDraft,
                      maxLength: 500,
                      minLines: 1,
                      maxLines: 3,
                      style: TextStyle(
                        color: activeStyle.titleColor,
                        fontSize: 13.5,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        labelText: tr(
                          'Additional notes (optional)',
                          'கூடுதல் குறிப்பு (விருப்பம்)',
                        ),
                        labelStyle: TextStyle(
                          color: activeStyle.subtitleColor,
                          fontSize: 13,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: activeStyle.cardBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: activeStyle.cardBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: activeStyle.accentColor,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tr('When?', 'எப்போது?'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: activeStyle.subtitleColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(tr('Today', 'இன்று')),
                          selected: isTodaySelected,
                          onSelected: saving
                              ? null
                              : (_) {
                                  setState(() {
                                    _draftTaskType = 'once';
                                    _draftDueDate = todayKey;
                                  });
                                  setSheetState(() {});
                                },
                          selectedColor:
                              activeStyle.accentColor.withValues(alpha: 0.22),
                          backgroundColor: activeStyle.badgeFill,
                          checkmarkColor: activeStyle.accentColor,
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: isTodaySelected
                                ? activeStyle.accentColor
                                : activeStyle.titleColor,
                          ),
                          side: BorderSide(
                            color: isTodaySelected
                                ? activeStyle.accentColor
                                : activeStyle.cardBorder,
                          ),
                        ),
                        ChoiceChip(
                          label: Text(tr('Tomorrow', 'நாளை')),
                          selected: isTomorrowSelected,
                          onSelected: saving
                              ? null
                              : (_) {
                                  setState(() {
                                    _draftTaskType = 'once';
                                    _draftDueDate = tomorrowKey;
                                  });
                                  setSheetState(() {});
                                },
                          selectedColor:
                              activeStyle.accentColor.withValues(alpha: 0.22),
                          backgroundColor: activeStyle.badgeFill,
                          checkmarkColor: activeStyle.accentColor,
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: isTomorrowSelected
                                ? activeStyle.accentColor
                                : activeStyle.titleColor,
                          ),
                          side: BorderSide(
                            color: isTomorrowSelected
                                ? activeStyle.accentColor
                                : activeStyle.cardBorder,
                          ),
                        ),
                        ChoiceChip(
                          avatar: Icon(
                            Icons.repeat_rounded,
                            size: 15,
                            color: isEveryDay
                                ? activeStyle.accentColor
                                : activeStyle.subtitleColor,
                          ),
                          label: Text(tr('Every day', 'தினமும்')),
                          selected: isEveryDay,
                          onSelected: saving
                              ? null
                              : (_) {
                                  setState(() {
                                    _draftTaskType = 'daily';
                                    _draftDueDate = null;
                                  });
                                  setSheetState(() {});
                                },
                          selectedColor:
                              activeStyle.accentColor.withValues(alpha: 0.22),
                          backgroundColor: activeStyle.badgeFill,
                          showCheckmark: false,
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: isEveryDay
                                ? activeStyle.accentColor
                                : activeStyle.titleColor,
                          ),
                          side: BorderSide(
                            color: isEveryDay
                                ? activeStyle.accentColor
                                : activeStyle.cardBorder,
                          ),
                        ),
                        ChoiceChip(
                          avatar: Icon(
                            Icons.event_rounded,
                            size: 15,
                            color: isCustomDateSelected
                                ? activeStyle.accentColor
                                : activeStyle.subtitleColor,
                          ),
                          label: Text(
                            isCustomDateSelected
                                ? _formatDueLabel(_draftDueDate!)
                                : tr('Pick date', 'தேதி தேர்வு'),
                          ),
                          selected: isCustomDateSelected,
                          onSelected: saving
                              ? null
                              : (_) async {
                                  await _pickDueDate();
                                  if (!sheetCtx.mounted) return;
                                  if (_draftDueDate != null) {
                                    setState(() => _draftTaskType = 'once');
                                  }
                                  setSheetState(() {});
                                },
                          selectedColor:
                              activeStyle.accentColor.withValues(alpha: 0.22),
                          backgroundColor: activeStyle.badgeFill,
                          showCheckmark: false,
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: isCustomDateSelected
                                ? activeStyle.accentColor
                                : activeStyle.titleColor,
                          ),
                          side: BorderSide(
                            color: isCustomDateSelected
                                ? activeStyle.accentColor
                                : activeStyle.cardBorder,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: saving
                          ? null
                          : () async {
                              setSheetState(() {});
                              final ok = await _submit();
                              if (ok && sheetCtx.mounted) {
                                Navigator.of(sheetCtx).pop();
                              } else if (sheetCtx.mounted) {
                                setSheetState(() {});
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: activeStyle.accentColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              editing == null
                                  ? tr('Assign to Dad', 'அப்பாவுக்கு ஒதுக்கு')
                                  : tr('Save changes', 'சேமி'),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<bool> _submit() async {
    final title = draft.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Please enter a task first.',
              'முதலில் ஒரு பணியை உள்ளிடவும்.',
            ),
          ),
        ),
      );
      return false;
    }
    FocusScope.of(context).unfocus();
    final dueToSend = _draftTaskType == 'daily'
        ? ''
        : (_draftDueDate ??
            (editing == null ? FamilyContextStore.todayKey() : ''));
    final notes = notesDraft.text.trim();
    final body = <String, dynamic>{
      'title': title,
      'type': _draftTaskType,
      if (notes.isNotEmpty || editing != null) 'notes': notes,
      'due_date': dueToSend,
    };
    final wasEditing = editing != null;
    final ok = await _save(
      () => editing == null
          ? api.postJson('/tasks', body: body)
          : api.patchJson('/tasks/$editing', body: body),
    );
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            wasEditing
                ? tr(
                    'Task updated successfully.',
                    'பணி வெற்றிகரமாகப் புதுப்பிக்கப்பட்டது.',
                  )
                : tr(
                    'Task assigned successfully.',
                    'பணி வெற்றிகரமாக ஒதுக்கப்பட்டது.',
                  ),
          ),
        ),
      );
      setState(() {
        draft.clear();
        notesDraft.clear();
        editing = null;
        _draftTaskType = 'once';
        _draftDueDate = null;
      });
    }
    return ok;
  }

  Future<bool> _confirm(String title) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Keep', 'வேண்டாம்')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Remove', 'நீக்கு')),
            ),
          ],
        ),
      ) ??
      false;

  Future<bool> _mark(List<String> ids, String state) => _save(
    () => api.patchJson('/notifications', body: {'ids': ids, 'state': state}),
  );

  Future<void> _open(Map<String, dynamic> item) async {
    if (item['read'] != true && !await _mark([item['id'] as String], 'read')) {
      return;
    }
    if (!mounted || !active) return;
    final Widget page = switch (item['kind']) {
      'appointment' => AppointmentDetailsScreen(
        appointmentId: item['target'] as String,
      ),
      'invitation' => const ConnectedFamilyView(dad: true),
      _ => const FamilyActivityScreen(page: ActivityPage.tasks),
    };
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
    if (active) await _refresh();
  }

  IconData _notificationIcon(dynamic kind) => switch (kind) {
        'appointment' => Icons.calendar_today_rounded,
        'invitation' => Icons.family_restroom_rounded,
        'completed' => Icons.task_alt_rounded,
        'reopened' => Icons.replay_rounded,
        'cancelled' => Icons.cancel_outlined,
        _ => Icons.assignment_outlined,
      };

  Widget _portalCard({
    required _PortalStyle style,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(14),
    bool highlighted = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.74);
    final bottomColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.42);
    final borderColor = highlighted
        ? style.accentColor.withValues(alpha: isDark ? 0.42 : 0.34)
        : (isDark
            ? Colors.white.withValues(alpha: 0.22)
            : Colors.white.withValues(alpha: 0.92));

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.36)
                : style.accentColor.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [topColor, bottomColor],
              ),
              border: Border.all(
                color: borderColor,
                width: highlighted ? 1.35 : 1.2,
              ),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasks = widget.page == ActivityPage.tasks;
    final settings = widget.page == ActivityPage.settings;
    final isDad = (store.userProfile?.role ?? account?.role) == 'dad';
    final style = _PortalStyle.resolve(context, isDad);

    return Scaffold(
      backgroundColor: style.scaffoldBackground,
      extendBodyBehindAppBar: true,
      floatingActionButton: tasks && !isDad
          ? AnimatedBuilder(
              animation: store,
              builder: (context, _) {
                if (store.family?.dadUid == null || !active) {
                  return const SizedBox.shrink();
                }
                return FloatingActionButton.extended(
                  onPressed: saving
                      ? null
                      : () {
                          setState(() {
                            editing = null;
                            draft.clear();
                            notesDraft.clear();
                            _draftTaskType = 'once';
                            _draftDueDate = null;
                          });
                          _openTaskSheet();
                        },
                  backgroundColor: style.accentColor,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(
                    tr('Add Task', 'பணி சேர்'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                );
              },
            )
          : null,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.black.withValues(alpha: 0.28)
                    : Colors.white.withValues(alpha: 0.26),
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(
                      alpha: Theme.of(context).brightness == Brightness.dark
                          ? 0.14
                          : 0.55,
                    ),
                    width: 0.8,
                  ),
                ),
              ),
            ),
          ),
        ),
        iconTheme: IconThemeData(color: style.titleColor),
        title: Text(
          tasks
              ? (isDad
                    ? tr('My Family Tasks', 'என் குடும்பப் பணிகள்')
                    : tr('Family Tasks', 'குடும்பப் பணிகள்'))
              : settings
              ? tr('Notification settings', 'அறிவிப்பு அமைப்புகள்')
              : tr('Notifications', 'அறிவிப்புகள்'),
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: style.titleColor,
          ),
        ),
        actions: [
          if (!tasks && !settings)
            IconButton(
              icon: Icon(Icons.tune_rounded, color: style.accentColor),
              tooltip: tr('Settings', 'அமைப்புகள்'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const FamilyActivityScreen(page: ActivityPage.settings),
                ),
              ),
            ),
          IconButton(
            onPressed: saving ? null : _refresh,
            icon: Icon(Icons.refresh_rounded, color: style.titleColor),
            tooltip: tr('Refresh', 'புதுப்பி'),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final bodyContent = SafeArea(
            child: AnimatedBuilder(
              animation: store,
              builder: (context, _) {
                if (!active) return const SizedBox.shrink();
                if (store.isLoading) {
                  return Center(
                    child: CircularProgressIndicator(color: style.accentColor),
                  );
                }
              if (store.errorMessage != null ||
                  store.userProfile?.uid != account?.uid) {
                return Center(
                  child: _portalCard(
                    style: style,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    child: TextButton.icon(
                      onPressed: _refresh,
                      icon: Icon(Icons.refresh_rounded, color: style.accentColor),
                      label: Text(
                        tr(
                          'Couldn’t load. Tap to retry.',
                          'ஏற்ற முடியவில்லை. மீண்டும் முயலவும்.',
                        ),
                        style: TextStyle(
                          color: style.titleColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                );
              }
              final dad = store.userProfile?.role == 'dad';
              final activeStyle = _PortalStyle.resolve(context, dad);
              final prefs = store.notificationPreferences;
              final items = store.notifications;
              final unreadCount =
                  items.where((n) => n['read'] != true).length;

              return AbsorbPointer(
                absorbing: saving,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 96),
                  children: [
                    if (saving) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          color: activeStyle.accentColor,
                          backgroundColor: activeStyle.badgeFill,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (settings) ...[
                      _portalCard(
                        style: activeStyle,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Column(
                          children: [
                            for (final key in [
                              'family',
                              if (!dad) 'appointments',
                            ])
                              SwitchListTile(
                                activeThumbColor: activeStyle.accentColor,
                                title: Text(
                                  key == 'family'
                                      ? tr(
                                          'Family activity',
                                          'குடும்ப நிகழ்வுகள்',
                                        )
                                      : tr(
                                          'Appointment reminders',
                                          'சந்திப்பு நினைவூட்டல்கள்',
                                        ),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: activeStyle.titleColor,
                                  ),
                                ),
                                subtitle: Text(
                                  key == 'family'
                                      ? tr(
                                          'Tasks and family updates',
                                          'பணிகள் மற்றும் குடும்ப தகவல்கள்',
                                        )
                                      : tr(
                                          'Upcoming visit alerts',
                                          'வரவிருக்கும் சந்திப்பு எச்சரிக்கைகள்',
                                        ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: activeStyle.subtitleColor,
                                  ),
                                ),
                                value: prefs[key] != false,
                                onChanged: (v) => _save(
                                  () => api.patchJson(
                                    '/notifications/preferences',
                                    body: {
                                      'family': prefs['family'] != false,
                                      'appointments':
                                          prefs['appointments'] != false,
                                      key: v,
                                    },
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ] else if (tasks) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          dad
                              ? tr(
                                  'Be there for her, one little step at a time.',
                                  'ஒவ்வொரு சிறிய அடியிலும் அவருடன் இருங்கள்.',
                                )
                              : tr(
                                  'Little things we do together.',
                                  'நாம் சேர்ந்து செய்யும் சின்ன சின்ன உதவிகள்.',
                                ),
                          style: TextStyle(
                            fontSize: 13.5,
                            color: activeStyle.subtitleColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (store.family?.dadUid == null)
                        _portalCard(
                          style: activeStyle,
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: activeStyle.badgeFill,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(
                                      Icons.family_restroom_rounded,
                                      color: activeStyle.accentColor,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      tr(
                                        'Connect with your partner to start sharing responsibilities.',
                                        'பொறுப்புகளைப் பகிர உங்கள் துணையுடன் இணையுங்கள்.',
                                      ),
                                      style: TextStyle(
                                        color: activeStyle.subtitleColor,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (!dad) ...[
                                const SizedBox(height: 14),
                                FilledButton.icon(
                                  onPressed: () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            const ConnectedFamilyView(
                                              dad: false,
                                            ),
                                      ),
                                    );
                                    if (active) await _refresh();
                                  },
                                  icon: const Icon(
                                    Icons.person_add_alt_1_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    tr('Connect partner', 'துணையை இணை'),
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: activeStyle.accentColor,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        )
                      else ...[
                        if (store.activeTasks.isNotEmpty) ...[
                          Builder(
                            builder: (_) {
                              final allActive = store.activeTasks;
                              final totalCount = allActive.length;
                              final doneCount = allActive
                                  .where(
                                    FamilyContextStore.isTaskCompletedForDay,
                                  )
                                  .length;
                              final pendingCount = totalCount - doneCount;
                              final progress = totalCount == 0
                                  ? 0.0
                                  : (doneCount / totalCount).clamp(0.0, 1.0);
                              const doneColor = Color(0xFF10B981);
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _portalCard(
                                    style: activeStyle,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              tr(
                                                '$doneCount of $totalCount completed',
                                                '$totalCount இல் $doneCount முடிந்தது',
                                              ),
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: activeStyle.titleColor,
                                              ),
                                            ),
                                            const Spacer(),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: (pendingCount == 0
                                                        ? doneColor
                                                        : activeStyle
                                                              .accentColor)
                                                    .withValues(alpha: 0.16),
                                                borderRadius:
                                                    BorderRadius.circular(99),
                                              ),
                                              child: Text(
                                                pendingCount == 0
                                                    ? tr(
                                                        'All done!',
                                                        'அனைத்தும் முடிந்தது!',
                                                      )
                                                    : tr(
                                                        '$pendingCount pending',
                                                        '$pendingCount நிலுவை',
                                                      ),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: pendingCount == 0
                                                      ? doneColor
                                                      : activeStyle.accentColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(99),
                                          child: LinearProgressIndicator(
                                            value: progress,
                                            minHeight: 6,
                                            backgroundColor: activeStyle
                                                .subtitleColor
                                                .withValues(alpha: 0.18),
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  pendingCount == 0
                                                      ? doneColor
                                                      : activeStyle.accentColor,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  IosSegmentedControl(
                                    options: [
                                      tr('All ($totalCount)', 'அனைத்தும் ($totalCount)'),
                                      tr('Pending ($pendingCount)', 'நிலுவை ($pendingCount)'),
                                      tr('Done ($doneCount)', 'முடிந்தது ($doneCount)'),
                                    ],
                                    selectedIndex: _taskFilter,
                                    onChanged: (idx) =>
                                        setState(() => _taskFilter = idx),
                                    accentColor: activeStyle.accentColor,
                                    subtitleColor: activeStyle.subtitleColor,
                                    trackColor: activeStyle.badgeFill,
                                    height: 38,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                              );
                            },
                          ),
                        ],
                        Builder(
                          builder: (_) {
                            final allActive = store.activeTasks;
                            final visibleTasks = switch (_taskFilter) {
                              1 => allActive
                                  .where(
                                    (t) =>
                                        !FamilyContextStore
                                            .isTaskCompletedForDay(t),
                                  )
                                  .toList(),
                              2 => allActive
                                  .where(
                                    FamilyContextStore.isTaskCompletedForDay,
                                  )
                                  .toList(),
                              _ => allActive,
                            };
                            if (visibleTasks.isNotEmpty) {
                              return const SizedBox.shrink();
                            }
                            final emptyMsg = allActive.isEmpty
                                ? (dad
                                      ? tr(
                                          "You're all caught up!",
                                          'எல்லா பணிகளும் முடிந்துவிட்டன!',
                                        )
                                      : tr(
                                          'No tasks yet. Start sharing little responsibilities together.',
                                          'இன்னும் பணிகள் இல்லை. சிறிய பொறுப்புகளைச் சேர்ந்து பகிரத் தொடங்குங்கள்.',
                                        ))
                                : _taskFilter == 1
                                ? tr(
                                    "You're all caught up!",
                                    'நிலுவைப் பணிகள் இல்லை — அனைத்தும் முடிந்தது!',
                                  )
                                : tr(
                                    'No completed tasks yet.',
                                    'இன்னும் முடிந்த பணிகள் இல்லை.',
                                  );
                            return _portalCard(
                              style: activeStyle,
                              padding: const EdgeInsets.all(20),
                              child: Text(
                                emptyMsg,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: activeStyle.subtitleColor,
                                ),
                              ),
                            );
                          },
                        ),
                        for (final entry in _orderedTaskEntries(
                          switch (_taskFilter) {
                            1 => store.activeTasks
                                .where(
                                  (t) =>
                                      !FamilyContextStore.isTaskCompletedForDay(
                                        t,
                                      ),
                                )
                                .toList(),
                            2 => store.activeTasks
                                .where(
                                  FamilyContextStore.isTaskCompletedForDay,
                                )
                                .toList(),
                            _ => store.activeTasks,
                          },
                        )) ...[
                          if (entry.header != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
                              child: Text(
                                entry.header!,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                  color: activeStyle.subtitleColor,
                                ),
                              ),
                            ),
                          Builder(
                            builder: (ctx) {
                              final task = entry.task;
                              final isDaily =
                                  FamilyContextStore.isTaskDaily(task);
                              final isDone =
                                  FamilyContextStore.isTaskCompletedForDay(
                                    task,
                                  );
                              final isOverdue =
                                  FamilyContextStore.isTaskOverdue(task);
                              final dueRaw = task['due_date'];
                              final hasDue =
                                  !isDaily &&
                                  dueRaw is String &&
                                  dueRaw.trim().isNotEmpty;
                              final notesRaw = task['notes'];
                              final hasNotes =
                                  notesRaw is String &&
                                  notesRaw.trim().isNotEmpty;
                              final isDark =
                                  Theme.of(ctx).brightness == Brightness.dark;
                              const doneColor = Color(0xFF10B981);
                              const overdueColor = Color(0xFFD9385A);
                              return _portalCard(
                                style: activeStyle,
                                padding: const EdgeInsets.all(2),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 240),
                                  curve: Curves.easeOutCubic,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    color: isDone
                                        ? doneColor.withValues(
                                            alpha: isDark ? 0.12 : 0.08,
                                          )
                                        : Colors.transparent,
                                    border: Border.all(
                                      color: isDone
                                          ? doneColor.withValues(alpha: 0.32)
                                          : (isOverdue
                                                ? overdueColor.withValues(
                                                    alpha: 0.32,
                                                  )
                                                : Colors.transparent),
                                      width: 1,
                                    ),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(18),
                                    onTap: () => _showTaskDetails(
                                      task,
                                      dad: dad,
                                      style: activeStyle,
                                    ),
                                    child: Row(
                                      children: [
                                        GestureDetector(
                                          onTap: dad
                                              ? () => _save(
                                                  () => api.patchJson(
                                                    '/tasks/${task['id']}/completion',
                                                    body: {
                                                      'completed': !isDone,
                                                      'date':
                                                          FamilyContextStore.todayKey(),
                                                    },
                                                  ),
                                                )
                                              : null,
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 220,
                                            ),
                                            width: 26,
                                            height: 26,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: isDone
                                                  ? doneColor
                                                  : Colors.transparent,
                                              border: Border.all(
                                                color: isDone
                                                    ? doneColor
                                                    : activeStyle.subtitleColor
                                                          .withValues(
                                                            alpha: 0.55,
                                                          ),
                                                width: 1.8,
                                              ),
                                              boxShadow: isDone
                                                  ? [
                                                      BoxShadow(
                                                        color: doneColor
                                                            .withValues(
                                                              alpha: 0.35,
                                                            ),
                                                        blurRadius: 10,
                                                        spreadRadius: 0.5,
                                                      ),
                                                    ]
                                                  : const [],
                                            ),
                                            child: AnimatedSwitcher(
                                              duration: const Duration(
                                                milliseconds: 200,
                                              ),
                                              child: isDone
                                                  ? const Icon(
                                                      Icons.check_rounded,
                                                      key: ValueKey('done'),
                                                      size: 16,
                                                      color: Colors.white,
                                                    )
                                                  : const SizedBox.shrink(
                                                      key: ValueKey('pending'),
                                                    ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              AnimatedDefaultTextStyle(
                                                duration: const Duration(
                                                  milliseconds: 220,
                                                ),
                                                style: TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: isDone
                                                      ? FontWeight.w500
                                                      : FontWeight.w600,
                                                  height: 1.32,
                                                  color: isDone
                                                      ? activeStyle
                                                            .subtitleColor
                                                            .withValues(
                                                              alpha: 0.72,
                                                            )
                                                      : activeStyle.titleColor,
                                                  decoration:
                                                      TextDecoration.none,
                                                ),
                                                child: Text(
                                                  task['title'] as String,
                                                ),
                                              ),
                                              if (dad) ...[
                                                const SizedBox(height: 2),
                                                Text(
                                                  tr(
                                                    'Assigned by Mom',
                                                    'அம்மா ஒதுக்கியது',
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color: activeStyle
                                                        .subtitleColor,
                                                  ),
                                                ),
                                              ],
                                              if (hasNotes) ...[
                                                const SizedBox(height: 4),
                                                Text(
                                                  notesRaw.trim(),
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    height: 1.35,
                                                    color: activeStyle
                                                        .subtitleColor,
                                                  ),
                                                ),
                                              ],
                                              if (isDaily ||
                                                  hasDue ||
                                                  isDone) ...[
                                                const SizedBox(height: 6),
                                                Wrap(
                                                  spacing: 6,
                                                  runSpacing: 4,
                                                  children: [
                                                    if (isDaily)
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 8,
                                                              vertical: 3,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: activeStyle
                                                              .accentColor
                                                              .withValues(
                                                                alpha: isDark
                                                                    ? 0.22
                                                                    : 0.12,
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                99,
                                                              ),
                                                        ),
                                                        child: Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Icon(
                                                              Icons
                                                                  .repeat_rounded,
                                                              size: 12,
                                                              color: activeStyle
                                                                  .accentColor,
                                                            ),
                                                            const SizedBox(
                                                              width: 4,
                                                            ),
                                                            Text(
                                                              tr(
                                                                'Every day',
                                                                'தினமும்',
                                                              ),
                                                              style: TextStyle(
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: activeStyle
                                                                    .accentColor,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    if (hasDue && !isDone)
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 8,
                                                              vertical: 3,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color:
                                                              (isOverdue
                                                                      ? overdueColor
                                                                      : activeStyle
                                                                            .subtitleColor)
                                                                  .withValues(
                                                                    alpha: isDark
                                                                        ? 0.22
                                                                        : 0.14,
                                                                  ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                99,
                                                              ),
                                                        ),
                                                        child: Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Icon(
                                                              Icons
                                                                  .event_rounded,
                                                              size: 12,
                                                              color: isOverdue
                                                                  ? overdueColor
                                                                  : activeStyle
                                                                        .subtitleColor,
                                                            ),
                                                            const SizedBox(
                                                              width: 4,
                                                            ),
                                                            Text(
                                                              _formatDueLabel(
                                                                dueRaw.trim(),
                                                              ),
                                                              style: TextStyle(
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: isOverdue
                                                                    ? overdueColor
                                                                    : activeStyle
                                                                          .subtitleColor,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    if (isDone)
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 8,
                                                              vertical: 3,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: doneColor
                                                              .withValues(
                                                                alpha: isDark
                                                                    ? 0.22
                                                                    : 0.14,
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                99,
                                                              ),
                                                        ),
                                                        child: Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            const Icon(
                                                              Icons
                                                                  .verified_rounded,
                                                              size: 12,
                                                              color: doneColor,
                                                            ),
                                                            const SizedBox(
                                                              width: 4,
                                                            ),
                                                            Text(
                                                              isDaily
                                                                  ? tr(
                                                                      'Done today',
                                                                      'இன்று முடிந்தது',
                                                                    )
                                                                  : tr(
                                                                      'Completed',
                                                                      'முடிந்தது',
                                                                    ),
                                                              style:
                                                                  const TextStyle(
                                                                    fontSize:
                                                                        11,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    color:
                                                                        doneColor,
                                                                  ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        if (dad && !isDone)
                                          TextButton.icon(
                                            onPressed: () async {
                                              final messenger =
                                                  ScaffoldMessenger.of(ctx);
                                              final doneMsg = tr(
                                                'Task completed. Your support makes a difference!',
                                                'பணி முடிந்தது. உங்கள் ஆதரவு மிக முக்கியமானது!',
                                              );
                                              final ok = await _save(
                                                () => api.patchJson(
                                                  '/tasks/${task['id']}/completion',
                                                  body: {
                                                    'completed': true,
                                                    'date':
                                                        FamilyContextStore.todayKey(),
                                                  },
                                                ),
                                              );
                                              if (ok && mounted) {
                                                messenger.showSnackBar(
                                                  SnackBar(
                                                    content: Text(doneMsg),
                                                  ),
                                                );
                                              }
                                            },
                                            icon: Icon(
                                              Icons.check_circle_outline_rounded,
                                              size: 16,
                                              color: activeStyle.accentColor,
                                            ),
                                            label: Text(
                                              tr(
                                                'Mark as completed',
                                                'முடிந்தது',
                                              ),
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: activeStyle.accentColor,
                                              ),
                                            ),
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 6,
                                                  ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                          )
                                        else if (dad && isDone)
                                          TextButton(
                                            onPressed: () => _save(
                                              () => api.patchJson(
                                                '/tasks/${task['id']}/completion',
                                                body: {
                                                  'completed': false,
                                                  'date':
                                                      FamilyContextStore.todayKey(),
                                                },
                                              ),
                                            ),
                                            style: TextButton.styleFrom(
                                              foregroundColor:
                                                  activeStyle.subtitleColor,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 6,
                                                  ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            child: Text(
                                              tr('Undo', 'திரும்பப் பெறு'),
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          )
                                        else if (!dad && !isDone)
                                          IconButton(
                                            icon: const Icon(
                                              Icons.cancel_outlined,
                                              color: Color(0xFFD9385A),
                                            ),
                                            tooltip: tr(
                                              'Cancel task',
                                              'பணியை ரத்து செய்',
                                            ),
                                            onPressed: () async {
                                              if (await _confirm(
                                                tr(
                                                  'Cancel this task?',
                                                  'இந்தப் பணியை ரத்து செய்யவா?',
                                                ),
                                              )) {
                                                await _save(
                                                  () => api.postJson(
                                                    '/tasks/${task['id']}/cancel',
                                                  ),
                                                );
                                              }
                                            },
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ] else ...[
                      if (items.isNotEmpty) ...[
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: unreadCount > 0
                                    ? activeStyle.badgeFill
                                    : activeStyle.cardFill,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: activeStyle.cardBorder,
                                ),
                              ),
                              child: Text(
                                unreadCount > 0
                                    ? tr(
                                        '$unreadCount unread',
                                        '$unreadCount புதியவை',
                                      )
                                    : tr(
                                        'All caught up',
                                        'அனைத்தும் படிக்கப்பட்டது',
                                      ),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: unreadCount > 0
                                      ? activeStyle.accentColor
                                      : activeStyle.subtitleColor,
                                ),
                              ),
                            ),
                            const Spacer(),
                            if (unreadCount > 0)
                              TextButton.icon(
                                onPressed: () => _mark(
                                  items.map((e) => e['id'] as String).toList(),
                                  'read',
                                ),
                                icon: Icon(
                                  Icons.done_all_rounded,
                                  size: 16,
                                  color: activeStyle.accentColor,
                                ),
                                label: Text(
                                  tr('Mark all read', 'அனைத்தும் படி'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: activeStyle.accentColor,
                                  ),
                                ),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            if (items.isNotEmpty) ...[
                              const SizedBox(width: 4),
                              TextButton.icon(
                                onPressed: () async {
                                  if (!await _confirm(
                                    tr(
                                      'Clear all notifications?',
                                      'அனைத்து அறிவிப்புகளையும் நீக்கவா?',
                                    ),
                                  )) {
                                    return;
                                  }
                                  await _mark(
                                    items
                                        .map((e) => e['id'] as String)
                                        .toList(),
                                    'dismissed',
                                  );
                                },
                                icon: const Icon(
                                  Icons.delete_sweep_outlined,
                                  size: 16,
                                  color: Color(0xFFD9385A),
                                ),
                                label: Text(
                                  tr('Clear all', 'அனைத்தும் நீக்கு'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFD9385A),
                                  ),
                                ),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (items.isEmpty)
                        _portalCard(
                          style: activeStyle,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 28,
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: activeStyle.badgeFill,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Icon(
                                  Icons.notifications_none_rounded,
                                  size: 26,
                                  color: activeStyle.accentColor,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                tr(
                                  'You’re all caught up.',
                                  'புதிய அறிவிப்புகள் இல்லை.',
                                ),
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: activeStyle.titleColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                dad
                                    ? tr(
                                        'Updates from Mom and tasks will appear here.',
                                        'அம்மாவின் தகவல்களும் பணிகளும் இங்கே தோன்றும்.',
                                      )
                                    : tr(
                                        'Visit reminders and family updates will appear here.',
                                        'சந்திப்பு நினைவூட்டல்களும் குடும்ப தகவல்களும் இங்கே தோன்றும்.',
                                      ),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: activeStyle.subtitleColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      for (final item in items) ...[
                        Builder(
                          builder: (context) {
                            final isUnread = item['read'] != true;
                            final title = switch (item['kind']) {
                              'appointment' => tr(
                                'Upcoming visit',
                                'வரவிருக்கும் சந்திப்பு',
                              ),
                              'invitation' => tr(
                                'Family invitation',
                                'குடும்ப அழைப்பு',
                              ),
                              'completed' => tr(
                                'Dad finished a task',
                                'அப்பா பணியை முடித்தார்',
                              ),
                              'reopened' => tr(
                                'Dad reopened a task',
                                'அப்பா பணியை மீண்டும் திறந்தார்',
                              ),
                              _ => tr('A task from Mom', 'அம்மா கொடுத்த பணி'),
                            };
                            return Dismissible(
                              key: ValueKey('notif_${item['id']}'),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFD9385A)
                                      .withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFD9385A)
                                        .withValues(alpha: 0.45),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: Color(0xFFD9385A),
                                ),
                              ),
                              onDismissed: (_) {
                                _mark([item['id'] as String], 'dismissed');
                              },
                              child: _portalCard(
                              style: activeStyle,
                              highlighted: isUnread,
                              padding: EdgeInsets.zero,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () => _open(item),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    12,
                                    6,
                                    12,
                                  ),
                                  child: Row(
                                    children: [
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color: isUnread
                                                  ? activeStyle.badgeFill
                                                  : activeStyle.subtitleColor
                                                      .withValues(alpha: 0.10),
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                            child: Icon(
                                              _notificationIcon(item['kind']),
                                              size: 21,
                                              color: isUnread
                                                  ? activeStyle.accentColor
                                                  : activeStyle.subtitleColor,
                                            ),
                                          ),
                                          if (isUnread)
                                            Positioned(
                                              top: -2,
                                              right: -2,
                                              child: Container(
                                                width: 10,
                                                height: 10,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color:
                                                      activeStyle.accentColor,
                                                  border: Border.all(
                                                    color: Colors.white,
                                                    width: 1.5,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title,
                                              style: TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: isUnread
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                                color: activeStyle.titleColor,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              tr(
                                                'Tap to view',
                                                'பார்க்க தட்டவும்',
                                              ),
                                              style: TextStyle(
                                                fontSize: 13,
                                                color:
                                                    activeStyle.subtitleColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      PopupMenuButton<String>(
                                        icon: Icon(
                                          Icons.more_vert_rounded,
                                          color: activeStyle.subtitleColor,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        onSelected: (value) async {
                                          if (value == 'dismissed' &&
                                              !await _confirm(
                                                tr(
                                                  'Remove notification?',
                                                  'அறிவிப்பை நீக்கவா?',
                                                ),
                                              )) {
                                            return;
                                          }
                                          await _mark(
                                            [item['id'] as String],
                                            value,
                                          );
                                        },
                                        itemBuilder: (_) => [
                                          PopupMenuItem(
                                            value: item['read'] == true
                                                ? 'unread'
                                                : 'read',
                                            child: Text(
                                              item['read'] == true
                                                  ? tr(
                                                      'Mark unread',
                                                      'படிக்காததாகக் குறி',
                                                    )
                                                  : tr(
                                                      'Mark read',
                                                      'படித்ததாகக் குறி',
                                                    ),
                                            ),
                                          ),
                                          PopupMenuItem(
                                            value: 'dismissed',
                                            child: Text(
                                              tr('Remove', 'நீக்கு'),
                                              style: const TextStyle(
                                                color: Color(0xFFD9385A),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ],
                ),
              );
            },
          ),
        );
          if (isDad) {
            return DadThemedBackground(
              palette: DadDashboardPalette.fromBrightness(isDark),
              child: bodyContent,
            );
          }
          return MomThemedBackground(
            palette: MomDashboardPalette.fromBrightness(isDark),
            child: bodyContent,
          );
        },
      ),
    );
  }
}
