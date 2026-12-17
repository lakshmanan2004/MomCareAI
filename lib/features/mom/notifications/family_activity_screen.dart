import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../../authentication/auth_controller.dart';
import '../family/connected_family_view.dart';
import '../health/appointments_screen.dart';

enum ActivityPage { tasks, inbox, settings }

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
    if (saving || !active || store.userProfile?.uid != account?.uid) {
      return false;
    }
    setState(() => saving = true);
    try {
      await action();
      if (active) await _refresh();
      return active;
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
    if (title.isEmpty) return;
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

  @override
  Widget build(BuildContext context) {
    final tasks = widget.page == ActivityPage.tasks;
    final settings = widget.page == ActivityPage.settings;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          tasks
              ? tr('Family tasks', 'குடும்பப் பணிகள்')
              : settings
              ? tr('Notification settings', 'அறிவிப்பு அமைப்புகள்')
              : tr('Notifications', 'அறிவிப்புகள்'),
        ),
        actions: [
          if (!tasks && !settings)
            IconButton(
              icon: const Icon(Icons.tune),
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
            icon: const Icon(Icons.refresh),
            tooltip: tr('Refresh', 'புதுப்பி'),
          ),
        ],
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: store,
          builder: (context, _) {
            if (!active) return const SizedBox.shrink();
            if (store.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (store.errorMessage != null ||
                store.userProfile?.uid != account?.uid) {
              return Center(
                child: TextButton(
                  onPressed: _refresh,
                  child: Text(
                    tr('Couldn’t load. Tap to retry.', 'மீண்டும் முயலவும்.'),
                  ),
                ),
              );
            }
            final dad = store.userProfile?.role == 'dad';
            final prefs = store.notificationPreferences;
            final items = store.notifications;
            return AbsorbPointer(
              absorbing: saving,
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  if (saving) const LinearProgressIndicator(),
                  if (settings) ...[
                    for (final key in ['family', if (!dad) 'appointments'])
                      SwitchListTile(
                        title: Text(
                          key == 'family'
                              ? tr('Family activity', 'குடும்ப நிகழ்வுகள்')
                              : tr(
                                  'Appointment reminders',
                                  'சந்திப்பு நினைவூட்டல்கள்',
                                ),
                        ),
                        value: prefs[key] != false,
                        onChanged: (v) => _save(
                          () => api.patchJson(
                            '/notifications/preferences',
                            body: {
                              'family': prefs['family'] != false,
                              'appointments': prefs['appointments'] != false,
                              key: v,
                            },
                          ),
                        ),
                      ),
                  ] else if (tasks) ...[
                    if (store.family?.dadUid == null)
                      Text(
                        tr(
                          'Connect your family to share tasks.',
                          'பணிகளைப் பகிர குடும்பத்தை இணைக்கவும்.',
                        ),
                      )
                    else ...[
                      if (!dad) ...[
                        TextField(
                          controller: draft,
                          maxLength: 160,
                          decoration: InputDecoration(
                            labelText: tr(
                              'How can Dad help?',
                              'அப்பா எப்படி உதவலாம்?',
                            ),
                          ),
                        ),
                        ElevatedButton(
                          onPressed: _submit,
                          child: Text(
                            editing == null
                                ? tr('Assign to Dad', 'அப்பாவுக்கு ஒதுக்கு')
                                : tr('Save changes', 'சேமி'),
                          ),
                        ),
                        if (editing != null)
                          TextButton(
                            onPressed: () => setState(() {
                              draft.clear();
                              editing = null;
                            }),
                            child: Text(tr('Cancel', 'ரத்து')),
                          ),
                      ],
                      if (store.tasks.isEmpty)
                        Text(tr('No tasks yet.', 'இன்னும் பணிகள் இல்லை.')),
                      for (final task in store.tasks)
                        ListTile(
                          title: Text(task['title'] as String),
                          leading: Checkbox(
                            value: task['completed'] == true,
                            onChanged: dad
                                ? (v) => _save(
                                    () => api.patchJson(
                                      '/tasks/${task['id']}/completion',
                                      body: {'completed': v},
                                    ),
                                  )
                                : null,
                          ),
                          onTap: dad
                              ? null
                              : () => setState(() {
                                  editing = task['id'] as String;
                                  draft.text = task['title'] as String;
                                }),
                          trailing: dad
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  tooltip: tr('Remove task', 'பணியை நீக்கு'),
                                  onPressed: () async {
                                    if (await _confirm(
                                      tr('Remove this task?', 'பணியை நீக்கவா?'),
                                    )) {
                                      await _save(
                                        () => api.deleteJson(
                                          '/tasks/${task['id']}',
                                        ),
                                      );
                                    }
                                  },
                                ),
                        ),
                    ],
                  ] else ...[
                    if (items.isEmpty)
                      Text(
                        tr(
                          'You’re all caught up.',
                          'புதிய அறிவிப்புகள் இல்லை.',
                        ),
                      ),
                    if (items.any((n) => n['read'] != true))
                      TextButton(
                        onPressed: () => _mark(
                          items.map((e) => e['id'] as String).toList(),
                          'read',
                        ),
                        child: Text(
                          tr(
                            'Mark all as read',
                            'அனைத்தையும் படித்ததாகக் குறி',
                          ),
                        ),
                      ),
                    for (final item in items)
                      ListTile(
                        leading: Icon(
                          item['read'] == true
                              ? Icons.drafts_outlined
                              : Icons.mark_email_unread_outlined,
                        ),
                        title: Text(switch (item['kind']) {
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
                          _ => tr('A task from Mom', 'அம்மா கொடுத்த பணி'),
                        }),
                        subtitle: Text(item['title'] as String),
                        onTap: () => _open(item),
                        trailing: PopupMenuButton<String>(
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
                            await _mark([item['id'] as String], value);
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: item['read'] == true ? 'unread' : 'read',
                              child: Text(
                                item['read'] == true
                                    ? tr('Mark unread', 'படிக்காததாகக் குறி')
                                    : tr('Mark read', 'படித்ததாகக் குறி'),
                              ),
                            ),
                            PopupMenuItem(
                              value: 'dismissed',
                              child: Text(tr('Remove', 'நீக்கு')),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
