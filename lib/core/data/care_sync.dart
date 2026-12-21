import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../features/mom/baby/baby_names_screen.dart';
import '../../features/mom/delivery/delivery_preparation_store.dart';
import '../../features/mom/health/health_tracking_store.dart';
import '../../features/mom/memories/memories_checklist_store.dart';
import '../../features/postpartum/postpartum_store.dart';
import '../network/authenticated_api_client.dart';
import '../security/account_session_cleanup.dart';

typedef _Json = Map<String, dynamic>;

class _Section {
  _Section(this.store, this.snapshot, this.restore)
    : baseline = jsonEncode(snapshot());
  final ChangeNotifier store;
  final _Json Function() snapshot;
  final void Function(_Json) restore;
  String baseline;
  int revision = 0;
  bool get dirty => baseline != jsonEncode(snapshot());
}

enum CareState { ready, loading, saving, failed, conflict }

class CareSync extends ValueNotifier<CareState> {
  CareSync(this.api) : super(CareState.ready);
  static final instance = CareSync(AuthenticatedApiClient());
  final AuthenticatedApiClient api;
  final _sections = <String, _Section>{};
  String? _uid;
  int _generation = 0;
  bool _loaded = false, _writing = false, _reading = false, _applying = false;
  DateTime? _birth, _due;
  final _conflicts = <String>{};

  void reset() {
    _generation++;
    for (final section in _sections.values) {
      section.store.removeListener(_changed);
    }
    _sections.clear();
    _conflicts.clear();
    _uid = null;
    _birth = _due = null;
    _loaded = _writing = _reading = _applying = false;
    value = CareState.ready;
  }

  void _bind(String uid) {
    reset();
    AccountSessionCleanup.register(this, reset);
    _uid = uid;
    final postpartum = LocalPostpartumStore.instance;
    postpartum.removeExamples();
    final health = LocalHealthTrackingStore.instance;
    final delivery = LocalDeliveryPreparationStore.instance;
    final memories = LocalMemoriesChecklistStore.instance;
    final babyNames = LocalBabyNamesStore.instance;
    _sections.addAll({
      'baby_names': _Section(
        babyNames,
        babyNames.careSnapshot,
        babyNames.restoreCare,
      ),
      'wellness': _Section(health, health.careSnapshot, health.restoreCare),
      'delivery': _Section(
        delivery,
        delivery.careSnapshot,
        delivery.restoreCare,
      ),
      'memories': _Section(
        memories,
        memories.careSnapshot,
        memories.restoreCare,
      ),
      'postpartum': _Section(
        postpartum,
        postpartum.careSnapshot,
        postpartum.restoreCare,
      ),
    });
    for (final section in _sections.values) {
      section.store.addListener(_changed);
    }
  }

  Future<void> load(String uid, DateTime? birth, DateTime? due) async {
    if (_uid != uid) _bind(uid);
    _birth = birth;
    _due = due;
    LocalDeliveryPreparationStore.instance.setEstimatedDueDate(due);
    final postpartum = LocalPostpartumStore.instance;
    postpartum.setDeliveryDate(birth);
    postpartum.setBabyInfo(birthDate: birth);
    if (_reading || _writing) return;
    final generation = _generation;
    _reading = true;
    if (!_loaded) value = CareState.loading;
    try {
      final result = await api.getJson('/care');
      if (generation != _generation) return;
      if (result['uid'] != uid) throw StateError('Account changed');
      final sections = result['sections'] as _Json;
      _applying = true;
      for (final entry in _sections.entries) {
        final section = entry.value;
        final remote = sections[entry.key] as _Json?;
        if (remote == null || remote['revision'] <= section.revision) continue;
        if (section.dirty) {
          // Leave unsaved edits in memory. The server compares the original
          // revision and also recognises a retry after a lost response.
          continue;
        }
        section.restore(remote['data'] as _Json);
        section.baseline = jsonEncode(section.snapshot());
        section.revision = remote['revision'] as int;
        _conflicts.remove(entry.key);
      }
      _loaded = true;
    } catch (_) {
      if (generation == _generation) value = CareState.failed;
      return;
    } finally {
      if (generation == _generation) _reading = _applying = false;
    }
    await flush();
  }

  void _changed() {
    if (_applying || _reading || _writing || !_loaded) return;
    final generation = _generation;
    // Logout clears registered stores synchronously in creation order.
    scheduleMicrotask(() {
      if (generation == _generation) unawaited(flush());
    });
  }

  Future<void> retry() async {
    if (_uid != null) await load(_uid!, _birth, _due);
  }

  String? get conflict => _conflicts.firstOrNull;

  Future<void> useRemote(String name) async {
    if (!_conflicts.contains(name) || _writing || _reading) return;
    final generation = _generation;
    final section = _sections[name]!;
    final before = jsonEncode(section.snapshot());
    _reading = true;
    value = CareState.loading;
    try {
      final result = await api.getJson('/care');
      if (generation != _generation) return;
      final remote = result['sections'][name] as _Json?;
      if (result['uid'] != _uid ||
          remote == null ||
          remote['revision'] <= section.revision ||
          jsonEncode(section.snapshot()) != before) {
        throw StateError('Section changed');
      }
      section.restore(remote['data'] as _Json);
      section.revision = remote['revision'] as int;
      section.baseline = jsonEncode(section.snapshot());
      _conflicts.remove(name);
    } catch (_) {
      if (generation == _generation) value = CareState.conflict;
      return;
    } finally {
      if (generation == _generation) _reading = false;
    }
    await flush();
  }

  Future<void> flush() async {
    if (_reading || _writing || !_loaded) return;
    _writing = true;
    final generation = _generation;
    final failed = <String>{};
    try {
      while (generation == _generation) {
        final pending = _sections.entries.where(
          (e) => !failed.contains(e.key) && e.value.dirty,
        );
        if (pending.isEmpty) break;
        final entry = pending.first;
        final section = entry.value;
        final data = section.snapshot();
        value = CareState.saving;
        try {
          final photos = <String, String>{};
          if (entry.key == 'memories') {
            final previous = jsonDecode(section.baseline) as _Json;
            final known = {
              for (final item in previous['memories'])
                for (final photo in item['photos']) photo['id'],
            };
            for (final item in LocalMemoriesChecklistStore.instance.memories) {
              for (final photo in item.photos) {
                if (!known.contains(photo.id) && photo.bytes != null) {
                  photos[photo.id] = base64Encode(photo.bytes!);
                }
              }
            }
          }
          final response = await api.patchJson(
            '/care/${entry.key}',
            body: {
              'uid': _uid,
              'revision': section.revision,
              'data': data,
              if (photos.isNotEmpty) 'photos': photos,
            },
          );
          if (generation != _generation) return;
          section.revision = response['revision'] as int;
          section.baseline = jsonEncode(data);
          _conflicts.remove(entry.key);
        } catch (error) {
          if (generation != _generation) return;
          failed.add(entry.key);
          if (error is BackendApiException &&
              error.kind == BackendApiErrorKind.conflict) {
            _conflicts.add(entry.key);
          }
        }
      }
    } finally {
      if (generation == _generation) {
        _writing = false;
        value = _conflicts.isNotEmpty
            ? CareState.conflict
            : failed.isNotEmpty
            ? CareState.failed
            : CareState.ready;
      }
    }
  }
}

final careNavigatorKey = GlobalKey<NavigatorState>();

class CareStatus extends StatelessWidget {
  Future<void> _review(bool tamil) async {
    final context = careNavigatorKey.currentState?.overlay?.context;
    final sync = CareSync.instance;
    final generation = sync._generation;
    final section = sync.conflict;
    if (context == null || section == null) return;
    final name = switch (section) {
      'memories' =>
        tamil ? 'நினைவுகள் மற்றும் பட்டியல்' : 'Memories and checklist',
      'wellness' => tamil ? 'நலப் பதிவுகள்' : 'Wellness entries',
      'delivery' => tamil ? 'பிரசவத் திட்டம்' : 'Delivery plan and checklist',
      _ =>
        tamil ? 'பிரசவத்திற்குப் பிந்தைய பராமரிப்பு' : 'Recovery and baby care',
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(name),
        content: Text(
          tamil
              ? 'வேறு சாதனத்தில் மாற்றங்கள் உள்ளன. சேமித்த பதிவுகளைப் பயன்படுத்தினால் இந்தப் பகுதியில் மட்டும் சேமிக்காத மாற்றங்கள் நீக்கப்படும்.'
              : 'This section changed on another device. Using the saved version will discard unsaved changes in this section only.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tamil ? 'வைத்திரு' : 'Keep my edits'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              tamil ? 'சேமித்ததைப் பயன்படுத்து' : 'Use saved version',
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && generation == sync._generation) {
      await sync.useRemote(section);
    }
  }

  const CareStatus({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final tamil = Localizations.localeOf(context).languageCode == 'ta';
    return Column(
      children: [
        Expanded(child: child),
        ValueListenableBuilder<CareState>(
          valueListenable: CareSync.instance,
          builder: (context, state, _) {
            if (state == CareState.ready) return const SizedBox.shrink();
            if (state == CareState.loading || state == CareState.saving) {
              return const LinearProgressIndicator();
            }
            final conflict = state == CareState.conflict;
            return Material(
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          conflict
                              ? (tamil
                                    ? 'மாற்றங்கள் சேமிக்கப்படவில்லை. வேறு சாதனத்தில் செய்த மாற்றங்களைச் சரிபார்க்கவும்.'
                                    : 'Changes weren’t saved. Check your updates on the other device before signing out.')
                              : (tamil
                                    ? 'தகவலை ஒத்திசைக்க முடியவில்லை. மீண்டும் முயற்சிக்கவும்.'
                                    : 'Couldn’t sync your entries. Try again before signing out.'),
                        ),
                      ),
                      TextButton(
                        onPressed: conflict
                            ? () => _review(tamil)
                            : CareSync.instance.retry,
                        child: Text(
                          conflict
                              ? (tamil ? 'பார்க்க' : 'Review')
                              : (tamil ? 'மீண்டும் முயல்க' : 'Try again'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
