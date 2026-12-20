import 'private_pdf.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/network/ai_chat_api_client.dart';
import '../../authentication/auth_controller.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import '../home/widgets/mom_filter_dropdown.dart';
import 'health_tracking_store.dart';
import 'health_repositories.dart';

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
    final picked = await showDatePicker(
      context: context,
      initialDate: _recordDate,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 365)),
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
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: palette.backgroundGradient,
          ),
        ),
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
            const SizedBox(height: 10),
            if (_usedAttachment)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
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
            Text(
              _explanation!,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: palette.titleColor,
              ),
            ),
            if (_disclaimer != null) ...[
              const SizedBox(height: 8),
              Text(
                _disclaimer!,
                style: TextStyle(fontSize: 11.5, color: palette.subtitleColor),
              ),
            ],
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
