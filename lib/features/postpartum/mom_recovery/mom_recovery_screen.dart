import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/widgets/ios_cupertino_date_picker.dart';
import '../../mom/health/health_entry_screen.dart';
import '../../mom/health/health_records_screen.dart';
import '../../mom/home/mom_dashboard_palette.dart';
import '../../mom/home/mom_glass_card.dart';
import '../postpartum_store.dart';
import '../../authentication/auth_controller.dart';

/// Mom Recovery screen with optional delivery date recovery-day indicator,
/// daily wellness check-ins, and editable recovery journal.
class MomRecoveryScreen extends StatefulWidget {
  const MomRecoveryScreen({super.key});

  @override
  State<MomRecoveryScreen> createState() => _MomRecoveryScreenState();
}

class _MomRecoveryScreenState extends State<MomRecoveryScreen> {
  final LocalPostpartumStore _store = LocalPostpartumStore.instance;

  String _wellbeing = 'Good';
  String _energy = 'Moderate';
  String _sleep = 'Fair';
  String _mood = 'Calm';
  final TextEditingController _checkInNotesController = TextEditingController();

  @override
  void dispose() {
    _checkInNotesController.dispose();
    super.dispose();
  }

  Future<void> _pickDeliveryDate() async {
    final now = DateTime.now();
    final picked = await showIosCupertinoDatePicker(
      context: context,
      initialDate: _store.deliveryDate ?? now,
      minimumDate: now.subtract(const Duration(days: 365)),
      maximumDate: now,
    );
    if (picked != null) {
      _store.setDeliveryDate(picked);
    }
  }

  void _saveCheckIn() {
    _store.addCheckIn(
      RecoveryCheckIn(
        id: 'rec_chk_${DateTime.now().microsecondsSinceEpoch}',
        recordedAt: DateTime.now(),
        wellbeing: _wellbeing,
        energyLevel: _energy,
        sleepQuality: _sleep,
        mood: _mood,
        notes: _checkInNotesController.text.trim(),
      ),
    );
    _checkInNotesController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Recovery check-in added.')),
    );
  }

  Future<void> _openJournalDialog({RecoveryJournalEntry? existing}) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          existing != null ? 'Edit Journal Entry' : 'Add Recovery Journal',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title *'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter a title.'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: notesCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Journal Notes *'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter notes.'
                    : null,
              ),
            ],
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
    );

    if (saved == true) {
      if (existing != null) {
        _store.updateJournalEntry(
          existing.copyWith(
            title: titleCtrl.text.trim(),
            notes: notesCtrl.text.trim(),
          ),
        );
      } else {
        _store.addJournalEntry(
          RecoveryJournalEntry(
            id: 'rec_j_${DateTime.now().microsecondsSinceEpoch}',
            recordedAt: DateTime.now(),
            title: titleCtrl.text.trim(),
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
          l10n.momRecoveryTitle,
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
            animation: _store,
            builder: (context, _) {
              final day = _store.recoveryDay;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Recovery Overview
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
                                      day != null
                                          ? 'Recovery Day $day'
                                          : 'Delivery Date Not Set',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      day != null
                                          ? 'Delivered on ${formatRecordDate(_store.deliveryDate!)}'
                                          : 'Set your delivery date to view recovery day count.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: AuthController.instance.isAuthenticated ? null : _pickDeliveryDate,
                                child: Text(
                                  day != null ? 'Change Date' : 'Set Date',
                                  style: TextStyle(color: palette.accentColor),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Gentle Reminder
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 18,
                          padding: const EdgeInsets.all(14),
                          child: Text(
                            'Postpartum recovery varies for every mother. Please discuss any concerns or discomfort with your healthcare professional.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.subtitleColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Daily Check-in
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Daily Wellness Check-In',
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              const SizedBox(height: 12),
                              _OptionDropdown(
                                label: 'General Wellbeing',
                                value: _wellbeing,
                                options: const ['Great', 'Good', 'Recovering'],
                                onChanged: (v) => setState(() => _wellbeing = v),
                                palette: palette,
                              ),
                              const SizedBox(height: 10),
                              _OptionDropdown(
                                label: 'Energy Level',
                                value: _energy,
                                options: const ['High', 'Moderate', 'Low'],
                                onChanged: (v) => setState(() => _energy = v),
                                palette: palette,
                              ),
                              const SizedBox(height: 10),
                              _OptionDropdown(
                                label: 'Sleep Quality',
                                value: _sleep,
                                options: const ['Restful', 'Fair', 'Interrupted'],
                                onChanged: (v) => setState(() => _sleep = v),
                                palette: palette,
                              ),
                              const SizedBox(height: 10),
                              _OptionDropdown(
                                label: 'Mood',
                                value: _mood,
                                options: const [
                                  'Happy',
                                  'Calm',
                                  'Tired',
                                  'Overwhelmed',
                                ],
                                onChanged: (v) => setState(() => _mood = v),
                                palette: palette,
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _checkInNotesController,
                                maxLines: 2,
                                decoration: InputDecoration(
                                  labelText: 'Notes (Optional)',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _saveCheckIn,
                                style: FilledButton.styleFrom(
                                  backgroundColor: palette.accentColor,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Save Check-In'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Recovery Journal
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Recovery Journal',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                            ),
                            FilledButton.icon(
                              onPressed: () => _openJournalDialog(),
                              icon: const Icon(Icons.add_rounded, size: 17),
                              label: const Text('Add Entry'),
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.accentColor,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (_store.journalEntries.isEmpty)
                          MomGlassCard(
                            palette: palette,
                            borderRadius: 20,
                            padding: const EdgeInsets.all(18),
                            child: Text(
                              'No recovery journal entries yet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: palette.subtitleColor,
                              ),
                            ),
                          )
                        else
                          ..._store.journalEntries.map(
                            (j) => Padding(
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
                                            j.title,
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                          Text(
                                            '${formatRecordDate(j.recordedAt)} · ${formatEntryTime(j.recordedAt)}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: palette.subtitleColor,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            j.notes,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: palette.subtitleColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          _openJournalDialog(existing: j),
                                      icon: Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          _store.deleteJournalEntry(j.id),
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

class _OptionDropdown extends StatelessWidget {
  const _OptionDropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    required this.palette,
  });

  final String label;
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final MomDashboardPalette palette;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      dropdownColor: palette.scaffoldBackground,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      items: options
          .map((o) => DropdownMenuItem(value: o, child: Text(o)))
          .toList(),
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}
