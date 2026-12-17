import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../../authentication/auth_controller.dart';
import 'invite_partner_screen.dart';

/// Both parents see the same server permissions. Only Mom can change them.
class ConnectedFamilyView extends StatefulWidget {
  const ConnectedFamilyView({super.key, required this.dad});
  final bool dad;

  @override
  State<ConnectedFamilyView> createState() => _ConnectedFamilyViewState();
}

class _ConnectedFamilyViewState extends State<ConnectedFamilyView> {
  final store = FamilyContextStore.shared;
  final api = AuthenticatedApiClient();
  final account = AuthController.instance.currentUser;
  bool busy = true;
  bool failed = false;
  Map<String, dynamic> invitation = {};

  bool get active =>
      mounted &&
      account != null &&
      AuthController.instance.currentUser == account;
  String label(String en, String ta) =>
      AppLocalizations.of(context).isTamil ? ta : en;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh([Future<void> Function()? action]) async {
    if (!active) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      if (action != null) {
        await action();
        if (!active) return;
        store.reset();
      }
      await store.loadAll(forceRefresh: true);
      if (!active) return;
      if (store.errorMessage != null ||
          store.userProfile?.uid != account?.uid) {
        throw StateError('Family unavailable');
      }
      invitation = store.family?.dadUid == null
          ? await api.getJson('/families/invitations/current')
          : {};
    } catch (_) {
      failed = true;
    } finally {
      if (active) setState(() => busy = false);
    }
  }

  Future<void> _confirm(String prompt, Future<void> Function() action) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(prompt),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(label('Cancel', 'ரத்து')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(label('Confirm', 'உறுதி செய்')),
          ),
        ],
      ),
    );
    if (confirmed == true && active) await _refresh(action);
  }

  Future<void> _invite() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const InvitePartnerScreen()));
    if (active) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final family = store.family;
    final permissions = store.sharingPermissions;
    final id = invitation['invitation_id'];
    final sender = invitation['sender'] ?? label('Mom', 'அம்மா');
    final labels = {
      'pregnancy_profile': label('Pregnancy dates', 'கர்ப்பக் கால தேதிகள்'),
      'health_records': label('Health records', 'மருத்துவப் பதிவுகள்'),
      'appointments': label('Appointments', 'சந்திப்புகள்'),
      'baby_development': label('Baby development', 'குழந்தை வளர்ச்சி'),
      'kick_count': label('Baby movements', 'குழந்தை அசைவுகள்'),
      'nutrition_updates': label('Nutrition', 'ஊட்டச்சத்து'),
      'mood_updates': label('Mood', 'மனநிலை'),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(label('Family sharing', 'குடும்பப் பகிர்வு')),
        actions: [
          IconButton(
            onPressed: busy ? null : () => _refresh(),
            icon: const Icon(Icons.refresh),
            tooltip: label('Refresh', 'புதுப்பி'),
          ),
        ],
      ),
      body: SafeArea(
        child: busy
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (failed || !active) ...[
                    Text(
                      label(
                        'We couldn’t update family sharing. Check your connection and verify your email.',
                        'பகிர்வைப் புதுப்பிக்க முடியவில்லை. இணைய இணைப்பையும் மின்னஞ்சல் சரிபார்ப்பையும் பார்க்கவும்.',
                      ),
                    ),
                    TextButton(
                      onPressed: () => _refresh(),
                      child: Text(label('Try again', 'மீண்டும் முயற்சி')),
                    ),
                  ] else if (family?.dadUid != null && permissions != null) ...[
                    Text(
                      label(
                        'Dad can only view what Mom shares.',
                        'அம்மா பகிர்வதை மட்டும் அப்பா பார்க்கலாம்.',
                      ),
                    ),
                    for (final entry in labels.entries)
                      SwitchListTile(
                        title: Text(entry.value),
                        value: permissions.toJson()[entry.key] == true,
                        onChanged: widget.dad
                            ? null
                            : (value) => _confirm(
                                value
                                    ? label(
                                        'Share ${entry.value} with Dad?',
                                        '${entry.value} பகிரவா?',
                                      )
                                    : label(
                                        'Stop sharing ${entry.value}?',
                                        '${entry.value} பகிர்வை நிறுத்தவா?',
                                      ),
                                () async {
                                  await api.patchJson(
                                    '/families/${family!.familyId}/sharing',
                                    body: {entry.key: value},
                                  );
                                },
                              ),
                      ),
                    OutlinedButton(
                      onPressed: () => _confirm(
                        label(
                          'Disconnect and stop sharing with Dad?',
                          'இணைப்பையும் பகிர்வையும் நிறுத்தவா?',
                        ),
                        () async {
                          await api.postJson(
                            '/families/${family!.familyId}/unlink',
                          );
                        },
                      ),
                      child: Text(label('Disconnect', 'இணைப்பை நீக்கு')),
                    ),
                  ] else if (!widget.dad) ...[
                    if (invitation['partner_email'] != null)
                      Text(
                        label(
                          'Waiting for ${invitation['partner_email']} to respond. Invitations last seven days.',
                          '${invitation['partner_email']} பதிலுக்குக் காத்திருக்கிறோம். அழைப்பு ஏழு நாட்கள் செல்லும்.',
                        ),
                      )
                    else
                      ElevatedButton(
                        onPressed: _invite,
                        child: Text(label('Invite Dad', 'அப்பாவை அழை')),
                      ),
                  ] else if (id != null) ...[
                    Text(
                      label(
                        'Invitation from $sender',
                        '$sender அனுப்பிய அழைப்பு',
                      ),
                    ),
                    for (final accept in [true, false])
                      OutlinedButton(
                        onPressed: () => _confirm(
                          accept
                              ? label(
                                  'Connect with $sender?',
                                  '$sender உடன் இணையவா?',
                                )
                              : label(
                                  'Decline this invitation?',
                                  'அழைப்பை நிராகரிக்கவா?',
                                ),
                          () async {
                            await api.postJson(
                              '/families/invitations/${accept ? 'accept' : 'reject'}?invitation_id=${Uri.encodeQueryComponent(id as String)}',
                            );
                          },
                        ),
                        child: Text(
                          accept
                              ? label('Accept', 'ஏற்கவும்')
                              : label('Decline', 'நிராகரி'),
                        ),
                      ),
                  ] else
                    Text(
                      label(
                        'No invitations yet. Ask Mom to invite you using your verified email.',
                        'இன்னும் அழைப்பு இல்லை. சரிபார்த்த மின்னஞ்சலுக்கு அழைக்கச் சொல்லுங்கள்.',
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
