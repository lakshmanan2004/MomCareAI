import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../../../core/widgets/ios_cupertino_date_picker.dart';
import '../home/dad_dashboard_palette.dart';
import '../home/widgets/dad_glass_card.dart';

/// Read-only Dad view backed by `GET /api/v1/care/shared`.
/// Displays only the categories Mom explicitly enabled in Family Sharing.
class DadSharedWellnessView extends StatefulWidget {
  const DadSharedWellnessView({
    super.key,
    required this.familyContextStore,
  });

  final FamilyContextStore familyContextStore;

  @override
  State<DadSharedWellnessView> createState() => _DadSharedWellnessViewState();
}

class _DadSharedWellnessViewState extends State<DadSharedWellnessView> {
  final _api = AuthenticatedApiClient();
  Future<Map<String, dynamic>>? _future;
  String? _loadedKey;
  late DateTime _selectedDate = _dateOnly(DateTime.now());

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _matchesSelectedDay(dynamic raw) {
    if (raw is! String || raw.isEmpty) return false;
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return false;
    return _isSameDay(dt, _selectedDate);
  }

  String _formatSelectedDayLabel(BuildContext context, bool isTamil) {
    final today = _dateOnly(DateTime.now());
    if (_isSameDay(_selectedDate, today)) {
      return isTamil ? 'இன்று' : 'Today';
    }
    final yesterday = today.subtract(const Duration(days: 1));
    if (_isSameDay(_selectedDate, yesterday)) {
      return isTamil ? 'நேற்று' : 'Yesterday';
    }
    return MaterialLocalizations.of(context).formatShortDate(_selectedDate);
  }

  Future<void> _pickDate(DadDashboardPalette palette) async {
    final today = _dateOnly(DateTime.now());
    final picked = await showIosCupertinoDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(today) ? today : _selectedDate,
      minimumDate: today.subtract(const Duration(days: 365)),
      maximumDate: today,
      accentColor: palette.accentColor,
      textSecondaryColor: palette.subtitleColor,
      borderColor: palette.glassBorder,
    );
    if (!mounted || picked == null) return;
    setState(() => _selectedDate = _dateOnly(picked));
  }

  String get _accountKey {
    final s = widget.familyContextStore;
    final p = s.sharingPermissions;
    return '${s.userProfile?.uid}:${s.userProfile?.familyId}:${p?.moodUpdates}:${p?.kickCount}:${p?.nutritionUpdates}';
  }

  @override
  void initState() {
    super.initState();
    widget.familyContextStore.addListener(_onStoreChanged);
    _syncFuture();
  }

  @override
  void didUpdateWidget(covariant DadSharedWellnessView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.familyContextStore != widget.familyContextStore) {
      oldWidget.familyContextStore.removeListener(_onStoreChanged);
      widget.familyContextStore.addListener(_onStoreChanged);
      _loadedKey = null;
    }
    _syncFuture();
  }

  @override
  void dispose() {
    widget.familyContextStore.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() {
    if (!mounted) return;
    _syncFuture();
    setState(() {});
  }

  void _syncFuture({bool force = false}) {
    final store = widget.familyContextStore;
    if (!store.hasFamily) {
      _loadedKey = null;
      _future = null;
      return;
    }
    final key = _accountKey;
    if (force || _loadedKey != key || _future == null) {
      _loadedKey = key;
      _future = _api.getJson('/care/shared');
    }
  }

  String _formatDateTime(BuildContext context, dynamic raw) {
    if (raw is! String || raw.isEmpty) return '';
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return '';
    final loc = MaterialLocalizations.of(context);
    return '${loc.formatShortDate(dt)} · ${TimeOfDay.fromDateTime(dt).format(context)}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = DadDashboardPalette.fromBrightness(isDark);
    final isTamil = AppLocalizations.of(context).isTamil;
    final store = widget.familyContextStore;

    if (store.isLoading && !store.hasLoaded) {
      return Center(
        child: CircularProgressIndicator(color: palette.accentColor),
      );
    }

    if (!store.hasFamily) {
      return _emptyCard(
        palette,
        Icons.link_off_rounded,
        isTamil
            ? 'பகிரப்பட்ட நலத் தகவல்களைப் பார்க்க குடும்பக் கணக்கை இணைக்கவும்.'
            : 'Link a family account to view Mom’s shared wellness updates.',
      );
    }

    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Center(
            child: CircularProgressIndicator(color: palette.accentColor),
          );
        }
        if (snapshot.hasError) {
          return _emptyCard(
            palette,
            Icons.wifi_off_rounded,
            isTamil
                ? 'நலத் தகவல்களை ஏற்ற முடியவில்லை.'
                : 'Shared wellness updates could not be loaded.',
            actionLabel: isTamil ? 'மீண்டும் முயற்சி' : 'Retry',
            onAction: () => setState(() => _syncFuture(force: true)),
          );
        }

        final data = snapshot.data ?? const {};
        final perms = (data['permissions'] is Map)
            ? data['permissions'] as Map
            : const {};
        final allowMood = perms['mood_updates'] == true;
        final allowKick = perms['kick_count'] == true;
        final allowNutrition = perms['nutrition_updates'] == true;

        if (!allowMood && !allowKick && !allowNutrition) {
          return _emptyCard(
            palette,
            Icons.lock_outline_rounded,
            isTamil
                ? 'அம்மா இன்னும் மனநிலை, அசைவு அல்லது ஊட்டச்சத்து தகவல்களைப் பகிரவில்லை.'
                : 'Mom hasn’t shared mood, movement, or nutrition updates yet.',
          );
        }

        final allMoods = (data['mood_entries'] is List)
            ? (data['mood_entries'] as List).whereType<Map>().toList()
            : const <Map>[];
        final allKicks = (data['kick_sessions'] is List)
            ? (data['kick_sessions'] as List).whereType<Map>().toList()
            : const <Map>[];
        final nutrition = (data['nutrition'] is Map)
            ? data['nutrition'] as Map
            : const {};
        final allMeals = (nutrition['meal_entries'] is List)
            ? (nutrition['meal_entries'] as List).whereType<Map>().toList()
            : const <Map>[];
        final allWater = (nutrition['water_entries'] is List)
            ? (nutrition['water_entries'] as List).whereType<Map>().toList()
            : const <Map>[];
        final waterTarget = (nutrition['water_target'] as num?)?.toInt() ?? 8;

        final moods =
            allMoods.where((m) => _matchesSelectedDay(m['recordedAt'])).toList();
        final kicks =
            allKicks.where((k) => _matchesSelectedDay(k['endedAt'])).toList();
        final meals =
            allMeals.where((m) => _matchesSelectedDay(m['mealTime'])).toList();
        final water =
            allWater.where((w) => _matchesSelectedDay(w['recordedAt'])).toList();
        final isToday = _isSameDay(_selectedDate, _dateOnly(DateTime.now()));
        final dayLabel = _formatSelectedDayLabel(context, isTamil);
        final dayPhraseEn = isToday ? 'today' : 'on $dayLabel';
        final dayPhraseTa = isToday ? 'இன்று' : '$dayLabel அன்று';

        return RefreshIndicator(
          color: palette.accentColor,
          onRefresh: () async {
            await store.loadAll(forceRefresh: true);
            if (!mounted) return;
            setState(() => _syncFuture(force: true));
            await _future;
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 112),
            children: [
              DadGlassCard(
                palette: palette,
                borderRadius: 18,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => setState(
                        () => _selectedDate =
                            _selectedDate.subtract(const Duration(days: 1)),
                      ),
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        color: palette.titleColor,
                      ),
                      tooltip: isTamil ? 'முந்தைய நாள்' : 'Previous day',
                      visualDensity: VisualDensity.compact,
                    ),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _pickDate(palette),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 15,
                                color: palette.accentColor,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                dayLabel,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.arrow_drop_down_rounded,
                                size: 18,
                                color: palette.subtitleColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: isToday
                          ? null
                          : () => setState(
                                () => _selectedDate =
                                    _selectedDate.add(const Duration(days: 1)),
                              ),
                      icon: Icon(
                        Icons.chevron_right_rounded,
                        color: isToday
                            ? palette.subtitleColor.withValues(alpha: 0.35)
                            : palette.titleColor,
                      ),
                      tooltip: isTamil ? 'அடுத்த நாள்' : 'Next day',
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (allowMood) ...[
                _sectionCard(
                  context: context,
                  palette: palette,
                  icon: Icons.mood_rounded,
                  title: isTamil ? 'மனநிலை பதிவுகள்' : 'Mood Updates',
                  emptyText: isTamil
                      ? '$dayPhraseTa மனநிலை பதிவுகள் இல்லை.'
                      : 'No mood entries shared $dayPhraseEn.',
                  items: moods.map((m) {
                    final emoji = (m['emoji'] as String?)?.trim() ?? '';
                    final label = (m['label'] as String?)?.trim() ?? '';
                    final notes = (m['notes'] as String?)?.trim() ?? '';
                    return _ItemRow(
                      title: emoji.isEmpty ? label : '$emoji  $label',
                      subtitle: notes.isEmpty
                          ? _formatDateTime(context, m['recordedAt'])
                          : '$notes\n${_formatDateTime(context, m['recordedAt'])}',
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
              ],
              if (allowKick) ...[
                _sectionCard(
                  context: context,
                  palette: palette,
                  icon: Icons.touch_app_rounded,
                  title: isTamil ? 'குழந்தை அசைவுகள்' : 'Baby Movement (Kicks)',
                  emptyText: isTamil
                      ? '$dayPhraseTa அசைவுப் பதிவுகள் இல்லை.'
                      : 'No movement sessions shared $dayPhraseEn.',
                  items: kicks.map((k) {
                    final count = (k['kickCount'] as num?)?.toInt() ?? 0;
                    return _ItemRow(
                      title: isTamil ? '$count அசைவுகள்' : '$count kicks',
                      subtitle: _formatDateTime(context, k['endedAt']),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
              ],
              if (allowNutrition) ...[
                _sectionCard(
                  context: context,
                  palette: palette,
                  icon: Icons.restaurant_rounded,
                  title: isTamil
                      ? 'ஊட்டச்சத்து & தண்ணீர்'
                      : 'Nutrition & Hydration',
                  emptyText: isTamil
                      ? '$dayPhraseTa உணவுப் பதிவுகள் இல்லை.'
                      : 'No meal or water entries shared $dayPhraseEn.',
                  items: [
                    if (water.isNotEmpty)
                      _ItemRow(
                        title: isTamil
                            ? 'தண்ணீர்: ${water.first['glasses'] ?? 0} / $waterTarget கிளாஸ்'
                            : 'Water: ${water.first['glasses'] ?? 0} / $waterTarget glasses',
                        subtitle:
                            _formatDateTime(context, water.first['recordedAt']),
                      ),
                    ...meals.map((meal) {
                      final title = (meal['title'] as String?)?.trim() ?? '';
                      final done = meal['isCompleted'] == true;
                      return _ItemRow(
                        title: done ? '✓ $title' : title,
                        subtitle: _formatDateTime(context, meal['mealTime']),
                      );
                    }),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _sectionCard({
    required BuildContext context,
    required DadDashboardPalette palette,
    required IconData icon,
    required String title,
    required String emptyText,
    required List<_ItemRow> items,
  }) {
    return DadGlassCard(
      palette: palette,
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: palette.badgeFill,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: palette.accentColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            Text(
              emptyText,
              style: TextStyle(fontSize: 13, color: palette.subtitleColor),
            )
          else
            for (var i = 0; i < items.length; i++) ...[
              Text(
                items[i].title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.titleColor,
                ),
              ),
              if (items[i].subtitle.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  items[i].subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.subtitleColor,
                    height: 1.35,
                  ),
                ),
              ],
              if (i != items.length - 1)
                Divider(height: 16, thickness: 0.7, color: palette.trackColor),
            ],
        ],
      ),
    );
  }

  Widget _emptyCard(
    DadDashboardPalette palette,
    IconData icon,
    String text, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: DadGlassCard(
          palette: palette,
          borderRadius: 24,
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 28, color: palette.accentColor),
              const SizedBox(height: 12),
              Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.subtitleColor, height: 1.4),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 12),
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    foregroundColor: palette.accentColor,
                  ),
                  child: Text(actionLabel),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemRow {
  const _ItemRow({required this.title, required this.subtitle});
  final String title;
  final String subtitle;
}
