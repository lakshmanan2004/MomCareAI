import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/network/ai_chat_api_client.dart';
import '../../../core/widgets/ios_cupertino_date_picker.dart';
import '../../../core/widgets/mom_ai_response_view.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import '../home/widgets/mom_filter_dropdown.dart';
import 'exercise_wellness_view.dart';
import 'health_entry_screen.dart';
import 'health_records_screen.dart';
import 'health_tracking_store.dart';
import 'mom_health_data.dart';

String mealSlotLabel(MealSlot slot, bool isTamil) {
  return switch (slot) {
    MealSlot.breakfast => isTamil ? 'காலை உணவு' : 'Breakfast',
    MealSlot.lunch => isTamil ? 'மதிய உணவு' : 'Lunch',
    MealSlot.eveningSnacks => isTamil ? 'மாலை சிற்றுண்டி' : 'Evening Snacks',
    MealSlot.dinner => isTamil ? 'இரவு உணவு' : 'Dinner',
  };
}

List<String> _quickMealIdeas(MealSlot slot, bool isTamil) {
  return switch (slot) {
    MealSlot.breakfast => isTamil
        ? const [
            'இட்லி & சாம்பார்',
            'ராகி கூழ் / கஞ்சி',
            'ஓட்ஸ் & வாழைப்பழம்',
            'வேகவைத்த முட்டை & டோஸ்ட்',
          ]
        : const [
            'Idli & sambar',
            'Ragi porridge',
            'Oats & banana',
            'Boiled egg & toast',
          ],
    MealSlot.lunch => isTamil
        ? const [
            'சாதம், பருப்பு & கீரை',
            'சப்பாத்தி & பனீர் கறி',
            'தயிர் சாதம் & மாதுளை',
            'கிச்சடி & காய்கறி கூட்டு',
          ]
        : const [
            'Rice, dal & greens',
            'Chapati & paneer curry',
            'Curd rice & pomegranate',
            'Khichdi & veggie side',
          ],
    MealSlot.eveningSnacks => isTamil
        ? const [
            'முளைகட்டிய பயறு கிண்ணம்',
            'பழங்கள் & பாதாம்',
            'சுண்டல்',
            'வறுத்த மக்கானா',
          ]
        : const [
            'Sprouts bowl',
            'Fruit & almonds',
            'Chana sundal',
            'Roasted makhana',
          ],
    MealSlot.dinner => isTamil
        ? const [
            'கோதுமை தோசை & சட்னி',
            'பருப்பு சூப் & சப்பாத்தி',
            'வெஜிடபிள் உப்புமா',
            'மென்மையான கிச்சடி & தயிர்',
          ]
        : const [
            'Wheat dosa & chutney',
            'Lentil soup & chapati',
            'Vegetable upma',
            'Soft khichdi & curd',
          ],
  };
}

/// Standalone Nutrition Dashboard screen opened from the Mom Home Dashboard.
class NutritionDashboardScreen extends StatelessWidget {
  const NutritionDashboardScreen({super.key});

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
          l10n.nutritionDashboardTitle,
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
                constraints: const BoxConstraints(maxWidth: 620),
                child: NutritionDietSection(
                  palette: palette,
                  isDark: isDark,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}


/// Reusable Nutrition Dashboard, Water Intake Tracker, Daily Meal Planner,
/// and Nutrition Tips section embedded in Mom Health Diet tab and
/// [NutritionDashboardScreen].
class NutritionDietSection extends StatefulWidget {
  const NutritionDietSection({
    super.key,
    required this.palette,
    required this.isDark,
    this.summaryData,
  });

  final MomDashboardPalette palette;
  final bool isDark;
  final MomHealthSummaryData? summaryData;

  @override
  State<NutritionDietSection> createState() => _NutritionDietSectionState();
}

class _NutritionDietSectionState extends State<NutritionDietSection> {
  final LocalHealthTrackingStore _store = LocalHealthTrackingStore.instance;

  void _quickAddMeal(MealSlot slot, String title, bool isTamil) {
    final entry = MealEntry(
      id: 'meal_${DateTime.now().microsecondsSinceEpoch}',
      slot: slot,
      title: title,
      mealTime: DateTime.now(),
      notes: isTamil ? 'பொதுவான உணவு யோசனை' : 'Quick meal idea',
    );
    _store.addMealEntry(entry);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isTamil ? '$title சேர்க்கப்பட்டது' : 'Added $title',
        ),
        action: SnackBarAction(
          label: isTamil ? 'நீக்கு' : 'Undo',
          onPressed: () => _store.deleteMealEntry(entry.id),
        ),
      ),
    );
  }

  Future<void> _openMealDialog({
    MealSlot initialSlot = MealSlot.breakfast,
    MealEntry? existing,
  }) async {
    final l10n = AppLocalizations.of(context);
    final palette = widget.palette;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    var slot = existing?.slot ?? initialSlot;
    var mealTime = existing?.mealTime ?? DateTime.now();
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: palette.scaffoldBackground,
          title: Text(
            existing != null ? 'Edit Meal' : 'Add Meal',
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
                  DropdownButtonFormField<MealSlot>(
                    initialValue: slot,
                    dropdownColor: palette.scaffoldBackground,
                    decoration: InputDecoration(
                      labelText: 'Meal Section',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: MealSlot.values
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(mealSlotLabel(s, l10n.isTamil)),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => slot = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      labelText: 'Meal Name *',
                      hintText: 'e.g. Oats & fruit bowl',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Please enter a meal name.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showIosCupertinoDatePicker(
                              context: ctx,
                              initialDate: mealTime,
                              minimumDate: DateTime(2020),
                              maximumDate:
                                  DateTime.now().add(const Duration(days: 7)),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                mealTime = DateTime(
                                  picked.year,
                                  picked.month,
                                  picked.day,
                                  mealTime.hour,
                                  mealTime.minute,
                                );
                              });
                            }
                          },
                          icon: const Icon(Icons.calendar_today_rounded, size: 16),
                          label: Text(formatRecordDate(mealTime)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showIosCupertinoTimePicker(
                              context: ctx,
                              initialTime: TimeOfDay.fromDateTime(mealTime),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                mealTime = DateTime(
                                  mealTime.year,
                                  mealTime.month,
                                  mealTime.day,
                                  picked.hour,
                                  picked.minute,
                                );
                              });
                            }
                          },
                          icon: const Icon(Icons.access_time_rounded, size: 16),
                          label: Text(formatEntryTime(mealTime)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Notes (Optional)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                'Cancel',
                style: TextStyle(color: palette.subtitleColor),
              ),
            ),
            FilledButton(
              onPressed: () {
                if (!(formKey.currentState?.validate() ?? false)) return;
                Navigator.of(ctx).pop(true);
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
        _store.updateMealEntry(
          existing.copyWith(
            slot: slot,
            title: titleCtrl.text.trim(),
            mealTime: mealTime,
            notes: notesCtrl.text.trim(),
          ),
        );
      } else {
        _store.addMealEntry(
          MealEntry(
            id: 'meal_${DateTime.now().microsecondsSinceEpoch}',
            slot: slot,
            title: titleCtrl.text.trim(),
            mealTime: mealTime,
            notes: notesCtrl.text.trim(),
          ),
        );
      }
    }
    // Controllers are garbage-collected after the dialog route unmounts.
  }

  Future<void> _openWaterTargetDialog() async {
    final palette = widget.palette;
    final ctrl = TextEditingController(text: '${_store.waterTargetGlasses}');
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          'Personal Water Target',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Daily goal (glasses)',
              hintText: 'e.g. 8',
            ),
            validator: (v) {
              final parsed = int.tryParse(v?.trim() ?? '');
              if (parsed == null || parsed < 1 || parsed > 24) {
                return 'Enter a value between 1 and 24 glasses.';
              }
              return null;
            },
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
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final parsed = int.tryParse(ctrl.text.trim());
      if (parsed != null) {
        _store.setWaterTargetGlasses(parsed);
      }
    }
    // Controller is garbage-collected after the dialog route unmounts.
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final isDark = widget.isDark;
    final l10n = AppLocalizations.of(context);
    final summaryData = widget.summaryData;

    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final now = DateTime.now();
        final todayMeals = _store.mealEntries
            .where(
              (m) =>
                  m.mealTime.year == now.year &&
                  m.mealTime.month == now.month &&
                  m.mealTime.day == now.day,
            )
            .toList();
        final completedMeals = todayMeals.where((m) => m.isCompleted).length;
        final waterTotal = _store.todayWaterTotalGlasses;
        final waterTarget = _store.waterTargetGlasses;
        final waterProgress =
            waterTarget > 0 ? (waterTotal / waterTarget).clamp(0.0, 1.0) : 0.0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // General Wellness Education Disclaimer
            MomGlassCard(
              palette: palette,
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 20,
                    color: palette.accentColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.wellnessEducationNote,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Daily Nutrition Summary Card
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
                        child: Text(
                          l10n.dailyNutritionSummaryLabel,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const WellnessHistoryScreen(),
                          ),
                        ),
                        icon: Icon(
                          Icons.history_rounded,
                          size: 17,
                          color: palette.accentColor,
                        ),
                        label: Text(
                          l10n.wellnessHistoryTitle,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: palette.accentColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryStatTile(
                          palette: palette,
                          icon: Icons.restaurant_rounded,
                          label: l10n.mealsCompletedTodayLabel,
                          value: '$completedMeals / ${todayMeals.length}',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SummaryStatTile(
                          palette: palette,
                          icon: Icons.water_drop_rounded,
                          label: l10n.waterIntakeLabel,
                          value: '$waterTotal / $waterTarget glasses',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // AI Weekly / Monthly Diet Review Card
            _AiDietReviewCard(palette: palette, store: _store),
            const SizedBox(height: 14),

            // Water Intake Tracker Card
            MomGlassCard(
              palette: palette,
              borderRadius: 24,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.water_drop_outlined,
                        color: palette.accentColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.waterIntakeTrackerLabel,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _openWaterTargetDialog,
                        child: Text(
                          'Set Target',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: palette.accentColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$waterTotal of $waterTarget glasses personal goal',
                    style: TextStyle(
                      fontSize: 13,
                      color: palette.subtitleColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: waterProgress,
                      minHeight: 8,
                      backgroundColor: palette.trackColor,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        palette.accentColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => _store.addWaterEntry(1),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('+1 Glass'),
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accentColor,
                          foregroundColor: Colors.white,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _store.addWaterEntry(2),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('+2 Glasses'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _store.waterEntries.isEmpty
                            ? null
                            : _store.undoLastWaterEntry,
                        icon: const Icon(Icons.undo_rounded, size: 16),
                        label: const Text('Undo'),
                      ),
                      TextButton(
                        onPressed:
                            waterTotal == 0 ? null : _store.resetTodayWater,
                        child: const Text('Reset Today'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Daily Meal Planner Card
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
                        child: Text(
                          l10n.dailyMealPlannerLabel,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _openMealDialog(),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Add Meal'),
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accentColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Sample ideas are general educational examples, not personalized prescriptions.',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.subtitleColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...MealSlot.values.map((slot) {
                    final slotMeals = _store.mealEntries
                        .where((m) => m.slot == slot)
                        .toList();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : Colors.white.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: palette.glassBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    mealSlotLabel(slot, l10n.isTamil),
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: palette.titleColor,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () =>
                                      _openMealDialog(initialSlot: slot),
                                  icon: Icon(
                                    Icons.add_circle_outline_rounded,
                                    size: 20,
                                    color: palette.accentColor,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                            if (slotMeals.isEmpty) ...[
                              Text(
                                l10n.isTamil
                                    ? 'இன்னும் உணவு பதிவு செய்யப்படவில்லை.'
                                    : 'No meals logged yet.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: palette.subtitleColor,
                                ),
                              ),
                              const SizedBox(height: 8),
                            ] else
                              ...slotMeals.map(
                                (meal) => ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: Checkbox(
                                    value: meal.isCompleted,
                                    activeColor: palette.accentColor,
                                    onChanged: (checked) {
                                      _store.updateMealEntry(
                                        meal.copyWith(
                                          isCompleted: checked ?? true,
                                        ),
                                      );
                                    },
                                  ),
                                  title: Text(
                                    meal.title,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: palette.titleColor,
                                    ),
                                  ),
                                  subtitle: Text(
                                    meal.notes.isEmpty
                                        ? '${formatRecordDate(meal.mealTime)} · ${formatEntryTime(meal.mealTime)}'
                                        : '${formatEntryTime(meal.mealTime)} · ${meal.notes}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: palette.subtitleColor,
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        onPressed: () =>
                                            _openMealDialog(existing: meal),
                                        icon: Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                          color: palette.accentColor,
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () =>
                                            _store.deleteMealEntry(meal.id),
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
                            const SizedBox(height: 8),
                            Text(
                              l10n.isTamil
                                  ? 'விரைவு யோசனைகள் (தட்டிச் சேர்க்கவும்):'
                                  : 'Quick ideas (tap to add):',
                              style: TextStyle(
                                fontSize: 11.2,
                                fontWeight: FontWeight.w600,
                                color: palette.subtitleColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: _quickMealIdeas(slot, l10n.isTamil)
                                  .map(
                                    (idea) => ActionChip(
                                      avatar: Icon(
                                        Icons.add_rounded,
                                        size: 14,
                                        color: palette.accentColor,
                                      ),
                                      label: Text(
                                        idea,
                                        style: TextStyle(
                                          fontSize: 11.6,
                                          fontWeight: FontWeight.w600,
                                          color: palette.titleColor,
                                        ),
                                      ),
                                      backgroundColor: palette.accentColor
                                          .withValues(alpha: 0.08),
                                      side: BorderSide(
                                        color: palette.accentColor
                                            .withValues(alpha: 0.22),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      onPressed: () => _quickAddMeal(
                                        slot,
                                        idea,
                                        l10n.isTamil,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),

            if (summaryData != null) ...[
              const SizedBox(height: 14),
              MomGlassCard(
                palette: palette,
                borderRadius: 24,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nutrition Tips',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      summaryData.alsoTryFoods,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _SummaryStatTile extends StatelessWidget {
  const _SummaryStatTile({
    required this.palette,
    required this.icon,
    required this.label,
    required this.value,
  });

  final MomDashboardPalette palette;
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.badgeFill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: palette.accentColor),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.titleColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              color: palette.subtitleColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _AiDietReviewCard extends StatefulWidget {
  const _AiDietReviewCard({
    required this.palette,
    required this.store,
  });

  final MomDashboardPalette palette;
  final LocalHealthTrackingStore store;

  @override
  State<_AiDietReviewCard> createState() => _AiDietReviewCardState();
}

class _AiDietReviewCardState extends State<_AiDietReviewCard> {
  String _period = 'weekly';
  bool _loading = false;
  String? _review;
  String? _disclaimer;
  String? _error;

  Future<void> _generate() async {
    final l10n = AppLocalizations.of(context);
    final isTamil = l10n.isTamil;
    final days = _period == 'monthly' ? 30 : 7;
    final now = DateTime.now();
    final cutoff = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: days - 1));

    final meals = widget.store.mealEntries
        .where((m) => !m.mealTime.isBefore(cutoff))
        .toList();
    final waters = widget.store.waterEntries
        .where((w) => !w.recordedAt.isBefore(cutoff))
        .toList();

    if (meals.isEmpty && waters.isEmpty) {
      setState(() {
        _error = isTamil
            ? 'AI மதிப்பீட்டைப் பெற முதலில் உணவு அல்லது தண்ணீர் விவரங்களைப் பதிவு செய்யவும்.'
            : 'Log at least one meal or water entry first to generate an AI review.';
        _review = null;
      });
      return;
    }

    final mealDayKeys = <String>{};
    final mealsBySlot = <String, int>{};
    for (final meal in meals) {
      mealDayKeys.add('${meal.mealTime.year}-${meal.mealTime.month}-${meal.mealTime.day}');
      mealsBySlot[meal.slot.name] = (mealsBySlot[meal.slot.name] ?? 0) + 1;
    }

    final waterByDay = <String, num>{};
    for (final w in waters) {
      final key = '${w.recordedAt.year}-${w.recordedAt.month}-${w.recordedAt.day}';
      waterByDay[key] = (waterByDay[key] ?? 0) + w.glasses;
    }
    final waterTarget = widget.store.waterTargetGlasses;
    final waterTotal = waterByDay.values.fold<num>(0, (sum, g) => sum + g);
    final waterDays = waterByDay.length;
    final avgWater = waterDays == 0 ? 0.0 : waterTotal / waterDays;
    final daysHitWater =
        waterByDay.values.where((g) => g >= waterTarget).length;
    final allDayKeys = {...mealDayKeys, ...waterByDay.keys};

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await AiChatApiClient().generateDietReview(
        period: _period,
        language: isTamil ? 'ta' : 'en',
        daysLogged: allDayKeys.length,
        totalMeals: meals.length,
        mealsBySlot: mealsBySlot,
        sampleMeals: meals.map((m) => m.title).take(25).toList(),
        avgWaterGlasses: avgWater,
        waterTargetGlasses: waterTarget,
        daysHitWaterTarget: daysHitWater,
      );
      if (!mounted) return;
      setState(() {
        _review = res['review'] as String? ?? '';
        _disclaimer = res['disclaimer'] as String?;
      });
    } on AiChatApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = isTamil
            ? 'AI மதிப்பீட்டை உருவாக்க முடியவில்லை. மீண்டும் முயற்சிக்கவும்.'
            : 'Unable to generate AI diet review right now. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final l10n = AppLocalizations.of(context);
    final isTamil = l10n.isTamil;

    return MomGlassCard(
      palette: palette,
      borderRadius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: palette.accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isTamil ? 'AI உணவு மதிப்பாய்வு' : 'AI Diet Review',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isTamil
                ? 'உங்கள் வாராந்திர/மாதாந்திர உணவு மற்றும் தண்ணீர் பதிவுகளைப் பொருத்து AI சுருக்கம்.'
                : 'Get an AI summary of your diet & hydration habits from your logged entries.',
            style: TextStyle(fontSize: 12.5, color: palette.subtitleColor),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: MomFilterDropdown<String>(
                  palette: palette,
                  label: isTamil ? 'காலம்' : 'Period',
                  value: _period,
                  options: [
                    MomFilterOption(
                      value: 'weekly',
                      label: isTamil ? 'கடந்த 7 நாட்கள்' : 'Last 7 days',
                    ),
                    MomFilterOption(
                      value: 'monthly',
                      label: isTamil ? 'கடந்த 30 நாட்கள்' : 'Last 30 days',
                    ),
                  ],
                  onChanged: (next) => setState(() {
                    _period = next;
                    _review = null;
                    _error = null;
                  }),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: _loading ? null : _generate,
                icon: _loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 17),
                label: Text(isTamil ? 'உருவாக்கு' : 'Review'),
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accentColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFFD9385A),
              ),
            ),
          ],
          if (_review != null && _review!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.accentColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
              ),
              child: MomAiResponseView(
                content: _review!,
                disclaimer: _disclaimer,
                textColor: palette.titleColor,
                subtitleColor: palette.subtitleColor,
                accentColor: palette.accentColor,
                baseFontSize: 13.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
