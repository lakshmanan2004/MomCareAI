import 'private_pdf.dart';
import '../home/widgets/mom_themed_background.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/network/ai_chat_api_client.dart';
import '../../../core/widgets/ios_cupertino_date_picker.dart';
import '../../../core/widgets/mom_ai_response_view.dart';
import '../../authentication/auth_controller.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import '../home/widgets/mom_filter_dropdown.dart';
import 'appointment_repository.dart';
import 'backend_health_models.dart';
import 'health_tracking_store.dart';
import 'health_repositories.dart';
import 'standalone_reminder_repository.dart';

String healthRecordCategoryLabel(HealthRecordCategory category, bool isTamil) {
  return switch (category) {
    HealthRecordCategory.labReports =>
      isTamil ? 'ஆய்வக அறிக்கைகள்' : 'Lab Reports',
    HealthRecordCategory.ultrasoundScanReports =>
      isTamil ? 'அல்ட்ராசவுண்ட் / ஸ்கேன்' : 'Ultrasound / Scan Reports',
    HealthRecordCategory.prescriptions =>
      isTamil ? 'மருந்து சீட்டுகள்' : 'Prescriptions',
    HealthRecordCategory.doctorVisitNotes =>
      isTamil ? 'மருத்துவர் ஆலோசனை குறிப்புகள்' : 'Doctor Visit Notes',
    HealthRecordCategory.bloodTestReports =>
      isTamil ? 'ரத்த பரிசோதனை அறிக்கைகள்' : 'Blood Test Reports',
    HealthRecordCategory.otherDocuments =>
      isTamil ? 'பிற ஆவணங்கள்' : 'Other Documents',
  };
}

IconData healthRecordCategoryIcon(HealthRecordCategory category) {
  return switch (category) {
    HealthRecordCategory.labReports => Icons.science_outlined,
    HealthRecordCategory.ultrasoundScanReports => Icons.biotech_outlined,
    HealthRecordCategory.prescriptions => Icons.medication_outlined,
    HealthRecordCategory.doctorVisitNotes => Icons.note_alt_outlined,
    HealthRecordCategory.bloodTestReports => Icons.bloodtype_outlined,
    HealthRecordCategory.otherDocuments => Icons.folder_open_rounded,
  };
}

String formatRecordDate(DateTime dt) {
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
  return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
}

/// Dedicated Health Records management screen with category filters, search,
/// date sorting, local record creation, and detail inspection.
class HealthRecordsScreen extends StatefulWidget {
  const HealthRecordsScreen({super.key, this.repository});

  final HealthRecordRepository? repository;

  @override
  State<HealthRecordsScreen> createState() => _HealthRecordsScreenState();
}

class _HealthRecordsScreenState extends State<HealthRecordsScreen> {
  final LocalHealthTrackingStore _store = LocalHealthTrackingStore.instance;
  final TextEditingController _searchController = TextEditingController();
  late final HealthRecordRepository _effectiveRepository =
      widget.repository ?? BackendHealthRecordRepository();
  String? _loadError;
  int _observedAccountGeneration = 0;
  String? _observedUid;

  HealthRecordCategory? _selectedCategory;
  bool _newestFirst = true;
  String _searchQuery = '';

  bool get _isFlutterTest => Platform.environment['FLUTTER_TEST'] == 'true';

  bool get _shouldUseBackend => widget.repository != null || !_isFlutterTest;

  HealthRecordRepository get _repository =>
      _effectiveRepository;

  HealthRecordRepository? get _navigationRepository =>
      _shouldUseBackend ? _repository : null;

  @override
  void initState() {
    super.initState();
    _observedAccountGeneration = _store.accountGeneration;
    _observedUid = AuthController.instance.currentUser?.uid;
    _store.addListener(_onHealthStoreChanged);
    AuthController.instance.addListener(_onAuthChanged);
    if (_shouldUseBackend) {
      _loadRecords();
    }
  }

  void _onHealthStoreChanged() {
    final generation = _store.accountGeneration;
    if (generation == _observedAccountGeneration || !mounted) return;
    _observedAccountGeneration = generation;
    setState(() {
      _loadError = null;
    });
  }

  void _onAuthChanged() {
    final uid = AuthController.instance.currentUser?.uid;
    if (uid == _observedUid || !mounted) return;
    _observedUid = uid;
    if (uid == null) {
      setState(() => _loadError = null);
      return;
    }
    _loadRecords();
  }

  Future<void> _loadRecords() async {
    final requestGeneration = _store.accountGeneration;
    try {
      final records = await _repository.fetchRecords();
      if (!mounted || requestGeneration != _store.accountGeneration) return;
      _store.replaceMedicalRecords(records);
      setState(() {
        _loadError = null;
      });
    } catch (error) {
      if (!mounted || requestGeneration != _store.accountGeneration) return;
      _store.replaceMedicalRecords(const []);
      setState(() {
        _loadError = error.toString();
      });
    }
  }

  @override
  void dispose() {
    _store.removeListener(_onHealthStoreChanged);
    AuthController.instance.removeListener(_onAuthChanged);
    _searchController.dispose();
    super.dispose();
  }

  List<MedicalRecordItem> _filteredRecords(List<MedicalRecordItem> all) {
    final query = _searchQuery.trim().toLowerCase();
    final filtered = all.where((record) {
      if (_selectedCategory != null && record.category != _selectedCategory) {
        return false;
      }
      if (query.isEmpty) return true;
      return record.title.toLowerCase().contains(query) ||
          record.doctorOrHospital.toLowerCase().contains(query) ||
          record.description.toLowerCase().contains(query);
    }).toList();

    filtered.sort(
      (a, b) => _newestFirst
          ? b.recordDate.compareTo(a.recordDate)
          : a.recordDate.compareTo(b.recordDate),
    );
    return filtered;
  }

  void _openAddRecord() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddEditHealthRecordScreen(
          repository: _navigationRepository,
        ),
      ),
    );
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
          l10n.healthRecordsTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _openAddRecord,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.addRecordLabel),
              style: FilledButton.styleFrom(
                backgroundColor: palette.accentColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ],
      ),
      body: MomThemedBackground(
        palette: palette,
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _store,
            builder: (context, _) {
              final allRecords = _store.medicalRecords;
              final records = _filteredRecords(allRecords);

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.healthRecordsTitle,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.healthRecordsSubtitle,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: palette.subtitleColor,
                          ),
                        ),
                        if (_loadError != null && _shouldUseBackend) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Unable to sync records. Please retry to load your health records.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _loadRecords,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),

                        // Summary card
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 22,
                          padding: const EdgeInsets.all(16),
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
                                  Icons.folder_copy_outlined,
                                  color: palette.accentColor,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Total Records: ${allRecords.length}',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      allRecords.isEmpty
                                          ? 'Stored temporarily in this session'
                                          : 'Latest: ${allRecords.first.title} (${formatRecordDate(allRecords.first.recordDate)})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Search & Sort row
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                onChanged: (value) {
                                  setState(() {
                                    _searchQuery = value;
                                  });
                                },
                                style: TextStyle(color: palette.titleColor),
                                decoration: InputDecoration(
                                  hintText: l10n.searchRecordsHint,
                                  hintStyle: TextStyle(
                                    fontSize: 13,
                                    color: palette.subtitleColor,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.search_rounded,
                                    color: palette.subtitleColor,
                                  ),
                                  suffixIcon: _searchQuery.isNotEmpty
                                      ? IconButton(
                                          onPressed: () {
                                            _searchController.clear();
                                            setState(() {
                                              _searchQuery = '';
                                            });
                                          },
                                          icon: Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                            color: palette.subtitleColor,
                                          ),
                                        )
                                      : null,
                                  filled: true,
                                  fillColor: palette.glassFillGradient.first,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: BorderSide(
                                      color: palette.glassBorder,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: BorderSide(
                                      color: palette.glassBorder,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            MomGlassCard(
                              palette: palette,
                              borderRadius: 16,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              onTap: () {
                                setState(() {
                                  _newestFirst = !_newestFirst;
                                });
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.swap_vert_rounded,
                                    size: 18,
                                    color: palette.accentColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _newestFirst
                                        ? l10n.sortNewestFirst
                                        : l10n.sortOldestFirst,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: palette.titleColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Category Filter Dropdown
                        MomFilterDropdown<HealthRecordCategory?>(
                          palette: palette,
                          label: l10n.isTamil ? 'வகை' : 'Category',
                          value: _selectedCategory,
                          options: [
                            MomFilterOption<HealthRecordCategory?>(
                              value: null,
                              label: l10n.allCategoriesLabel,
                            ),
                            ...HealthRecordCategory.values.map(
                              (category) => MomFilterOption<HealthRecordCategory?>(
                                value: category,
                                label: healthRecordCategoryLabel(
                                  category,
                                  l10n.isTamil,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (next) =>
                              setState(() => _selectedCategory = next),
                        ),
                        const SizedBox(height: 16),

                        if (records.isEmpty)
                          MomGlassCard(
                            palette: palette,
                            borderRadius: 22,
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.description_outlined,
                                  size: 40,
                                  color: palette.accentColor,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  allRecords.isEmpty
                                      ? l10n.noRecordsYet
                                      : 'No matching records found',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.titleColor,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  allRecords.isEmpty
                                      ? 'Tap Add Record to store lab reports, scan summaries, or prescriptions locally for this session.'
                                      : 'Try adjusting your search query or category filter.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                                if (allRecords.isEmpty) ...[
                                  const SizedBox(height: 14),
                                  FilledButton.icon(
                                    onPressed: _openAddRecord,
                                    icon: const Icon(Icons.add_rounded),
                                    label: Text(l10n.addRecordLabel),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: palette.accentColor,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        else
                          ...records.map(
                            (record) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: MomGlassCard(
                                palette: palette,
                                borderRadius: 20,
                                padding: const EdgeInsets.all(16),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => HealthRecordDetailsScreen(
                                      recordId: record.id,
                                      repository: _navigationRepository,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        color: palette.badgeFill,
                                      ),
                                      child: Icon(
                                        healthRecordCategoryIcon(
                                          record.category,
                                        ),
                                        size: 20,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            record.title,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: palette.badgeFill,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    999,
                                                  ),
                                                ),
                                                child: Text(
                                                  healthRecordCategoryLabel(
                                                    record.category,
                                                    l10n.isTamil,
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: palette.accentColor,
                                                  ),
                                                ),
                                              ),
                                              Text(
                                                formatRecordDate(
                                                  record.recordDate,
                                                ),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: palette.subtitleColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (record
                                              .doctorOrHospital.isNotEmpty) ...[
                                            const SizedBox(height: 5),
                                            Text(
                                              record.doctorOrHospital,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: palette.subtitleColor,
                                              ),
                                            ),
                                          ],
                                          if (record.attachment != null) ...[
                                            const SizedBox(height: 6),
                                            Row(
                                              children: [
                                                Icon(
                                                  record.attachment!.isImage
                                                      ? Icons.image_outlined
                                                      : Icons
                                                          .picture_as_pdf_outlined,
                                                  size: 14,
                                                  color: palette.accentColor,
                                                ),
                                                const SizedBox(width: 4),
                                                Expanded(
                                                  child: Text(
                                                    '${record.attachment!.fileType.toUpperCase()} · ${record.attachment!.fileName}',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color:
                                                          palette.accentColor,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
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

/// Form screen to add or edit a local medical record with optional device image
/// or PDF attachment.
class AddEditHealthRecordScreen extends StatefulWidget {
  const AddEditHealthRecordScreen({
    super.key,
    this.existingRecord,
    this.repository,
  });

  final MedicalRecordItem? existingRecord;
  final HealthRecordRepository? repository;

  @override
  State<AddEditHealthRecordScreen> createState() =>
      _AddEditHealthRecordScreenState();
}

class _AddEditHealthRecordScreenState extends State<AddEditHealthRecordScreen> {
  final _formKey = GlobalKey<FormState>();
  final LocalHealthTrackingStore _store = LocalHealthTrackingStore.instance;
  final ImagePicker _imagePicker = ImagePicker();

  late final TextEditingController _titleController;
  late final TextEditingController _doctorController;
  late final TextEditingController _descriptionController;

  HealthRecordCategory? _selectedCategory;
  late DateTime _recordDate;
  RecordAttachment? _attachment;
  String? _attachmentError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingRecord;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _doctorController =
        TextEditingController(text: existing?.doctorOrHospital ?? '');
    _descriptionController =
        TextEditingController(text: existing?.description ?? '');
    _selectedCategory = existing?.category;
    _recordDate = existing?.recordDate ?? DateTime.now();
    _attachment = existing?.attachment;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _doctorController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final picked = await showIosCupertinoDatePicker(
      context: context,
      initialDate: _recordDate,
      minimumDate: DateTime(2015),
      maximumDate: DateTime.now().add(const Duration(days: 365)),
      surfaceColor: palette.scaffoldBackground,
      accentColor: palette.accentColor,
      textSecondaryColor: palette.subtitleColor,
      borderColor: palette.trackColor,
    );
    if (picked != null) {
      setState(() {
        _recordDate = picked;
      });
    }
  }

  Future<void> _pickImageAttachment() async {
    setState(() {
      _attachmentError = null;
    });
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;
      final ext = picked.name.split('.').last.toUpperCase();
      setState(() {
        _attachment = RecordAttachment(
          fileName: picked.name,
          fileType: ext.isEmpty ? 'IMAGE' : ext,
          localPath: picked.path,
        );
      });
    } catch (_) {
      setState(() {
        _attachmentError = 'Unable to open image gallery on this device.';
      });
    }
  }

  Future<void> _pickPdfAttachment() async {
    setState(() {
      _attachmentError = null;
    });
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (result.isEmpty) return;
      final file = result.first;
      setState(() {
        _attachment = RecordAttachment(
          fileName: file.name,
          fileType: 'PDF',
          localPath: file.path,
        );
      });
    } catch (_) {
      setState(() {
        _attachmentError = 'Unable to pick PDF file on this device.';
      });
    }
  }

  Future<void> _saveRecord() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final category = _selectedCategory!;
    final existing = widget.existingRecord;

    final record = (existing ??
            MedicalRecordItem(
              id: 'rec_${DateTime.now().microsecondsSinceEpoch}',
              title: '',
              category: category,
              recordDate: _recordDate,
            ))
        .copyWith(
          title: _titleController.text.trim(),
          category: category,
          recordDate: _recordDate,
          doctorOrHospital: _doctorController.text.trim(),
          description: _descriptionController.text.trim(),
          attachment: _attachment,
          clearAttachment: _attachment == null,
        );

    final useBackend = widget.repository != null ||
        Platform.environment['FLUTTER_TEST'] != 'true';
    try {
      final saved = useBackend
          ? existing == null
              ? await (widget.repository ?? BackendHealthRecordRepository())
                  .createRecord(record)
              : await (widget.repository ?? BackendHealthRecordRepository())
                  .updateRecord(record, clearAttachment: _attachment == null)
          : record;
      if (existing != null) {
        _store.updateMedicalRecord(saved);
      } else {
        _store.addMedicalRecord(saved);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to save health record: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);
    final isEditing = widget.existingRecord != null;

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          isEditing ? l10n.editRecordLabel : l10n.addRecordLabel,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
      ),
      body: MomThemedBackground(
        palette: palette,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: MomGlassCard(
                  palette: palette,
                  borderRadius: 24,
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _titleController,
                          style: TextStyle(color: palette.titleColor),
                          decoration: InputDecoration(
                            labelText: 'Record Title *',
                            hintText: 'e.g. Second Trimester Anatomy Scan',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter a record title.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<HealthRecordCategory>(
                          initialValue: _selectedCategory,
                          dropdownColor: palette.scaffoldBackground,
                          style: TextStyle(
                            color: palette.titleColor,
                            fontSize: 14.5,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Record Category *',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          items: HealthRecordCategory.values
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(
                                    healthRecordCategoryLabel(c, l10n.isTamil),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedCategory = value;
                            });
                          },
                          validator: (value) {
                            if (value == null) {
                              return 'Please select a record category.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: _pickDate,
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'Record Date',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              suffixIcon: Icon(
                                Icons.calendar_today_rounded,
                                size: 18,
                                color: palette.accentColor,
                              ),
                            ),
                            child: Text(
                              formatRecordDate(_recordDate),
                              style: TextStyle(
                                color: palette.titleColor,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _doctorController,
                          style: TextStyle(color: palette.titleColor),
                          decoration: InputDecoration(
                            labelText: 'Doctor / Hospital Name (Optional)',
                            hintText: 'e.g. Dr. Priya · Apollo Cradle',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _descriptionController,
                          maxLines: 3,
                          style: TextStyle(color: palette.titleColor),
                          decoration: InputDecoration(
                            labelText: 'Description / Notes (Optional)',
                            hintText: 'Add key findings or follow-up notes...',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Attachment Section (Device Image or PDF only — no URL)
                        Text(
                          'Attachment (Optional)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (_attachment == null)
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _pickImageAttachment,
                                icon: const Icon(Icons.image_outlined),
                                label: const Text('Select Image'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _pickPdfAttachment,
                                icon: const Icon(Icons.picture_as_pdf_outlined),
                                label: const Text('Select PDF'),
                              ),
                            ],
                          )
                        else
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: palette.badgeFill,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: palette.glassBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      _attachment!.isImage
                                          ? Icons.image_outlined
                                          : Icons.picture_as_pdf_outlined,
                                      color: palette.accentColor,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _attachment!.fileName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                          Text(
                                            'File Type: ${_attachment!.fileType.toUpperCase()}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: palette.subtitleColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    TextButton.icon(
                                      onPressed: _attachment!.isImage
                                          ? _pickImageAttachment
                                          : _pickPdfAttachment,
                                      icon: const Icon(
                                        Icons.swap_horiz_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Replace'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () {
                                        setState(() {
                                          _attachment = null;
                                        });
                                      },
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Remove'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        if (_attachmentError != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _attachmentError!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFFD9385A),
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        FilledButton(
                          onPressed: _saveRecord,
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accentColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            isEditing ? 'Update Record' : 'Save Record',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Details screen for a locally stored medical record, supporting edit and
/// delete with confirmation.
class HealthRecordDetailsScreen extends StatelessWidget {
  const HealthRecordDetailsScreen({
    super.key,
    required this.recordId,
    this.repository,
  });

  final String recordId;
  final HealthRecordRepository? repository;

  HealthRecordRepository get _effectiveRepository =>
      repository ?? BackendHealthRecordRepository();

  HealthRecordRepository? get _navigationRepository {
    if (repository != null || Platform.environment['FLUTTER_TEST'] != 'true') {
      return _effectiveRepository;
    }
    return null;
  }

  Future<void> _confirmDelete(
    BuildContext context,
    MomDashboardPalette palette,
    MedicalRecordItem record,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          'Delete Record?',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Remove "${record.title}" from this session\'s health records?',
          style: TextStyle(color: palette.subtitleColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: TextStyle(color: palette.subtitleColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(
                color: Color(0xFFD9385A),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      try {
        if (repository != null || Platform.environment['FLUTTER_TEST'] != 'true') {
          await _effectiveRepository.deleteRecord(record.id);
        }
        LocalHealthTrackingStore.instance.deleteMedicalRecord(record.id);
        if (context.mounted) Navigator.of(context).pop();
      } catch (error) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to delete health record: $error')),
        );
      }
    }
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
          l10n.recordDetailsLabel,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.titleColor,
          ),
        ),
      ),
      body: MomThemedBackground(
        palette: palette,
        child: SafeArea(
          child: AnimatedBuilder(
            animation: store,
            builder: (context, _) {
              MedicalRecordItem? record;
              for (final item in store.medicalRecords) {
                if (item.id == recordId) {
                  record = item;
                  break;
                }
              }

              if (record == null) {
                return Center(
                  child: Text(
                    'Record not found.',
                    style: TextStyle(color: palette.subtitleColor),
                  ),
                );
              }

              final current = record;
              return SingleChildScrollView(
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
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.badgeFill,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  healthRecordCategoryLabel(
                                    current.category,
                                    l10n.isTamil,
                                  ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: palette.accentColor,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                current.title,
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _DetailRow(
                                icon: Icons.calendar_today_rounded,
                                label: 'Date',
                                value: formatRecordDate(current.recordDate),
                                palette: palette,
                              ),
                              if (current.doctorOrHospital.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                _DetailRow(
                                  icon: Icons.local_hospital_outlined,
                                  label: 'Doctor / Hospital',
                                  value: current.doctorOrHospital,
                                  palette: palette,
                                ),
                              ],
                              if (current.description.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                Text(
                                  'Description',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: palette.titleColor,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  current.description,
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.45,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (current.attachment != null) ...[
                          const SizedBox(height: 14),
                          MomGlassCard(
                            palette: palette,
                            borderRadius: 22,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Attachment Preview',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: palette.titleColor,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _AttachmentPreviewBox(
                                  attachment: current.attachment!,
                                  palette: palette,
                                  recordId: current.id,
                                  repository: _navigationRepository,
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        _HealthRecordAIAnalysisCard(
                          record: current,
                          palette: palette,
                          repository: _effectiveRepository,
                          useBackend: repository != null ||
                              Platform.environment['FLUTTER_TEST'] != 'true',
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => AddEditHealthRecordScreen(
                                      existingRecord: current,
                                      repository: _navigationRepository,
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.edit_outlined),
                                label: Text(l10n.editRecordLabel),
                                style: FilledButton.styleFrom(
                                  backgroundColor: palette.accentColor,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 13,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    _confirmDelete(context, palette, current),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: Color(0xFFD9385A),
                                ),
                                label: Text(
                                  l10n.deleteRecordLabel,
                                  style: const TextStyle(
                                    color: Color(0xFFD9385A),
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 13,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _AiExplainRecordCard(
                          palette: palette,
                          recordId: current.id,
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

class _AiExplainRecordCard extends StatefulWidget {
  const _AiExplainRecordCard({
    required this.palette,
    required this.recordId,
  });

  final MomDashboardPalette palette;
  final String recordId;

  @override
  State<_AiExplainRecordCard> createState() => _AiExplainRecordCardState();
}

class _AiExplainRecordCardState extends State<_AiExplainRecordCard> {
  bool _loading = false;
  String? _explanation;
  String? _disclaimer;
  bool _usedAttachment = false;
  String? _error;

  Future<void> _explain() async {
    final isTamil = AppLocalizations.of(context).isTamil;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await AiChatApiClient().explainHealthRecord(
        recordId: widget.recordId,
        language: isTamil ? 'ta' : 'en',
      );
      if (!mounted) return;
      setState(() {
        _explanation = res['explanation'] as String? ?? '';
        _disclaimer = res['disclaimer'] as String?;
        _usedAttachment = res['used_attachment'] == true;
      });
    } on AiChatApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = isTamil
            ? 'இந்தப் பதிவை இப்போது விளக்க முடியவில்லை.'
            : 'Unable to explain this record right now.';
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
                  isTamil ? 'AI அறிக்கை விளக்கம்' : 'AI Report Explanation',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _loading ? null : _explain,
                icon: _loading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 16),
                label: Text(isTamil ? 'விளக்கு' : 'Explain'),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFFD9385A)),
            ),
          ],
          if (_explanation != null && _explanation!.isNotEmpty) ...[
            const SizedBox(height: 12),
            if (_usedAttachment)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.accentColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isTamil
                          ? 'இணைக்கப்பட்ட கோப்பு பகுப்பாய்வு செய்யப்பட்டது'
                          : 'Analyzed attached file',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: palette.accentColor,
                      ),
                    ),
                  ),
                ),
              ),
            MomAiResponseView(
              content: _explanation!,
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.palette,
  });

  final IconData icon;
  final String label;
  final String value;
  final MomDashboardPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: palette.accentColor),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: palette.titleColor,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              color: palette.subtitleColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _AttachmentPreviewBox extends StatefulWidget {
  const _AttachmentPreviewBox({
    required this.attachment,
    required this.palette,
    required this.recordId,
    this.repository,
  });

  final RecordAttachment attachment;
  final MomDashboardPalette palette;
  final String recordId;
  final HealthRecordRepository? repository;

  @override
  State<_AttachmentPreviewBox> createState() => _AttachmentPreviewBoxState();
}

class _AttachmentPreviewBoxState extends State<_AttachmentPreviewBox> {
  @override
  void dispose() {
    final bytes=_downloadedBytes;
    if(bytes!=null){
      if(widget.attachment.isImage) MemoryImage(bytes).evict();
      bytes.fillRange(0,bytes.length,0);
    }
    super.dispose();
  }

  Uint8List? _downloadedBytes;
  bool _isDownloading = false;
  String? _downloadError;

  @override
  void initState() {
    super.initState();
    if (widget.attachment.isRemote && widget.repository != null) {
      _download();
    }
  }

  Future<void> _download() async {
    setState(() {
      _isDownloading = true;
      _downloadError = null;
    });
    try {
      final repository = widget.repository;
      if (repository == null) {
        throw StateError('Attachment repository is not configured.');
      }
      final bytes = await repository.downloadAttachment(widget.recordId);
      if (!mounted) {
        bytes.fillRange(0,bytes.length,0);
        return;
      }
      setState(() {
        _downloadedBytes = bytes;
        _isDownloading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _downloadError = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final attachment = widget.attachment;
    final palette = widget.palette;
    final imageBytes = _downloadedBytes ?? attachment.bytes;
    final hasImageBytes = imageBytes != null && attachment.isImage;
    final hasImageFile = _downloadedBytes == null &&
        attachment.localPath != null &&
        attachment.isImage &&
        File(attachment.localPath!).existsSync();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (imageBytes != null && !attachment.isImage) PrivatePdf(imageBytes)
        else if (imageBytes != null && attachment.isImage)
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(
              imageBytes,
              height: 180,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          )
        else if (hasImageFile)
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.file(
              File(attachment.localPath!),
              height: 180,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.badgeFill,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(
                  attachment.isImage
                      ? Icons.image_outlined
                      : Icons.picture_as_pdf_outlined,
                  size: 28,
                  color: palette.accentColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        attachment.fileName,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: palette.titleColor,
                        ),
                      ),
                      Text(
                        _isDownloading
                            ? 'Downloading securely…'
                            : attachment.isRemote
                                ? 'Private attachment (authenticated download)'
                                : '${attachment.fileType.toUpperCase()} document (stored locally in session)',
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.subtitleColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (hasImageBytes || hasImageFile) ...[
          const SizedBox(height: 8),
          Text(
            '${attachment.fileType.toUpperCase()} · ${attachment.fileName}',
            style: TextStyle(
              fontSize: 12,
              color: palette.subtitleColor,
            ),
          ),
        ],
        if (_downloadError != null) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _download,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Retry secure download'),
          ),
        ],
      ],
    );
  }
}

class _HealthRecordAIAnalysisCard extends StatefulWidget {
  const _HealthRecordAIAnalysisCard({
    required this.record,
    required this.palette,
    required this.repository,
    required this.useBackend,
  });

  final MedicalRecordItem record;
  final MomDashboardPalette palette;
  final HealthRecordRepository repository;
  final bool useBackend;

  @override
  State<_HealthRecordAIAnalysisCard> createState() =>
      _HealthRecordAIAnalysisCardState();
}

class _HealthRecordAIAnalysisCardState
    extends State<_HealthRecordAIAnalysisCard> {
  bool _loading = false;
  String? _selectedLanguage;
  final Set<String> _savedQuestions = <String>{};
  final Set<String> _syncingVitals = <String>{};
  final Set<String> _syncedVitals = <String>{};
  final Set<String> _addedAppointments = <String>{};
  final Set<String> _addedReminders = <String>{};

  Future<void> _addFollowUpAppointment(
    HealthRecordFollowUpDate followUp,
    bool isTamil,
  ) async {
    final key = '${followUp.date.toIso8601String()}_${followUp.label}';
    if (_addedAppointments.contains(key)) return;
    final messenger = ScaffoldMessenger.of(context);
    final scheduled = DateTime(
      followUp.date.year,
      followUp.date.month,
      followUp.date.day,
      10,
      0,
    );
    final item = AppointmentItem(
      id: 'appt_${DateTime.now().microsecondsSinceEpoch}',
      doctorName: widget.record.doctorOrHospital.trim().isNotEmpty
          ? widget.record.doctorOrHospital.trim()
          : followUp.label,
      hospitalName: '',
      dateTime: scheduled,
      type: AppointmentType.regularCheckup,
      notes: '${followUp.label} (from ${widget.record.title})',
    );
    try {
      await AppointmentRepository.shared.save(item, create: true);
      if (!mounted) return;
      setState(() => _addedAppointments.add(key));
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            isTamil
                ? 'சந்திப்பு சேர்க்கப்பட்டது!'
                : 'Follow-up appointment added!',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            isTamil
                ? 'சந்திப்பு சேர்க்க முடியவில்லை.'
                : 'Could not add appointment right now.',
          ),
        ),
      );
    }
  }

  Future<void> _addMedicationReminder(String medName, bool isTamil) async {
    if (_addedReminders.contains(medName)) return;
    final messenger = ScaffoldMessenger.of(context);
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final remindAt = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 9, 0);
    final reminder = StandaloneReminder(
      id: 'rem_${DateTime.now().microsecondsSinceEpoch}',
      title: medName,
      note: 'From report: ${widget.record.title}',
      remindAt: remindAt,
      completed: false,
    );
    try {
      await StandaloneReminderRepository().create(reminder);
      if (!mounted) return;
      setState(() => _addedReminders.add(medName));
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            isTamil
                ? '$medName நினைவூட்டல் அமைக்கப்பட்டது (நாளை 9:00 AM).'
                : 'Reminder set for $medName (tomorrow 9:00 AM).',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            isTamil
                ? 'நினைவூட்டல் அமைக்க முடியவில்லை.'
                : 'Could not set reminder right now.',
          ),
        ),
      );
    }
  }

  VitalKind? _matchVitalKind(String label) {
    final normalized = label.toLowerCase().trim();
    if (normalized.contains('blood pressure') || normalized == 'bp') {
      return VitalKind.bloodPressure;
    }
    if (normalized.contains('weight')) {
      return VitalKind.weight;
    }
    if (normalized.contains('blood sugar') ||
        normalized.contains('glucose') ||
        normalized == 'fbs' ||
        normalized == 'rbs') {
      return VitalKind.bloodSugar;
    }
    if ((normalized.contains('heart rate') && !normalized.contains('fetal')) ||
        normalized == 'pulse' ||
        normalized == 'hr') {
      return VitalKind.heartRate;
    }
    if (normalized.contains('temperature') || normalized == 'temp') {
      return VitalKind.temperature;
    }
    return null;
  }

  String _normalizeVitalValue(VitalKind kind, String rawValue) {
    final cleaned = rawValue.trim();
    if (kind == VitalKind.bloodPressure) {
      final m = RegExp(r'(\d{2,3})\s*/\s*(\d{2,3})').firstMatch(cleaned);
      if (m == null) return '';
      return '${m.group(1)}/${m.group(2)}';
    }
    final m = RegExp(r'\d+(?:\.\d+)?').firstMatch(cleaned);
    return m?.group(0) ?? '';
  }

  String _defaultVitalUnit(VitalKind kind, String rawUnit) {
    final unit = rawUnit.trim();
    if (unit.isNotEmpty) return unit;
    return switch (kind) {
      VitalKind.weight => 'kg',
      VitalKind.bloodPressure => 'mmHg',
      VitalKind.bloodSugar => 'mg/dL',
      VitalKind.heartRate => 'bpm',
      VitalKind.temperature => '°C',
      VitalKind.other => '',
    };
  }

  bool _isOlderThanLatestLog(VitalKind kind) {
    final reportDate = DateTime(
      widget.record.recordDate.year,
      widget.record.recordDate.month,
      widget.record.recordDate.day,
    );
    VitalReadingEntry? latest;
    for (final entry in LocalHealthTrackingStore.instance.vitalReadings) {
      if (entry.kind != kind) continue;
      if (latest == null || entry.recordedAt.isAfter(latest.recordedAt)) {
        latest = entry;
      }
    }
    if (latest == null) return false;
    final latestDate = DateTime(
      latest.recordedAt.year,
      latest.recordedAt.month,
      latest.recordedAt.day,
    );
    return reportDate.isBefore(latestDate);
  }

  bool _isAlreadyLoggedFromReport(VitalKind kind, String value) {
    final tag = '[rec:${widget.record.id}]';
    return LocalHealthTrackingStore.instance.vitalReadings.any(
      (entry) =>
          entry.kind == kind &&
          entry.value.trim() == value.trim() &&
          entry.notes.contains(tag),
    );
  }

  Future<void> _syncVitalToTracker(
    HealthRecordExtractedValue kv,
    VitalKind kind,
    String normalizedValue,
    bool isTamil,
  ) async {
    final key = '${kind.name}_$normalizedValue';
    if (_syncingVitals.contains(key)) return;
    setState(() => _syncingVitals.add(key));
    final unit = _defaultVitalUnit(kind, kv.unit);
    final payload = VitalPayload(
      kind: kind,
      value: normalizedValue,
      unit: unit,
      recordedAt: widget.record.recordDate,
      notes: 'From report: ${widget.record.title} [rec:${widget.record.id}]',
    );
    try {
      VitalReadingEntry saved;
      if (widget.useBackend) {
        saved = await BackendVitalsRepository().createVital(payload);
      } else {
        saved = VitalReadingEntry(
          id: 'vital_${DateTime.now().microsecondsSinceEpoch}',
          kind: kind,
          value: normalizedValue,
          unit: unit,
          recordedAt: widget.record.recordDate,
          notes: payload.notes,
        );
      }
      LocalHealthTrackingStore.instance.addVitalReading(saved);
      if (!mounted) return;
      setState(() => _syncedVitals.add(key));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isTamil
                ? '${kv.label} Health Tracker இல் சேர்க்கப்பட்டது.'
                : 'Added ${kv.label} to Health Tracker.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to sync vital: $error')),
      );
    } finally {
      if (mounted) setState(() => _syncingVitals.remove(key));
    }
  }

  String _activeLanguage(BuildContext context) {
    return _selectedLanguage ??
        widget.record.aiAnalysis?.language ??
        (AppLocalizations.of(context).isTamil ? 'ta' : 'en');
  }

  Future<void> _runAnalysis({bool force = false, String? language}) async {
    final targetLang = language ?? _activeLanguage(context);
    setState(() {
      _selectedLanguage = targetLang;
      _loading = true;
    });
    try {
      if (!widget.useBackend) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('AI report analysis requires an active backend connection.'),
          ),
        );
        return;
      }
      final updated = await widget.repository.analyzeRecord(
        widget.record.id,
        language: targetLang,
        force: force,
      );
      LocalHealthTrackingStore.instance.updateMedicalRecord(updated);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to analyze report: $error')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openAskAiAboutTerm(HealthRecordExtractedValue kv, String language) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ExplainTermSheet(
        palette: widget.palette,
        term: kv.label,
        valueText: kv.unit.isEmpty ? kv.value : '${kv.value} ${kv.unit}',
        language: language,
      ),
    );
  }

  void _saveDoctorQuestion(String question, bool isTamil) {
    final trimmed = question.trim();
    if (trimmed.isEmpty || _savedQuestions.contains(trimmed)) return;
    LocalHealthTrackingStore.instance.addDoctorQuestion(trimmed);
    setState(() => _savedQuestions.add(trimmed));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isTamil
              ? 'மருத்துவர் கேள்விகள் பட்டியலில் சேமிக்கப்பட்டது.'
              : 'Saved to Doctor Questions.',
        ),
      ),
    );
  }

  Widget _buildSectionBlock({
    required String title,
    required Widget child,
    required MomDashboardPalette palette,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.white.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: palette.accentColor.withValues(alpha: isDark ? 0.18 : 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12.8,
              fontWeight: FontWeight.w700,
              color: palette.titleColor,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final activeLang = _activeLanguage(context);
    final isTamil = activeLang == 'ta';
    final analysis = widget.record.aiAnalysis;
    final canAnalyze = widget.record.attachment != null ||
        widget.record.description.trim().isNotEmpty;

    return MomGlassCard(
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
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: palette.accentColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isTamil ? 'AI அறிக்கை சுருக்கம்' : 'AI Report Summary',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    Text(
                      isTamil
                          ? 'எளிய விளக்கம் · மருத்துவர் கேள்விகள்'
                          : 'Plain-language summary & doctor questions',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (analysis != null && !_loading)
                IconButton(
                  tooltip: isTamil ? 'மீண்டும் பகுப்பாய்வு' : 'Re-analyze',
                  onPressed: () => _runAnalysis(force: true, language: activeLang),
                  icon: Icon(
                    Icons.refresh_rounded,
                    size: 20,
                    color: palette.accentColor,
                  ),
                ),
            ],
          ),
          if (canAnalyze) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  isTamil ? 'மொழி:' : 'Language:',
                  style: TextStyle(
                    fontSize: 11.8,
                    fontWeight: FontWeight.w600,
                    color: palette.subtitleColor,
                  ),
                ),
                const SizedBox(width: 8),
                _LangChip(
                  label: 'English',
                  selected: activeLang == 'en',
                  palette: palette,
                  onTap: _loading
                      ? null
                      : () {
                          if (activeLang != 'en' && analysis != null) {
                            _runAnalysis(language: 'en');
                          } else {
                            setState(() => _selectedLanguage = 'en');
                          }
                        },
                ),
                const SizedBox(width: 6),
                _LangChip(
                  label: 'தமிழ்',
                  selected: activeLang == 'ta',
                  palette: palette,
                  onTap: _loading
                      ? null
                      : () {
                          if (activeLang != 'ta' && analysis != null) {
                            _runAnalysis(language: 'ta');
                          } else {
                            setState(() => _selectedLanguage = 'ta');
                          }
                        },
                ),
              ],
            ),
          ],
          if (_loading) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: palette.accentColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isTamil
                        ? 'அறிக்கையைப் படித்து சுருக்கம் தயாரிக்கிறது...'
                        : 'Reading report and preparing summary...',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: palette.subtitleColor,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (analysis == null) ...[
            const SizedBox(height: 12),
            Text(
              canAnalyze
                  ? (isTamil
                      ? 'முக்கிய அளவுகள், மருத்துவரிடம் கேட்க வேண்டிய குறிப்புகள் மற்றும் கேள்விகளை AI உதவியுடன் பெறுங்கள்.'
                      : 'Extract key values, items to discuss, and suggested questions for your next doctor visit.')
                  : (isTamil
                      ? 'பகுப்பாய்வு செய்ய அறிக்கை கோப்பு அல்லது குறிப்புகளைச் சேர்க்கவும்.'
                      : 'Attach a report file or add description notes to enable AI analysis.'),
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: palette.subtitleColor,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: canAnalyze ? () => _runAnalysis() : null,
              icon: const Icon(Icons.auto_awesome_rounded, size: 17),
              label: Text(
                isTamil ? 'AI மூலம் பகுப்பாய்வு செய்' : 'Analyze with AI',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: palette.accentColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ] else ...[
            if (analysis.hasUrgentWarning) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFD9385A).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFD9385A).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: Color(0xFFD9385A),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isTamil
                            ? 'முக்கிய கவனம் தேவை: உடனடியாக உங்கள் மருத்துவரைத் தொடர்பு கொள்ளவும்.'
                            : 'Important attention noted — please contact your doctor promptly.',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFD9385A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            _buildSectionBlock(
              palette: palette,
              title: isTamil
                  ? 'உங்கள் அறிக்கையைப் புரிந்துகொள்ளுதல்'
                  : 'Understanding your report',
              child: MomAiMarkdownBody(
                data: analysis.summary,
                textColor: palette.titleColor,
                subtitleColor: palette.subtitleColor,
                accentColor: palette.accentColor,
                baseFontSize: 13.5,
              ),
            ),
            if (analysis.keyValues.isNotEmpty) ...[
              const SizedBox(height: 10),
              _buildSectionBlock(
                palette: palette,
                title: isTamil
                    ? 'முக்கிய அளவுகள் மற்றும் அவற்றின் பொருள்'
                    : 'Key measurements and their meanings',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: List.generate(analysis.keyValues.length, (i) {
                    final kv = analysis.keyValues[i];
                    final valueText =
                        kv.unit.isEmpty ? kv.value : '${kv.value} ${kv.unit}';
                    final isDark =
                        Theme.of(context).brightness == Brightness.dark;
                    return Container(
                      margin: EdgeInsets.only(
                        bottom: i == analysis.keyValues.length - 1 ? 0 : 8,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: palette.accentColor
                            .withValues(alpha: isDark ? 0.12 : 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: palette.accentColor
                              .withValues(alpha: isDark ? 0.24 : 0.16),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    style: TextStyle(
                                      fontSize: 12.6,
                                      color: palette.titleColor,
                                      height: 1.3,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: '${kv.label}: ',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      TextSpan(
                                        text: valueText,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: palette.accentColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton.icon(
                                onPressed: () =>
                                    _openAskAiAboutTerm(kv, activeLang),
                                icon: Icon(
                                  Icons.help_outline_rounded,
                                  size: 14,
                                  color: palette.accentColor,
                                ),
                                label: Text(
                                  isTamil ? 'விளக்கு' : 'Ask AI',
                                  style: TextStyle(
                                    fontSize: 11.2,
                                    fontWeight: FontWeight.w700,
                                    color: palette.accentColor,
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
                          ),
                          if (kv.meaning.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              kv.meaning.trim(),
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.38,
                                color: palette.subtitleColor,
                              ),
                            ),
                          ],
                          Builder(
                            builder: (context) {
                              final matchedKind = _matchVitalKind(kv.label);
                              if (matchedKind == null) {
                                return const SizedBox.shrink();
                              }
                              final normalizedValue =
                                  _normalizeVitalValue(matchedKind, kv.value);
                              if (normalizedValue.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              final syncKey =
                                  '${matchedKind.name}_$normalizedValue';
                              final alreadySynced =
                                  _syncedVitals.contains(syncKey) ||
                                      _isAlreadyLoggedFromReport(
                                        matchedKind,
                                        normalizedValue,
                                      );
                              final isOlder =
                                  _isOlderThanLatestLog(matchedKind);
                              final isSyncing =
                                  _syncingVitals.contains(syncKey);

                              if (alreadySynced) {
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.check_circle_rounded,
                                        size: 14,
                                        color: palette.accentColor,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        isTamil
                                            ? 'Health Tracker இல் சேர்க்கப்பட்டது'
                                            : 'Synced to Health Tracker',
                                        style: TextStyle(
                                          fontSize: 11.4,
                                          fontWeight: FontWeight.w600,
                                          color: palette.accentColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }
                              if (isOlder) {
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    isTamil
                                        ? 'இதைவிட புதிய பதிவு Tracker இல் ஏற்கனவே உள்ளது.'
                                        : 'Newer reading already logged in Tracker.',
                                    style: TextStyle(
                                      fontSize: 11.2,
                                      fontStyle: FontStyle.italic,
                                      color: palette.subtitleColor,
                                    ),
                                  ),
                                );
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: OutlinedButton.icon(
                                    onPressed: isSyncing
                                        ? null
                                        : () => _syncVitalToTracker(
                                              kv,
                                              matchedKind,
                                              normalizedValue,
                                              isTamil,
                                            ),
                                    icon: isSyncing
                                        ? const SizedBox(
                                            width: 12,
                                            height: 12,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : Icon(
                                            Icons.sync_rounded,
                                            size: 14,
                                            color: palette.accentColor,
                                          ),
                                    label: Text(
                                      isTamil
                                          ? 'Tracker இல் சேர்'
                                          : 'Add to Health Tracker',
                                      style: TextStyle(
                                        fontSize: 11.4,
                                        fontWeight: FontWeight.w700,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      side: BorderSide(
                                        color: palette.accentColor
                                            .withValues(alpha: 0.35),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
            if (analysis.flagsToDiscuss.isNotEmpty) ...[
              const SizedBox(height: 10),
              _buildSectionBlock(
                palette: palette,
                title: isTamil
                    ? 'முக்கிய முடிவுகள் மற்றும் விவாதிக்க வேண்டியவை'
                    : 'Screening results or important findings',
                child: MomAiMarkdownBody(
                  data: analysis.flagsToDiscuss
                      .map((flag) => '- $flag')
                      .join('\n'),
                  textColor: palette.titleColor,
                  subtitleColor: palette.subtitleColor,
                  accentColor: palette.accentColor,
                  baseFontSize: 13,
                ),
              ),
            ],
            if (analysis.suggestedQuestions.isNotEmpty) ...[
              const SizedBox(height: 10),
              _buildSectionBlock(
                palette: palette,
                title: isTamil
                    ? 'மருத்துவரிடம் கேட்க வேண்டிய கேள்விகள்'
                    : 'Questions to ask your doctor',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: List.generate(analysis.suggestedQuestions.length, (i) {
                    final question = analysis.suggestedQuestions[i];
                    final isSaved = _savedQuestions.contains(question.trim());
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom:
                            i == analysis.suggestedQuestions.length - 1 ? 0 : 8,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 22),
                            child: Text(
                              '${i + 1}.',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: palette.accentColor,
                                height: 1.42,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: MomAiMarkdownBody(
                              data: question,
                              textColor: palette.titleColor,
                              subtitleColor: palette.subtitleColor,
                              accentColor: palette.accentColor,
                              baseFontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: isSaved
                                ? null
                                : () => _saveDoctorQuestion(question, isTamil),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              isSaved
                                  ? (isTamil ? 'சேமிக்கப்பட்டது' : 'Saved')
                                  : (isTamil ? 'சேமி' : 'Save'),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isSaved
                                    ? palette.subtitleColor
                                    : palette.accentColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
            if (analysis.followUpDates
                    .any((d) => !d.date.isBefore(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day))) ||
                analysis.mentionedMedications.isNotEmpty) ...[
              const SizedBox(height: 10),
              _buildSectionBlock(
                palette: palette,
                title: isTamil
                    ? 'அறிக்கையிலிருந்து விரைவுச் செயல்கள்'
                    : 'Quick actions from report',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final followUp in analysis.followUpDates.where(
                      (d) => !d.date.isBefore(
                        DateTime(
                          DateTime.now().year,
                          DateTime.now().month,
                          DateTime.now().day,
                        ),
                      ),
                    ))
                      Builder(
                        builder: (ctx) {
                          final key =
                              '${followUp.date.toIso8601String()}_${followUp.label}';
                          final added = _addedAppointments.contains(key);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.event_available_rounded,
                                  size: 16,
                                  color: palette.accentColor,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${followUp.label} · ${MaterialLocalizations.of(ctx).formatShortDate(followUp.date)}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: palette.titleColor,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: added
                                      ? null
                                      : () => _addFollowUpAppointment(
                                            followUp,
                                            isTamil,
                                          ),
                                  child: Text(
                                    added
                                        ? (isTamil ? 'சேர்க்கப்பட்டது' : 'Added')
                                        : (isTamil ? '+ சந்திப்பு' : '+ Appt'),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: added
                                          ? palette.subtitleColor
                                          : palette.accentColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    for (final med in analysis.mentionedMedications)
                      Builder(
                        builder: (_) {
                          final added = _addedReminders.contains(med);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.medication_outlined,
                                  size: 16,
                                  color: palette.accentColor,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    med,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: palette.titleColor,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: added
                                      ? null
                                      : () => _addMedicationReminder(
                                            med,
                                            isTamil,
                                          ),
                                  child: Text(
                                    added
                                        ? (isTamil ? 'அமைக்கப்பட்டது' : 'Set')
                                        : (isTamil ? '+ நினைவூட்டல்' : '+ Remind'),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: added
                                          ? palette.subtitleColor
                                          : palette.accentColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ],
            if (analysis.disclaimer.isNotEmpty) ...[
              const SizedBox(height: 12),
              MomAiDisclaimerBox(
                text: analysis.disclaimer,
                textColor: palette.subtitleColor,
                accentColor: palette.accentColor,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _LangChip extends StatelessWidget {
  const _LangChip({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final MomDashboardPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected
              ? palette.accentColor
              : palette.accentColor.withValues(alpha: isDark ? 0.12 : 0.07),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.4,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : palette.titleColor,
          ),
        ),
      ),
    );
  }
}

class _ExplainTermSheet extends StatefulWidget {
  const _ExplainTermSheet({
    required this.palette,
    required this.term,
    required this.valueText,
    required this.language,
  });

  final MomDashboardPalette palette;
  final String term;
  final String valueText;
  final String language;

  @override
  State<_ExplainTermSheet> createState() => _ExplainTermSheetState();
}

class _ExplainTermSheetState extends State<_ExplainTermSheet> {
  bool _loading = true;
  String? _reply;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchExplanation();
  }

  Future<void> _fetchExplanation() async {
    final isTamil = widget.language == 'ta';
    setState(() {
      _loading = true;
      _error = null;
    });
    final prompt = isTamil
        ? 'கர்ப்ப கால மருத்துவ அறிக்கையில் "${widget.term}" (மதிப்பு: ${widget.valueText}) என்றால் என்ன என்பதை சாதாரண பெற்றோருக்குப் புரியும் வகையில் எளிமையாக விளக்கவும். நோயறிதல் அல்லது மருந்து பரிந்துரை வேண்டாம்.'
        : 'In simple language for an expectant parent, explain what "${widget.term}" (recorded value: ${widget.valueText}) means on a pregnancy medical report, why doctors check it, and 1-2 short questions to ask the doctor. Do not diagnose or prescribe.';
    try {
      final res = await AiChatApiClient().sendMessage(
        message: prompt,
        language: isTamil ? 'ta' : 'en',
      );
      if (!mounted) return;
      final assistantMsg = res['assistant_message'];
      final content = assistantMsg is Map<String, dynamic>
          ? (assistantMsg['content'] as String? ?? '')
          : '';
      setState(() => _reply = content.trim());
    } on AiChatApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = isTamil
            ? 'இப்போது விளக்கத்தைப் பெற முடியவில்லை.'
            : 'Unable to load explanation right now.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final isTamil = widget.language == 'ta';
    return SafeArea(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.72,
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        decoration: BoxDecoration(
          color: palette.scaffoldBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.subtitleColor.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: palette.accentColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${widget.term} (${widget.valueText})',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: palette.subtitleColor),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: palette.accentColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        isTamil
                            ? 'எளிய விளக்கம் தயாராகிறது...'
                            : 'Preparing simple explanation...',
                        style: TextStyle(color: palette.subtitleColor),
                      ),
                    ],
                  ),
                )
              else if (_error != null) ...[
                Text(
                  _error!,
                  style: const TextStyle(color: Color(0xFFD9385A)),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _fetchExplanation,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(isTamil ? 'மீண்டும் முயற்சி' : 'Retry'),
                  ),
                ),
              ] else if (_reply != null && _reply!.isNotEmpty)
                MomAiResponseView(
                  content: _reply!,
                  disclaimer: isTamil
                      ? 'கல்வி விளக்கம் மட்டுமே — நோயறிதல் அல்ல. உங்கள் மருத்துவருடன் சரிபார்க்கவும்.'
                      : 'Educational explanation only — not a diagnosis. Always review with your doctor.',
                  textColor: palette.titleColor,
                  subtitleColor: palette.subtitleColor,
                  accentColor: palette.accentColor,
                  baseFontSize: 13.5,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
