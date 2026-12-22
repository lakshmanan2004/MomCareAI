import '../../mom/health/private_pdf.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/widgets/mom_ai_response_view.dart';
import '../../mom/health/health_repositories.dart';
import '../../mom/health/health_tracking_store.dart';
import '../home/dad_dashboard_palette.dart';
import '../home/widgets/dad_glass_card.dart';

/// Read-only Dad view. The API rechecks family membership and Mom's permission
/// for every record and attachment request; this widget never renders preview
/// samples in an authenticated session.
class DadSharedHealthRecordsView extends StatefulWidget {
  const DadSharedHealthRecordsView({
    super.key,
    required this.familyContextStore,
    this.repository,
  });

  final FamilyContextStore familyContextStore;
  final HealthRecordRepository? repository;

  @override
  State<DadSharedHealthRecordsView> createState() =>
      _DadSharedHealthRecordsViewState();
}

class _DadSharedHealthRecordsViewState extends State<DadSharedHealthRecordsView>
    with WidgetsBindingObserver {
  int _accessGeneration = 0;
  DialogRoute<void>? _preview;
  Timer? _refresh;
  bool _background = false;

  void _clearSensitiveState() {
    _accessGeneration++;
    _recordsFuture = null;
    _loadedKey = null;
    final preview = _preview;
    _preview = null;
    if (preview != null && preview.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (preview.isActive) preview.navigator?.removeRoute(preview);
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _background = true;
      setState(_clearSensitiveState);
    } else {
      _resume();
    }
  }

  Future<void> _resume() async {
    final store = widget.familyContextStore;
    await store.loadAll(forceRefresh: true);
    if (!mounted ||
        store != widget.familyContextStore ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _background = false;
    _onStoreChanged();
  }

  late final HealthRecordRepository _repository =
      widget.repository ?? BackendHealthRecordRepository();
  Future<List<MedicalRecordItem>>? _recordsFuture;
  String? _loadedKey;

  bool get _canRead {
    final store = widget.familyContextStore;
    return !_background &&
        store.errorMessage == null &&
        store.hasLoaded &&
        store.userProfile?.role == 'dad' &&
        store.hasFamily &&
        store.sharingPermissions?.healthRecords == true;
  }

  String get _accountKey {
    final store = widget.familyContextStore;
    return '${store.userProfile?.uid}:${store.userProfile?.familyId}';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.repository == null) {
      _refresh = Timer.periodic(const Duration(seconds: 30), (_) {
        if (!_background &&
            mounted &&
            (ModalRoute.of(context)?.isCurrent == true || _preview != null)) {
          widget.familyContextStore.loadAll(forceRefresh: true);
        }
      });
    }
    widget.familyContextStore.addListener(_onStoreChanged);
    _syncRecordsFuture();
  }

  @override
  void didUpdateWidget(covariant DadSharedHealthRecordsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.familyContextStore != widget.familyContextStore) {
      oldWidget.familyContextStore.removeListener(_onStoreChanged);
      widget.familyContextStore.addListener(_onStoreChanged);
      _clearSensitiveState();
    }
    _syncRecordsFuture();
  }

  @override
  void dispose() {
    widget.familyContextStore.removeListener(_onStoreChanged);
    WidgetsBinding.instance.removeObserver(this);
    _refresh?.cancel();
    _clearSensitiveState();
    super.dispose();
  }

  void _onStoreChanged() {
    if (!mounted) return;
    _syncRecordsFuture();
    setState(() {});
  }

  void _syncRecordsFuture() {
    if (!_canRead) {
      _clearSensitiveState();
      return;
    }
    final key = _accountKey;
    if (_loadedKey != null && _loadedKey != key) _clearSensitiveState();
    if (_loadedKey != key || _recordsFuture == null) {
      _loadedKey = key;
      _recordsFuture = _repository.fetchRecords();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = DadDashboardPalette.fromBrightness(
      Theme.of(context).brightness == Brightness.dark,
    );
    final store = widget.familyContextStore;

    final isTamil = AppLocalizations.of(context).isTamil;
    if (_background || (store.isLoading && !store.hasLoaded)) {
      return Center(
        child: CircularProgressIndicator(color: palette.accentColor),
      );
    }
    if (store.errorMessage != null) {
      return _message(
        palette,
        isTamil
            ? 'பகிரப்பட்ட மருத்துவப் பதிவுகளை ஏற்ற முடியவில்லை.'
            : 'Shared health records could not be loaded.',
      );
    }
    if (!store.hasFamily) {
      return _message(
        palette,
        isTamil
            ? 'பகிரப்பட்ட பதிவுகளைப் பார்க்க குடும்பக் கணக்கை இணைக்கவும்.'
            : 'Link a family account to view shared records.',
      );
    }
    if (store.sharingPermissions?.healthRecords != true) {
      return _message(
        palette,
        isTamil
            ? 'அம்மா மருத்துவப் பதிவுகளைப் பகிரவில்லை.'
            : 'Mom has not shared health records.',
      );
    }

    return FutureBuilder<List<MedicalRecordItem>>(
      future: _recordsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Center(
            child: CircularProgressIndicator(color: palette.accentColor),
          );
        }
        if (snapshot.hasError) {
          return _message(
            palette,
            isTamil
                ? 'பகிரப்பட்ட மருத்துவப் பதிவுகளை ஏற்ற முடியவில்லை.'
                : 'Shared health records could not be loaded.',
          );
        }
        final records = snapshot.data ?? const <MedicalRecordItem>[];
        if (records.isEmpty) {
          return _message(
            palette,
            isTamil
                ? 'இன்னும் மருத்துவப் பதிவுகள் பகிரப்படவில்லை.'
                : 'No health records have been shared.',
          );
        }
        return ListView.separated(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
          itemCount: records.length + 1,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            if (index == 0) {
              return Text(
                isTamil ? 'பகிரப்பட்ட மருத்துவப் பதிவுகள்' : 'Shared Health Records',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              );
            }
            return _recordCard(context, palette, records[index - 1]);
          },
        );
      },
    );
  }

  Widget _recordCard(
    BuildContext context,
    DadDashboardPalette palette,
    MedicalRecordItem record,
  ) {
    return DadGlassCard(
      palette: palette,
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            record.title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.titleColor,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${record.category.name.replaceAll('_', ' ')} · ${record.recordDate.toLocal().toString().split(' ').first}',
            style: TextStyle(fontSize: 12, color: palette.subtitleColor),
          ),
          if (record.doctorOrHospital.isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              record.doctorOrHospital,
              style: TextStyle(color: palette.subtitleColor),
            ),
          ],
          if (record.description.isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              record.description,
              style: TextStyle(color: palette.subtitleColor),
            ),
          ],
          if (record.aiAnalysis case final analysis?) ...[
            const SizedBox(height: 12),
            _ReadOnlyAiAnalysisSection(
              palette: palette,
              analysis: analysis,
              isTamil: AppLocalizations.of(context).isTamil,
            ),
          ],
          if (record.attachment case final attachment?) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: attachment.isRemote
                  ? () => _downloadAttachment(
                      context,
                      palette,
                      record,
                      attachment,
                    )
                  : null,
              style: OutlinedButton.styleFrom(
                foregroundColor: palette.accentColor,
                backgroundColor: palette.accentColor.withValues(alpha: 0.10),
                side: BorderSide(
                  color: palette.accentColor.withValues(alpha: 0.35),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: Icon(
                attachment.isImage
                    ? Icons.image_outlined
                    : Icons.picture_as_pdf_outlined,
              ),
              label: Text(
                AppLocalizations.of(context).isTamil
                    ? '${attachment.fileName} திற'
                    : 'Open ${attachment.fileName}',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _downloadAttachment(
    BuildContext context,
    DadDashboardPalette palette,
    MedicalRecordItem record,
    RecordAttachment attachment,
  ) async {
    if (!_canRead || _preview != null) return;
    final generation = ++_accessGeneration;
    final key = _accountKey;
    try {
      final bytes = await _repository.downloadAttachment(record.id);
      if (!context.mounted ||
          !_canRead ||
          key != _accountKey ||
          generation != _accessGeneration) {
        bytes.fillRange(0, bytes.length, 0);
        return;
      }
      final dialog = DialogRoute<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(attachment.fileName),
          content: attachment.isImage
              ? Image.memory(bytes, fit: BoxFit.contain)
              : PrivatePdf(bytes),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(foregroundColor: palette.accentColor),
              child: Text(
                AppLocalizations.of(context).isTamil ? 'மூடு' : 'Close',
              ),
            ),
          ],
        ),
      );
      _preview = dialog;
      try {
        await Navigator.of(context, rootNavigator: true).push(dialog);
        await dialog.completed;
      } finally {
        if (_preview == dialog) _preview = null;
        if (attachment.isImage) await MemoryImage(bytes).evict();
        bytes.fillRange(0, bytes.length, 0);
      }
    } catch (_) {
      if (!context.mounted || generation != _accessGeneration) return;
      widget.familyContextStore.loadAll(forceRefresh: true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('The shared attachment could not be opened.'),
        ),
      );
    }
  }

  Widget _message(DadDashboardPalette palette, String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: DadGlassCard(
        palette: palette,
        borderRadius: 24,
        padding: const EdgeInsets.all(22),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.subtitleColor),
        ),
      ),
    ),
  );
}

class _ReadOnlyAiAnalysisSection extends StatefulWidget {
  const _ReadOnlyAiAnalysisSection({
    required this.palette,
    required this.analysis,
    required this.isTamil,
  });

  final DadDashboardPalette palette;
  final HealthRecordAIAnalysis analysis;
  final bool isTamil;

  @override
  State<_ReadOnlyAiAnalysisSection> createState() =>
      _ReadOnlyAiAnalysisSectionState();
}

class _ReadOnlyAiAnalysisSectionState
    extends State<_ReadOnlyAiAnalysisSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final analysis = widget.analysis;
    final isTamil = widget.isTamil;

    return Container(
      decoration: BoxDecoration(
        color: palette.accentColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: palette.accentColor.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: palette.accentColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isTamil ? 'AI அறிக்கை சுருக்கம்' : 'AI Report Summary',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                  ),
                  Icon(
                    _expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 20,
                    color: palette.accentColor,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            Divider(
              height: 1,
              color: palette.accentColor.withValues(alpha: 0.18),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (analysis.summary.trim().isNotEmpty)
                    MomAiMarkdownBody(
                      data: analysis.summary,
                      textColor: palette.titleColor,
                      accentColor: palette.accentColor,
                      baseFontSize: 13,
                    ),
                  if (analysis.keyValues.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      isTamil ? 'முக்கிய அளவுகள்' : 'Key Values',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final item in analysis.keyValues)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: palette.glassFill,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: palette.glassBorder.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    item.label,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: palette.titleColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  item.unit.isEmpty
                                      ? item.value
                                      : '${item.value} ${item.unit}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.accentColor,
                                  ),
                                ),
                              ],
                            ),
                            if (item.meaning.trim().isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                item.meaning,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: palette.subtitleColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                  if (analysis.suggestedQuestions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      isTamil
                          ? 'மருத்துவரிடம் கேட்க வேண்டிய கேள்விகள்'
                          : 'Questions for the Doctor',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final q in analysis.suggestedQuestions)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '• $q',
                          style: TextStyle(
                            fontSize: 12.2,
                            color: palette.subtitleColor,
                            height: 1.35,
                          ),
                        ),
                      ),
                  ],
                  if (analysis.disclaimer.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    MomAiDisclaimerBox(
                      text: analysis.disclaimer,
                      textColor: palette.subtitleColor,
                      accentColor: palette.accentColor,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
