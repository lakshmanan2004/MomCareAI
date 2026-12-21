import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/widgets/ios_cupertino_date_picker.dart';
import '../../mom/health/health_entry_screen.dart';
import '../../mom/health/health_records_screen.dart';
import '../../mom/home/mom_dashboard_palette.dart';
import '../../mom/home/mom_glass_card.dart';
import '../postpartum_store.dart';

String babyCareTypeLabel(BabyCareType type) {
  return switch (type) {
    BabyCareType.feeding => 'Feeding Session',
    BabyCareType.diaper => 'Diaper Change',
    BabyCareType.sleep => 'Sleep Session',
    BabyCareType.bathing => 'Bathing',
    BabyCareType.general => 'General Care Note',
  };
}

/// Baby Care screen with optional baby overview, daily activity summary,
/// and add/edit/delete care records.
class BabyCareScreen extends StatefulWidget {
  const BabyCareScreen({super.key});

  @override
  State<BabyCareScreen> createState() => _BabyCareScreenState();
}

class _BabyCareScreenState extends State<BabyCareScreen> {
  final LocalPostpartumStore _store = LocalPostpartumStore.instance;

  Future<void> _editBabyOverview() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final nameCtrl = TextEditingController(text: _store.babyName);
    var birthDate = _store.babyBirthDate;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: palette.scaffoldBackground,
          title: Text(
            'Baby Overview',
            style: TextStyle(
              color: palette.titleColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Baby Name (Optional)',
                ),
              ),
              const SizedBox(height: 12),
              if (_store.deliveryDate == null)
                OutlinedButton.icon(
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showIosCupertinoDatePicker(
                      context: ctx,
                      initialDate: birthDate ?? now,
                      minimumDate: now.subtract(const Duration(days: 730)),
                      maximumDate: now,
                    );
                    if (picked != null) {
                      setDialogState(() => birthDate = picked);
                    }
                  },
                  icon: const Icon(Icons.cake_outlined, size: 17),
                  label: Text(
                    birthDate != null
                        ? 'DOB: ${formatRecordDate(birthDate!)}'
                        : 'Select Date of Birth',
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: palette.accentColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      _store.setBabyInfo(
        name: nameCtrl.text.trim(),
        birthDate: _store.deliveryDate ?? birthDate,
      );
    }
  }

  Future<void> _openRecordDialog({BabyCareRecord? existing}) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    var type = existing?.type ?? BabyCareType.feeding;
    final detailsCtrl = TextEditingController(text: existing?.details ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    var recordedAt = existing?.recordedAt ?? DateTime.now();
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: palette.scaffoldBackground,
          title: Text(
            existing != null ? 'Edit Care Record' : 'Add Baby Care Record',
            style: TextStyle(
              color: palette.titleColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<BabyCareType>(
                    initialValue: type,
                    dropdownColor: palette.scaffoldBackground,
                    decoration: const InputDecoration(labelText: 'Care Type'),
                    items: BabyCareType.values
                        .map(
                          (t) => DropdownMenuItem(
                            value: t,
                            child: Text(babyCareTypeLabel(t)),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setDialogState(() => type = val);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: detailsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Details *',
                      hintText: 'e.g. 15 min · Left/Right',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Please enter record details.'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final picked = await showIosCupertinoDatePicker(
                              context: ctx,
                              initialDate: recordedAt,
                              minimumDate: DateTime(2020),
                              maximumDate: DateTime.now(),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                recordedAt = DateTime(
                                  picked.year,
                                  picked.month,
                                  picked.day,
                                  recordedAt.hour,
                                  recordedAt.minute,
                                );
                              });
                            }
                          },
                          child: Text(formatRecordDate(recordedAt)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final picked = await showIosCupertinoTimePicker(
                              context: ctx,
                              initialTime: TimeOfDay.fromDateTime(recordedAt),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                recordedAt = DateTime(
                                  recordedAt.year,
                                  recordedAt.month,
                                  recordedAt.day,
                                  picked.hour,
                                  picked.minute,
                                );
                              });
                            }
                          },
                          child: Text(formatEntryTime(recordedAt)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Notes (Optional)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(ctx).pop(true);
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: palette.accentColor,
                foregroundColor: Colors.white,
              ),
              child: Text(existing != null ? 'Update' : 'Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      if (existing != null) {
        _store.updateBabyCareRecord(
          existing.copyWith(
            type: type,
            recordedAt: recordedAt,
            details: detailsCtrl.text.trim(),
            notes: notesCtrl.text.trim(),
          ),
        );
      } else {
        _store.addBabyCareRecord(
          BabyCareRecord(
            id: 'bc_${DateTime.now().microsecondsSinceEpoch}',
            type: type,
            recordedAt: recordedAt,
            details: detailsCtrl.text.trim(),
            notes: notesCtrl.text.trim(),
          ),
        );
      }
    }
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
          l10n.babyCareTitle,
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
              onPressed: () => _openRecordDialog(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Record'),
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
              final ageDays = _store.babyAgeDays;
              final records = _store.babyCareRecords;
              final now = DateTime.now();
              final todayRecords = records
                  .where(
                    (r) =>
                        r.recordedAt.year == now.year &&
                        r.recordedAt.month == now.month &&
                        r.recordedAt.day == now.day,
                  )
                  .toList();

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Baby Overview
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _store.babyName.isNotEmpty
                                          ? _store.babyName
                                          : 'Baby Overview',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      ageDays != null
                                          ? 'Age: $ageDays days (DOB: ${formatRecordDate(_store.babyBirthDate!)})'
                                          : 'Date of birth not set',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: _editBabyOverview,
                                child: Text(
                                  'Edit',
                                  style: TextStyle(color: palette.accentColor),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Daily Activity Overview
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 22,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Today's Activity Overview",
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                children: [
                                  for (final t in [
                                    BabyCareType.feeding,
                                    BabyCareType.diaper,
                                    BabyCareType.sleep,
                                    BabyCareType.bathing,
                                  ])
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.badgeFill,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        '${babyCareTypeLabel(t)}: ${todayRecords.where((r) => r.type == t).length}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: palette.accentColor,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        Text(
                          'Care Records',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (records.isEmpty)
                          MomGlassCard(
                            palette: palette,
                            borderRadius: 20,
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              'No baby care records recorded yet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: palette.subtitleColor,
                              ),
                            ),
                          )
                        else
                          ...records.map(
                            (r) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: MomGlassCard(
                                palette: palette,
                                borderRadius: 18,
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${babyCareTypeLabel(r.type)} · ${r.details}',
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                          Text(
                                            '${formatRecordDate(r.recordedAt)} · ${formatEntryTime(r.recordedAt)}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: palette.subtitleColor,
                                            ),
                                          ),
                                          if (r.notes.isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              r.notes,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: palette.subtitleColor,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          _openRecordDialog(existing: r),
                                      icon: Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          _store.deleteBabyCareRecord(r.id),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                        color: Color(0xFFD9385A),
                                      ),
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
