import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/widgets/ios_cupertino_date_picker.dart';
import '../../mom/health/health_records_screen.dart';
import '../../mom/home/mom_dashboard_palette.dart';
import '../../mom/home/mom_glass_card.dart';
import '../../mom/home/widgets/mom_filter_dropdown.dart';
import '../postpartum_store.dart';

String vaccinationStatusLabel(VaccinationStatus status) {
  return switch (status) {
    VaccinationStatus.upcoming => 'Upcoming',
    VaccinationStatus.completed => 'Completed',
    VaccinationStatus.skipped => 'Skipped',
  };
}

enum _VaccineDateFilter { all, upcoming, past }

/// Vaccination Tracker screen with clearly labelled sample entries,
/// add/edit/delete with confirmation, details view, and date-based filtering.
class VaccinationTrackerScreen extends StatefulWidget {
  const VaccinationTrackerScreen({super.key});

  @override
  State<VaccinationTrackerScreen> createState() =>
      _VaccinationTrackerScreenState();
}

class _VaccinationTrackerScreenState extends State<VaccinationTrackerScreen> {
  final LocalPostpartumStore _store = LocalPostpartumStore.instance;
  _VaccineDateFilter _dateFilter = _VaccineDateFilter.all;

  Future<void> _openVaccinationDialog({VaccinationRecord? existing}) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final nameCtrl = TextEditingController(text: existing?.vaccineName ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    var scheduledDate =
        existing?.scheduledDate ?? DateTime.now().add(const Duration(days: 7));
    DateTime? actualDate = existing?.actualDate;
    var status = existing?.status ?? VaccinationStatus.upcoming;
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: palette.scaffoldBackground,
          title: Text(
            existing != null ? 'Edit Vaccination' : 'Add Vaccination',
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
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Vaccine Name *',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Please enter vaccine name.'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<VaccinationStatus>(
                    initialValue: status,
                    dropdownColor: palette.scaffoldBackground,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: VaccinationStatus.values
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(vaccinationStatusLabel(s)),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setDialogState(() => status = val);
                    },
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showIosCupertinoDatePicker(
                        context: ctx,
                        initialDate: scheduledDate,
                        minimumDate: DateTime(2020),
                        maximumDate: DateTime.now().add(const Duration(days: 1825)),
                      );
                      if (picked != null) {
                        setDialogState(() => scheduledDate = picked);
                      }
                    },
                    icon: const Icon(Icons.calendar_today_rounded, size: 16),
                    label: Text('Scheduled: ${formatRecordDate(scheduledDate)}'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showIosCupertinoDatePicker(
                        context: ctx,
                        initialDate: actualDate ?? DateTime.now(),
                        minimumDate: DateTime(2020),
                        maximumDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setDialogState(() => actualDate = picked);
                      }
                    },
                    icon: const Icon(Icons.event_available_rounded, size: 16),
                    label: Text(
                      actualDate != null
                          ? 'Actual: ${formatRecordDate(actualDate!)}'
                          : 'Set Actual Date (Optional)',
                    ),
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
        _store.updateVaccination(
          existing.copyWith(
            vaccineName: nameCtrl.text.trim(),
            scheduledDate: scheduledDate,
            actualDate: actualDate,
            notes: notesCtrl.text.trim(),
            status: status,
          ),
        );
      } else {
        _store.addVaccination(
          VaccinationRecord(
            id: 'vac_${DateTime.now().microsecondsSinceEpoch}',
            vaccineName: nameCtrl.text.trim(),
            scheduledDate: scheduledDate,
            actualDate: actualDate,
            notes: notesCtrl.text.trim(),
            status: status,
          ),
        );
      }
    }
  }

  Future<void> _confirmDelete(
    MomDashboardPalette palette,
    VaccinationRecord item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          'Delete Vaccination?',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Remove "${item.vaccineName}" from your list?',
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
    if (confirmed == true) {
      _store.deleteVaccination(item.id);
    }
  }

  void _showDetails(MomDashboardPalette palette, VaccinationRecord item) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          item.vaccineName,
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Status: ${vaccinationStatusLabel(item.status)}\n'
          'Scheduled Date: ${formatRecordDate(item.scheduledDate)}\n'
          'Actual Date: ${item.actualDate != null ? formatRecordDate(item.actualDate!) : 'Not recorded'}\n'
          '${item.notes.isNotEmpty ? 'Notes: ${item.notes}' : ''}',
          style: TextStyle(color: palette.subtitleColor, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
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
          l10n.vaccinationTrackerTitle,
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
              onPressed: () => _openVaccinationDialog(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Vaccination'),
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
              final all = _store.vaccinations;
              final now = DateTime.now();
              final todayStart = DateTime(now.year, now.month, now.day);
              final filtered = all.where((v) {
                return switch (_dateFilter) {
                  _VaccineDateFilter.all => true,
                  _VaccineDateFilter.upcoming =>
                    !v.scheduledDate.isBefore(todayStart),
                  _VaccineDateFilter.past =>
                    v.scheduledDate.isBefore(todayStart),
                };
              }).toList();

              final upcomingCount = all
                  .where((v) => v.status == VaccinationStatus.upcoming)
                  .length;
              final completedCount = all
                  .where((v) => v.status == VaccinationStatus.completed)
                  .length;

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
                          borderRadius: 20,
                          padding: const EdgeInsets.all(14),
                          child: Text(
                            'Confirm your baby’s vaccination schedule with your pediatrician and local immunization guidance.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.subtitleColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 22,
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _VacStat(
                                label: 'Upcoming',
                                value: '$upcomingCount',
                                palette: palette,
                              ),
                              _VacStat(
                                label: 'Completed',
                                value: '$completedCount',
                                palette: palette,
                              ),
                              _VacStat(
                                label: l10n.isTamil ? 'மொத்தம்' : 'Total',
                                value: '${all.length}',
                                palette: palette,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        MomFilterDropdown<_VaccineDateFilter>(
                          palette: palette,
                          label: l10n.isTamil ? 'வடிப்பான்' : 'Filter',
                          value: _dateFilter,
                          options: [
                            MomFilterOption(
                              value: _VaccineDateFilter.all,
                              label: l10n.isTamil ? 'அனைத்து தேதிகள்' : 'All Dates',
                            ),
                            MomFilterOption(
                              value: _VaccineDateFilter.upcoming,
                              label: l10n.isTamil ? 'வரவிருப்பவை' : 'Upcoming',
                            ),
                            MomFilterOption(
                              value: _VaccineDateFilter.past,
                              label: l10n.isTamil ? 'கடந்தவை' : 'Past',
                            ),
                          ],
                          onChanged: (next) =>
                              setState(() => _dateFilter = next),
                        ),
                        const SizedBox(height: 12),
                        if (filtered.isEmpty)
                          MomGlassCard(
                            palette: palette,
                            borderRadius: 20,
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              l10n.isTamil
                                  ? 'இந்த தேதி வடிப்பானில் தடுப்பூசிகள் இல்லை.'
                                  : 'No vaccinations match this date filter.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: palette.subtitleColor,
                              ),
                            ),
                          )
                        else
                          ...filtered.map(
                            (v) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: MomGlassCard(
                                palette: palette,
                                borderRadius: 20,
                                padding: const EdgeInsets.all(14),
                                onTap: () => _showDetails(palette, v),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            v.vaccineName,
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${vaccinationStatusLabel(v.status)} · ${formatRecordDate(v.scheduledDate)}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: palette.subtitleColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          _openVaccinationDialog(existing: v),
                                      icon: Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          _confirmDelete(palette, v),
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

class _VacStat extends StatelessWidget {
  const _VacStat({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final MomDashboardPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: palette.accentColor,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: palette.subtitleColor),
        ),
      ],
    );
  }
}
