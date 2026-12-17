import 'dart:ui' as ui;

import '../../../core/network/authenticated_api_client.dart';
import '../../authentication/auth_controller.dart';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../health/health_records_screen.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'memories_checklist_store.dart';

String memoryCategoryLabel(MemoryCategory category, bool isTamil) {
  return switch (category) {
    MemoryCategory.pregnancyMilestone =>
      isTamil ? 'கர்ப்பகால மைல்கல்' : 'Pregnancy Milestone',
    MemoryCategory.babyMovement => isTamil ? 'குழந்தை அசைவு' : 'Baby Movement',
    MemoryCategory.doctorVisit =>
      isTamil ? 'மருத்துவர் சந்திப்பு' : 'Doctor Visit',
    MemoryCategory.specialMoment =>
      isTamil ? 'சிறப்பு தருணம்' : 'Special Moment',
    MemoryCategory.personalJournal =>
      isTamil ? 'தனிப்பட்ட நாட்குறிப்பு' : 'Personal Journal',
    MemoryCategory.other => isTamil ? 'மற்றவை' : 'Other',
  };
}

String _formatMonthYear(DateTime dt) {
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${months[dt.month - 1]} ${dt.year}';
}

/// Dedicated Pregnancy Memories timeline screen grouped by month.
class PregnancyMemoriesScreen extends StatefulWidget {
  const PregnancyMemoriesScreen({super.key});

  @override
  State<PregnancyMemoriesScreen> createState() =>
      _PregnancyMemoriesScreenState();
}

class _PregnancyMemoriesScreenState extends State<PregnancyMemoriesScreen> {
  final LocalMemoriesChecklistStore _store =
      LocalMemoriesChecklistStore.instance;
  final TextEditingController _searchController = TextEditingController();

  MemoryCategory? _selectedCategory;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<PregnancyMemoryItem> _filtered(List<PregnancyMemoryItem> all) {
    final query = _searchQuery.trim().toLowerCase();
    final list = all.where((m) {
      if (_selectedCategory != null && m.category != _selectedCategory) {
        return false;
      }
      if (query.isEmpty) return true;
      return m.title.toLowerCase().contains(query) ||
          m.description.toLowerCase().contains(query);
    }).toList()..sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  void _openAddMemory() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AddEditMemoryScreen()),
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
          l10n.pregnancyMemoriesTitle,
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
              onPressed: _openAddMemory,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.addMemoryLabel),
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
              final all = _store.memories;
              final filtered = _filtered(all);

              // Group chronologically by Month Year
              final grouped = <String, List<PregnancyMemoryItem>>{};
              for (final item in filtered) {
                final key = _formatMonthYear(item.date);
                grouped.putIfAbsent(key, () => []).add(item);
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                                  Icons.auto_stories_rounded,
                                  color: palette.accentColor,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Total Memories: ${all.length}',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      all.isEmpty
                                          ? 'Add a photo or write about a special moment'
                                          : 'Latest: ${all.first.title} (${formatRecordDate(all.first.date)})',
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

                        TextField(
                          controller: _searchController,
                          onChanged: (v) => setState(() => _searchQuery = v),
                          decoration: InputDecoration(
                            hintText: l10n.searchMemoriesHint,
                            prefixIcon: const Icon(Icons.search_rounded),
                            filled: true,
                            fillColor: palette.glassFillGradient.first,
                            isDense: true,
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
                        const SizedBox(height: 10),

                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(l10n.allCategoriesLabel),
                                  selected: _selectedCategory == null,
                                  onSelected: (_) =>
                                      setState(() => _selectedCategory = null),
                                  selectedColor: palette.accentColor.withValues(
                                    alpha: 0.18,
                                  ),
                                ),
                              ),
                              ...MemoryCategory.values.map((cat) {
                                final selected = _selectedCategory == cat;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(
                                      memoryCategoryLabel(cat, l10n.isTamil),
                                    ),
                                    selected: selected,
                                    onSelected: (_) => setState(
                                      () => _selectedCategory = selected
                                          ? null
                                          : cat,
                                    ),
                                    selectedColor: palette.accentColor
                                        .withValues(alpha: 0.18),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        if (filtered.isEmpty)
                          MomGlassCard(
                            palette: palette,
                            borderRadius: 24,
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.photo_library_outlined,
                                  size: 40,
                                  color: palette.accentColor,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  all.isEmpty
                                      ? l10n.noMemoriesYet
                                      : 'No matching memories found',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.titleColor,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  all.isEmpty
                                      ? 'Tap Add Memory to record milestones, baby movements, or special moments with optional photos.'
                                      : 'Try adjusting your search or category filter.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                                if (all.isEmpty) ...[
                                  const SizedBox(height: 14),
                                  FilledButton.icon(
                                    onPressed: _openAddMemory,
                                    icon: const Icon(Icons.add_rounded),
                                    label: Text(l10n.addMemoryLabel),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: palette.accentColor,
                                      foregroundColor: Colors.white,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        else
                          ...grouped.entries.map(
                            (entry) => Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text(
                                    entry.key,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: palette.titleColor,
                                    ),
                                  ),
                                ),
                                ...entry.value.map(
                                  (memory) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: MomGlassCard(
                                      palette: palette,
                                      borderRadius: 20,
                                      padding: const EdgeInsets.all(16),
                                      onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => MemoryDetailsScreen(
                                            memoryId: memory.id,
                                          ),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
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
                                                  memoryCategoryLabel(
                                                    memory.category,
                                                    l10n.isTamil,
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: palette.accentColor,
                                                  ),
                                                ),
                                              ),
                                              const Spacer(),
                                              Text(
                                                formatRecordDate(memory.date),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: palette.subtitleColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            memory.title,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                          if (memory
                                              .description
                                              .isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              memory.description,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: palette.subtitleColor,
                                              ),
                                            ),
                                          ],
                                          if (memory.photos.isNotEmpty) ...[
                                            const SizedBox(height: 10),
                                            SizedBox(
                                              height: 64,
                                              child: ListView.separated(
                                                scrollDirection:
                                                    Axis.horizontal,
                                                itemCount: memory.photos.length,
                                                separatorBuilder: (_, _) =>
                                                    const SizedBox(width: 8),
                                                itemBuilder: (context, idx) =>
                                                    _MemoryPhotoThumbnail(
                                                      photo: memory.photos[idx],
                                                      palette: palette,
                                                      size: 64,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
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

/// Form screen to create or edit a Pregnancy Memory with device gallery photos.
class AddEditMemoryScreen extends StatefulWidget {
  const AddEditMemoryScreen({super.key, this.existingMemory});

  final PregnancyMemoryItem? existingMemory;

  @override
  State<AddEditMemoryScreen> createState() => _AddEditMemoryScreenState();
}

class _AddEditMemoryScreenState extends State<AddEditMemoryScreen> {
  final _formKey = GlobalKey<FormState>();
  final LocalMemoriesChecklistStore _store =
      LocalMemoriesChecklistStore.instance;
  final ImagePicker _picker = ImagePicker();

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late DateTime _selectedDate;
  late MemoryCategory _selectedCategory;
  late List<MemoryPhoto> _photos;
  String? _photoError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingMemory;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _selectedDate = existing?.date ?? DateTime.now();
    _selectedCategory = existing?.category ?? MemoryCategory.pregnancyMilestone;
    _photos = List<MemoryPhoto>.from(existing?.photos ?? const []);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickGalleryPhotos({int? replaceIndex}) async {
    final account = AuthController.instance.currentUser;
    final tamil = Localizations.localeOf(context).languageCode == 'ta';
    setState(() => _photoError = null);
    try {
      final files = <XFile>[];
      if (replaceIndex != null) {
        final file = await _picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 512,
          maxHeight: 512,
        );
        if (file != null) files.add(file);
      } else {
        files.addAll(
          await _picker.pickMultiImage(maxWidth: 512, maxHeight: 512),
        );
      }
      if (!mounted ||
          files.isEmpty ||
          account != AuthController.instance.currentUser) {
        return;
      }
      final count =
          _photos.length + files.length - (replaceIndex == null ? 0 : 1);
      final total = _store.memories
          .where((m) => m.id != widget.existingMemory?.id)
          .fold<int>(count, (n, m) => n + m.photos.length);
      if (count > 5 || total > 40) {
        setState(
          () => _photoError = tamil
              ? 'ஒரு நினைவுக்கு 5 படங்கள் வரை, மொத்தம் 40 படங்கள் வரை சேர்க்கலாம்.'
              : 'Keep up to 5 photos per memory and 40 in total.',
        );
        return;
      }
      final additions = <MemoryPhoto>[];
      for (final file in files) {
        final codec = await ui.instantiateImageCodec(
          await file.readAsBytes(),
          targetWidth: 512,
          allowUpscaling: false,
        );
        try {
          final image = (await codec.getNextFrame()).image;
          try {
            if (image.height > 512 || image.width > 512) {
              throw StateError('Size');
            }
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            if (data == null) throw StateError('Photo');
            additions.add(
              MemoryPhoto(
                id: 'photo_${DateTime.now().microsecondsSinceEpoch}_${additions.length}',
                fileName: 'memory.png',
                bytes: data.buffer.asUint8List(),
              ),
            );
          } finally {
            image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
      if (!mounted || account != AuthController.instance.currentUser) return;
      setState(() {
        if (replaceIndex == null) {
          _photos.addAll(additions);
        } else {
          _photos[replaceIndex] = additions.single;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _photoError = tamil
              ? 'வேறு படத்தைத் தேர்ந்தெடுக்கவும்.'
              : 'Couldn’t open that photo. Try another one.',
        );
      }
    }
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final existing = widget.existingMemory;

    if (existing != null) {
      _store.updateMemory(
        existing.copyWith(
          title: _titleController.text.trim(),
          date: _selectedDate,
          category: _selectedCategory,
          description: _descriptionController.text.trim(),
          photos: _photos,
        ),
      );
    } else {
      _store.addMemory(
        PregnancyMemoryItem(
          id: 'mem_${DateTime.now().microsecondsSinceEpoch}',
          title: _titleController.text.trim(),
          date: _selectedDate,
          category: _selectedCategory,
          description: _descriptionController.text.trim(),
          photos: _photos,
        ),
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);
    final isEditing = widget.existingMemory != null;

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          isEditing ? 'Edit Memory' : l10n.addMemoryLabel,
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
                          decoration: InputDecoration(
                            labelText: 'Memory Title *',
                            hintText: 'e.g. First baby kick felt',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Please enter a memory title.'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<MemoryCategory>(
                          initialValue: _selectedCategory,
                          dropdownColor: palette.scaffoldBackground,
                          decoration: InputDecoration(
                            labelText: 'Memory Category',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          items: MemoryCategory.values
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(
                                    memoryCategoryLabel(c, l10n.isTamil),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _selectedCategory = val);
                            }
                          },
                        ),
                        const SizedBox(height: 14),
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: _pickDate,
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'Date',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              suffixIcon: Icon(
                                Icons.calendar_today_rounded,
                                size: 16,
                                color: palette.accentColor,
                              ),
                            ),
                            child: Text(formatRecordDate(_selectedDate)),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _descriptionController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            labelText: 'Description / Journal Entry (Optional)',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Photos (Optional, Device Gallery Only)',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => _pickGalleryPhotos(),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Select Photos from Gallery'),
                        ),
                        if (_photoError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _photoError!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFD9385A),
                            ),
                          ),
                        ],
                        if (_photos.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: List.generate(_photos.length, (idx) {
                              final photo = _photos[idx];
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _MemoryPhotoThumbnail(
                                    photo: photo,
                                    palette: palette,
                                    size: 84,
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Replace photo',
                                        onPressed: () => _pickGalleryPhotos(
                                          replaceIndex: idx,
                                        ),
                                        icon: const Icon(
                                          Icons.swap_horiz_rounded,
                                          size: 18,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Remove photo',
                                        onPressed: () => setState(
                                          () => _photos.removeAt(idx),
                                        ),
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: Color(0xFFD9385A),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              );
                            }),
                          ),
                        ],
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: _save,
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accentColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            isEditing
                                ? l10n.updateMemoryLabel
                                : l10n.saveMemoryLabel,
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

/// Memory details screen with full photo gallery, Edit, and Delete with confirmation.
class MemoryDetailsScreen extends StatelessWidget {
  const MemoryDetailsScreen({super.key, required this.memoryId});

  final String memoryId;

  Future<void> _confirmDelete(
    BuildContext context,
    MomDashboardPalette palette,
    PregnancyMemoryItem memory,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          'Delete Memory?',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Remove "${memory.title}" and its photos from your memories?',
          style: TextStyle(color: palette.subtitleColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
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
      LocalMemoriesChecklistStore.instance.deleteMemory(memory.id);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final l10n = AppLocalizations.of(context);
    final store = LocalMemoriesChecklistStore.instance;

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: palette.titleColor),
        title: Text(
          l10n.memoryDetailsTitle,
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
              PregnancyMemoryItem? memory;
              for (final item in store.memories) {
                if (item.id == memoryId) {
                  memory = item;
                  break;
                }
              }
              if (memory == null) {
                return Center(
                  child: Text(
                    'Memory not found.',
                    style: TextStyle(color: palette.subtitleColor),
                  ),
                );
              }
              final current = memory;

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
                              Text(
                                '${memoryCategoryLabel(current.category, l10n.isTamil)} · ${formatRecordDate(current.date)}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.accentColor,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                current.title,
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              if (current.description.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  current.description,
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.5,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                              ],
                              if (current.photos.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: current.photos
                                      .map(
                                        (p) => _MemoryPhotoThumbnail(
                                          photo: p,
                                          palette: palette,
                                          size: 120,
                                        ),
                                      )
                                      .toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => AddEditMemoryScreen(
                                      existingMemory: current,
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.edit_outlined),
                                label: const Text('Edit Memory'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: palette.accentColor,
                                  foregroundColor: Colors.white,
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
                                label: const Text(
                                  'Delete Memory',
                                  style: TextStyle(color: Color(0xFFD9385A)),
                                ),
                              ),
                            ),
                          ],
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

class _MemoryPhotoThumbnail extends StatefulWidget {
  const _MemoryPhotoThumbnail({
    required this.photo,
    required this.palette,
    required this.size,
  });
  final MemoryPhoto photo;
  final MomDashboardPalette palette;
  final double size;
  @override
  State<_MemoryPhotoThumbnail> createState() => _MemoryPhotoState();
}

class _MemoryPhotoState extends State<_MemoryPhotoThumbnail> {
  MemoryImage? image;
  bool loading = false;
  int revision = 0;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_MemoryPhotoThumbnail old) {
    super.didUpdateWidget(old);
    if (old.photo.id != widget.photo.id) _load();
  }

  Future<void> _load() async {
    final current = ++revision;
    final account = AuthController.instance.currentUser;
    image?.evict();
    image = null;
    if (widget.photo.bytes != null) {
      image = MemoryImage(widget.photo.bytes!);
      loading = false;
      return;
    }
    if (account == null) return;
    loading = true;
    try {
      final data = await AuthenticatedApiClient().getBytes(
        '/care/memories/photos/${widget.photo.id}',
      );
      if (mounted &&
          revision == current &&
          account == AuthController.instance.currentUser) {
        image = MemoryImage(data);
      }
    } catch (_) {
      // Offer a retry while keeping the journal entry visible.
    } finally {
      if (mounted && current == revision) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    revision++;
    image?.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox.square(
        dimension: widget.size,
        child: image != null
            ? Image(image: image!, fit: BoxFit.cover)
            : Center(
                child: loading
                    ? const CircularProgressIndicator()
                    : IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .refreshIndicatorSemanticLabel,
                        onPressed: () {
                          _load();
                          setState(() {});
                        },
                        icon: Icon(
                          Icons.refresh,
                          color: widget.palette.accentColor,
                        ),
                      ),
              ),
      ),
    );
  }
}
