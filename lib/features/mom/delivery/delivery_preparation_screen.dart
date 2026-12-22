import '../../../core/data/family_context_store.dart';
import '../home/widgets/mom_themed_background.dart';
import '../profile/mom_profile_view.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/widgets/ios_cupertino_date_picker.dart';
import '../health/health_records_screen.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import '../home/widgets/mom_filter_dropdown.dart';
import 'delivery_preparation_store.dart';

enum _ChecklistFilter { all, pending, completed }

/// Dedicated Delivery Preparation screen with Hospital Bag Checklist,
/// Important Documents, Birth Plan, and Emergency Contacts.
class DeliveryPreparationScreen extends StatefulWidget {
  const DeliveryPreparationScreen({super.key});

  @override
  State<DeliveryPreparationScreen> createState() =>
      _DeliveryPreparationScreenState();
}

class _DeliveryPreparationScreenState extends State<DeliveryPreparationScreen> {
  final LocalDeliveryPreparationStore _store =
      LocalDeliveryPreparationStore.instance;

  _ChecklistFilter _filter = _ChecklistFilter.all;

  late final TextEditingController _hospitalController;
  late final TextEditingController _doctorController;
  late final TextEditingController _birthContactController;
  late final TextEditingController _preferencesController;
  late final TextEditingController _birthNotesController;

  @override
  void initState() {
    super.initState();
    final plan = _store.birthPlan;
    _hospitalController = TextEditingController(text: plan.preferredHospital);
    _doctorController = TextEditingController(text: plan.doctorName);
    _birthContactController = TextEditingController(
      text: plan.emergencyContactDetails,
    );
    _preferencesController = TextEditingController(text: plan.birthPreferences);
    _birthNotesController = TextEditingController(text: plan.additionalNotes);
  }

  @override
  void dispose() {
    _hospitalController.dispose();
    _doctorController.dispose();
    _birthContactController.dispose();
    _preferencesController.dispose();
    _birthNotesController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final family = FamilyContextStore.shared;
    if (family.userProfile != null) {
      final uid = family.userProfile!.uid;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              const Scaffold(body: SafeArea(child: MomProfileView())),
        ),
      );
      if (mounted && family.userProfile?.uid == uid) {
        _store.setEstimatedDueDate(family.pregnancyProfile?.expectedDueDate);
      }
      return;
    }
    final now = DateTime.now();
    final picked = await showIosCupertinoDatePicker(
      context: context,
      initialDate: _store.estimatedDueDate ?? now.add(const Duration(days: 60)),
      minimumDate: now.subtract(const Duration(days: 30)),
      maximumDate: now.add(const Duration(days: 300)),
    );
    if (picked != null) {
      _store.setEstimatedDueDate(picked);
    }
  }

  Future<void> _openChecklistItemDialog({
    DeliveryChecklistItem? existing,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    var section = existing?.section ?? DeliveryChecklistSection.hospitalBag;
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: palette.scaffoldBackground,
          title: Text(
            existing != null ? 'Edit Checklist Item' : 'Add Checklist Item',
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
                  decoration: InputDecoration(
                    labelText: 'Item Title *',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Please enter an item title.'
                      : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<DeliveryChecklistSection>(
                  initialValue: section,
                  dropdownColor: palette.scaffoldBackground,
                  decoration: InputDecoration(
                    labelText: 'Section',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: DeliveryChecklistSection.hospitalBag,
                      child: Text('Hospital Bag Checklist'),
                    ),
                    DropdownMenuItem(
                      value: DeliveryChecklistSection.importantDocuments,
                      child: Text('Important Documents'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => section = val);
                    }
                  },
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
              child: Text(existing != null ? 'Update' : 'Add'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      if (existing != null) {
        _store.updateItem(
          existing.copyWith(title: titleCtrl.text.trim(), section: section),
        );
      } else {
        _store.addItem(title: titleCtrl.text.trim(), section: section);
      }
    }
  }

  Future<void> _openEmergencyContactDialog({
    DeliveryEmergencyContact? existing,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final relCtrl = TextEditingController(text: existing?.relationship ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phoneNumber ?? '');
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          existing != null ? 'Edit Emergency Contact' : 'Add Emergency Contact',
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
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Contact Name *'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter a name.'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: relCtrl,
                decoration: const InputDecoration(labelText: 'Relationship *'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter relationship.'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone Number *'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter a phone number.'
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
            child: Text(existing != null ? 'Update' : 'Add'),
          ),
        ],
      ),
    );

    if (saved == true) {
      if (existing != null) {
        _store.updateEmergencyContact(
          existing.copyWith(
            name: nameCtrl.text.trim(),
            relationship: relCtrl.text.trim(),
            phoneNumber: phoneCtrl.text.trim(),
          ),
        );
      } else {
        _store.addEmergencyContact(
          name: nameCtrl.text.trim(),
          relationship: relCtrl.text.trim(),
          phoneNumber: phoneCtrl.text.trim(),
        );
      }
    }
  }

  void _saveBirthPlan() {
    _store.updateBirthPlan(
      BirthPlanData(
        preferredHospital: _hospitalController.text.trim(),
        doctorName: _doctorController.text.trim(),
        emergencyContactDetails: _birthContactController.text.trim(),
        birthPreferences: _preferencesController.text.trim(),
        additionalNotes: _birthNotesController.text.trim(),
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Birth plan updated.'),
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
          l10n.deliveryPrepTitle,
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
              onPressed: () => _openChecklistItemDialog(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Item'),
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
              final edd = _store.estimatedDueDate;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Overview Card
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Delivery Preparation: ${_store.progressPercent}%',
                                          style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w700,
                                            color: palette.titleColor,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          edd != null
                                              ? 'Estimated Due Date: ${formatRecordDate(edd)}'
                                              : 'Estimated Due Date: Not set',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: palette.subtitleColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: _pickDueDate,
                                    child: Text(
                                      FamilyContextStore.shared.userProfile !=
                                              null
                                          ? (Localizations.localeOf(context)
                                                        .languageCode ==
                                                    'ta'
                                                ? 'சுயவிவரம்'
                                                : 'Edit in profile')
                                          : edd != null
                                          ? 'Change EDD'
                                          : 'Set EDD',
                                      style: TextStyle(
                                        color: palette.accentColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: _store.progressRatio,
                                  minHeight: 8,
                                  backgroundColor: palette.trackColor,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    palette.accentColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Status filter dropdown
                        MomFilterDropdown<_ChecklistFilter>(
                          palette: palette,
                          label: l10n.isTamil ? 'நிலை' : 'Status',
                          value: _filter,
                          options: [
                            MomFilterOption(
                              value: _ChecklistFilter.all,
                              label: l10n.allCategoriesLabel,
                            ),
                            MomFilterOption(
                              value: _ChecklistFilter.pending,
                              label: l10n.pendingLabel,
                            ),
                            MomFilterOption(
                              value: _ChecklistFilter.completed,
                              label: l10n.completedLabel,
                            ),
                          ],
                          onChanged: (next) => setState(() => _filter = next),
                        ),
                        const SizedBox(height: 12),

                        // A. Hospital Bag Checklist
                        _buildChecklistSectionCard(
                          palette: palette,
                          title: l10n.hospitalBagChecklistLabel,
                          section: DeliveryChecklistSection.hospitalBag,
                        ),
                        const SizedBox(height: 14),

                        // B. Important Documents
                        _buildChecklistSectionCard(
                          palette: palette,
                          title: l10n.importantDocumentsLabel,
                          section: DeliveryChecklistSection.importantDocuments,
                        ),
                        const SizedBox(height: 14),

                        // C. Birth Plan
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                l10n.birthPlanLabel,
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Birth preferences are discussion points for your maternity care team, not guaranteed delivery arrangements.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.subtitleColor,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _hospitalController,
                                decoration: InputDecoration(
                                  labelText: 'Preferred Delivery Hospital',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _doctorController,
                                decoration: InputDecoration(
                                  labelText: "Doctor's Name",
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _birthContactController,
                                decoration: InputDecoration(
                                  labelText: 'Emergency Contact Details',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _preferencesController,
                                maxLines: 2,
                                decoration: InputDecoration(
                                  labelText: 'Birth Preferences',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _birthNotesController,
                                maxLines: 2,
                                decoration: InputDecoration(
                                  labelText: 'Additional Notes',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _saveBirthPlan,
                                style: FilledButton.styleFrom(
                                  backgroundColor: palette.accentColor,
                                  foregroundColor: Colors.white,
                                ),
                                child: Text(l10n.saveBirthPlanLabel),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // D. Emergency Contacts
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      l10n.emergencyContactsLabel,
                                      style: TextStyle(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () =>
                                        _openEmergencyContactDialog(),
                                    icon: const Icon(
                                      Icons.add_rounded,
                                      size: 17,
                                    ),
                                    label: Text(l10n.addContactLabel),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Builder(
                                builder: (context) {
                                  final familyStore = FamilyContextStore.shared;
                                  final family = familyStore.family;
                                  final profile = familyStore.userProfile;
                                  final seenPhones = <String>{
                                    for (final c in _store.contacts)
                                      c.phoneNumber.replaceAll(
                                        RegExp(r'\D'),
                                        '',
                                      ),
                                  }..remove('');

                                  final syncedContacts =
                                      <DeliveryEmergencyContact>[];
                                  void addSynced(DeliveryEmergencyContact c) {
                                    final digits = c.phoneNumber.replaceAll(
                                      RegExp(r'\D'),
                                      '',
                                    );
                                    if (digits.isEmpty ||
                                        !seenPhones.add(digits)) {
                                      return;
                                    }
                                    syncedContacts.add(c);
                                  }

                                  if (family?.partnerPhone != null &&
                                      family!.partnerPhone!.trim().isNotEmpty) {
                                    addSynced(
                                      DeliveryEmergencyContact(
                                        id: 'linked_partner',
                                        name:
                                            (family.partnerName
                                                    ?.trim()
                                                    .isNotEmpty ??
                                                false)
                                            ? family.partnerName!.trim()
                                            : (l10n.isTamil
                                                  ? 'இணைக்கப்பட்ட துணை'
                                                  : 'Partner'),
                                        relationship: l10n.isTamil
                                            ? 'துணை (இணைக்கப்பட்டது)'
                                            : 'Partner (Linked)',
                                        phoneNumber:
                                            family.partnerPhone!.trim(),
                                      ),
                                    );
                                  }

                                  for (final raw
                                      in profile?.emergencyContacts ??
                                          const []) {
                                    addSynced(
                                      DeliveryEmergencyContact(
                                        id:
                                            (raw['id'] as String?) ??
                                            'profile_ec_${syncedContacts.length}',
                                        name: (raw['name'] as String?) ?? '',
                                        relationship:
                                            (raw['role'] as String?) ??
                                            (l10n.isTamil
                                                ? 'சுயவிவரத் தொடர்பு'
                                                : 'From Profile'),
                                        phoneNumber:
                                            (raw['phone_number'] as String?) ??
                                            '',
                                      ),
                                    );
                                  }

                                  if (_store.contacts.isEmpty &&
                                      syncedContacts.isEmpty) {
                                    return Text(
                                      l10n.isTamil
                                          ? 'அவசரத் தொடர்புகள் இன்னும் சேர்க்கப்படவில்லை.'
                                          : 'No delivery emergency contacts added yet.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: palette.subtitleColor,
                                      ),
                                    );
                                  }

                                  return Column(
                                    children: [
                                      ...syncedContacts.map(
                                        (c) => ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          title: Text(
                                            '${c.name} (${c.relationship})',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                          subtitle: Text(
                                            c.phoneNumber,
                                            style: TextStyle(
                                              color: palette.subtitleColor,
                                            ),
                                          ),
                                          trailing: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: palette.badgeFill,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              l10n.isTamil
                                                  ? 'சுயவிவரம்'
                                                  : 'Profile',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: palette.accentColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      ..._store.contacts.map(
                                        (c) => ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          title: Text(
                                            '${c.name} (${c.relationship})',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                          subtitle: Text(
                                            c.phoneNumber,
                                            style: TextStyle(
                                              color: palette.subtitleColor,
                                            ),
                                          ),
                                          trailing: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                onPressed: () =>
                                                    _openEmergencyContactDialog(
                                                      existing: c,
                                                    ),
                                                icon: Icon(
                                                  Icons.edit_outlined,
                                                  size: 18,
                                                  color: palette.accentColor,
                                                ),
                                              ),
                                              IconButton(
                                                onPressed: () => _store
                                                    .deleteEmergencyContact(
                                                      c.id,
                                                    ),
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
                                    ],
                                  );
                                },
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

  Widget _buildChecklistSectionCard({
    required MomDashboardPalette palette,
    required String title,
    required DeliveryChecklistSection section,
  }) {
    final allInSection = _store.items
        .where((i) => i.section == section)
        .toList();
    final doneCount = allInSection.where((i) => i.isCompleted).length;
    final filtered = allInSection.where((i) {
      return switch (_filter) {
        _ChecklistFilter.all => true,
        _ChecklistFilter.pending => !i.isCompleted,
        _ChecklistFilter.completed => i.isCompleted,
      };
    }).toList();

    return MomGlassCard(
      palette: palette,
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
              ),
              Text(
                '$doneCount/${allInSection.length}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: palette.accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (filtered.isEmpty)
            Text(
              'No items in this filter.',
              style: TextStyle(fontSize: 13, color: palette.subtitleColor),
            )
          else
            ...filtered.map(
              (item) => Row(
                children: [
                  Checkbox(
                    value: item.isCompleted,
                    activeColor: palette.accentColor,
                    onChanged: (_) => _store.toggleItem(item.id),
                  ),
                  Expanded(
                    child: Text(
                      item.title,
                      style: TextStyle(
                        fontSize: 13.5,
                        decoration: item.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                        color: item.isCompleted
                            ? palette.subtitleColor
                            : palette.titleColor,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _openChecklistItemDialog(existing: item),
                    icon: Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: palette.accentColor,
                    ),
                  ),
                  IconButton(
                    onPressed: () => _store.deleteItem(item.id),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: Color(0xFFD9385A),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
