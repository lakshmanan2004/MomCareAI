import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../../../core/widgets/ios_segmented_control.dart';
import '../../authentication/auth_controller.dart';
import '../../dad/home/dad_dashboard_palette.dart';
import '../family/connected_family_view.dart';
import '../health/appointments_screen.dart';
import '../home/mom_dashboard_palette.dart';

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
  String? editing;
  int _taskFilter = 0; // 0 = All, 1 = Pending, 2 = Completed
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

  Future<void> _submit() async {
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
      return;
    }
    FocusScope.of(context).unfocus();
    final ok = await _save(
      () => editing == null
          ? api.postJson('/tasks', body: {'title': title})
          : api.patchJson('/tasks/$editing', body: {'title': title}),
    );
    if (ok && mounted) {
      setState(() {
        draft.clear();
        editing = null;
      });
    }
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
              ? tr('Family tasks', 'குடும்பப் பணிகள்')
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
      body: Container(
        constraints: const BoxConstraints.expand(),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: style.backgroundGradient,
          ),
        ),
        child: SafeArea(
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
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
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
                      if (store.family?.dadUid == null)
                        _portalCard(
                          style: activeStyle,
                          padding: const EdgeInsets.all(20),
                          child: Row(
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
                                    'Connect your family to share tasks.',
                                    'பணிகளைப் பகிர குடும்பத்தை இணைக்கவும்.',
                                  ),
                                  style: TextStyle(
                                    color: activeStyle.subtitleColor,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        if (!dad) ...[
                          _portalCard(
                            style: activeStyle,
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextField(
                                  controller: draft,
                                  maxLength: 160,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) => _submit(),
                                  style: TextStyle(
                                    color: activeStyle.titleColor,
                                  ),
                                  decoration: InputDecoration(
                                    labelText: tr(
                                      'How can Dad help?',
                                      'அப்பா எப்படி உதவலாம்?',
                                    ),
                                    labelStyle: TextStyle(
                                      color: activeStyle.subtitleColor,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: BorderSide(
                                        color: activeStyle.cardBorder,
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: BorderSide(
                                        color: activeStyle.cardBorder,
                                      ),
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
                                const SizedBox(height: 6),
                                FilledButton(
                                  onPressed: saving ? null : _submit,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: activeStyle.accentColor,
                                    foregroundColor: Colors.white,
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
                                              ? tr(
                                                  'Assign to Dad',
                                                  'அப்பாவுக்கு ஒதுக்கு',
                                                )
                                              : tr('Save changes', 'சேமி'),
                                        ),
                                ),
                                if (editing != null)
                                  TextButton(
                                    onPressed: () => setState(() {
                                      draft.clear();
                                      editing = null;
                                    }),
                                    child: Text(
                                      tr('Cancel', 'ரத்து'),
                                      style: TextStyle(
                                        color: activeStyle.subtitleColor,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (store.tasks.isNotEmpty) ...[
                          Builder(
                            builder: (_) {
                              final totalCount = store.tasks.length;
                              final doneCount = store.tasks
                                  .where((t) => t['completed'] == true)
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
                            final visibleTasks = switch (_taskFilter) {
                              1 => store.tasks
                                  .where((t) => t['completed'] != true)
                                  .toList(),
                              2 => store.tasks
                                  .where((t) => t['completed'] == true)
                                  .toList(),
                              _ => store.tasks,
                            };
                            if (visibleTasks.isNotEmpty) {
                              return const SizedBox.shrink();
                            }
                            final emptyMsg = store.tasks.isEmpty
                                ? tr('No tasks yet.', 'இன்னும் பணிகள் இல்லை.')
                                : _taskFilter == 1
                                ? tr(
                                    'No pending tasks — all done!',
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
                        for (final task in (switch (_taskFilter) {
                          1 => store.tasks
                              .where((t) => t['completed'] != true)
                              .toList(),
                          2 => store.tasks
                              .where((t) => t['completed'] == true)
                              .toList(),
                          _ => store.tasks,
                        })) ...[
                          Builder(
                            builder: (ctx) {
                              final isDone = task['completed'] == true;
                              final isDark =
                                  Theme.of(ctx).brightness == Brightness.dark;
                              const doneColor = Color(0xFF10B981);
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
                                          : Colors.transparent,
                                      width: 1,
                                    ),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(18),
                                    onTap: dad
                                        ? () => _save(
                                            () => api.patchJson(
                                              '/tasks/${task['id']}/completion',
                                              body: {'completed': !isDone},
                                            ),
                                          )
                                        : (isDone
                                              ? null
                                              : () => setState(() {
                                                  editing =
                                                      task['id'] as String;
                                                  draft.text =
                                                      task['title'] as String;
                                                })),
                                    child: Row(
                                      children: [
                                        GestureDetector(
                                          onTap: dad
                                              ? () => _save(
                                                  () => api.patchJson(
                                                    '/tasks/${task['id']}/completion',
                                                    body: {'completed': !isDone},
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
                                              if (isDone) ...[
                                                const SizedBox(height: 6),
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
                                                        Icons.verified_rounded,
                                                        size: 12,
                                                        color: doneColor,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        tr(
                                                          'Completed',
                                                          'முடிந்தது',
                                                        ),
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: doneColor,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        if (dad && isDone)
                                          TextButton(
                                            onPressed: () => _save(
                                              () => api.patchJson(
                                                '/tasks/${task['id']}/completion',
                                                body: {'completed': false},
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
                                        else if (!dad)
                                          IconButton(
                                            icon: const Icon(
                                              Icons.delete_outline_rounded,
                                              color: Color(0xFFD9385A),
                                            ),
                                            tooltip: tr(
                                              'Remove task',
                                              'பணியை நீக்கு',
                                            ),
                                            onPressed: () async {
                                              if (await _confirm(
                                                tr(
                                                  'Remove this task?',
                                                  'பணியை நீக்கவா?',
                                                ),
                                              )) {
                                                await _save(
                                                  () => api.deleteJson(
                                                    '/tasks/${task['id']}',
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
        ),
      ),
    );
  }
}
