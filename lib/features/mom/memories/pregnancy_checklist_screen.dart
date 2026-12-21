import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../health/doctor_questions_screen.dart';
import '../health/exercise_wellness_view.dart';
import '../health/health_tracking_store.dart';
import '../health/mood_tracker_screen.dart';
import '../health/nutrition_diet_view.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import '../home/widgets/mom_filter_dropdown.dart';
import 'memories_checklist_store.dart';

String checklistCategoryLabel(ChecklistCategory cat, bool isTamil) {
  return switch (cat) {
    ChecklistCategory.dailyWellness =>
      isTamil ? 'தினசரி ஆரோக்கியம்' : 'Daily Wellness',
    ChecklistCategory.appointments =>
      isTamil ? 'சந்திப்புகள்' : 'Appointments',
    ChecklistCategory.babyPreparation =>
      isTamil ? 'குழந்தை தயாரிப்பு' : 'Baby Preparation',
    ChecklistCategory.personalPreparation =>
      isTamil ? 'தனிப்பட்ட தயாரிப்பு' : 'Personal Preparation',
    ChecklistCategory.custom => isTamil ? 'தனிப்பயன்' : 'Custom',
  };
}

/// Dedicated Pregnancy Checklist screen with Daily, Preparation, and Custom
/// checklists, category-wise progress, completion percentage, and CRUD.
class PregnancyChecklistScreen extends StatefulWidget {
  const PregnancyChecklistScreen({super.key});

  @override
  State<PregnancyChecklistScreen> createState() =>
      _PregnancyChecklistScreenState();
}

class _PregnancyChecklistScreenState extends State<PregnancyChecklistScreen> {
  final LocalMemoriesChecklistStore _store =
      LocalMemoriesChecklistStore.instance;
  final LocalHealthTrackingStore _healthStore =
      LocalHealthTrackingStore.instance;

  ChecklistFilterMode _mode = ChecklistFilterMode.all;
  ChecklistStatusFilter _statusFilter = ChecklistStatusFilter.all;

  @override
  void initState() {
    super.initState();
    _healthStore.addListener(_syncActiveAppointment);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncActiveAppointment();
    });
  }

  @override
  void dispose() {
    _healthStore.removeListener(_syncActiveAppointment);
    super.dispose();
  }

  void _syncActiveAppointment() {
    _store.setActiveAppointmentKey(_healthStore.nearestUpcomingAppointment?.id);
  }

  bool? _autoCompletedForTask(ChecklistTaskItem task) =>
      _store.autoCompletedForTask(task);

  bool _effectiveCompleted(ChecklistTaskItem task) =>
      _store.isTaskEffectivelyCompleted(task);

  void _openLinkedScreen(String taskId) {
    final Widget? page = switch (taskId) {
      'chk_dw_1' || 'chk_dw_2' => const NutritionDashboardScreen(),
      'chk_dw_3' => const MoodTrackerScreen(),
      'chk_dw_4' => const ExerciseWellnessScreen(),
      'chk_ap_3' => const DoctorQuestionsScreen(),
      _ => null,
    };
    if (page == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  List<ChecklistCategory> _visibleCategories() {
    return switch (_mode) {
      ChecklistFilterMode.all => const [
          ChecklistCategory.dailyWellness,
          ChecklistCategory.appointments,
          ChecklistCategory.personalPreparation,
          ChecklistCategory.custom,
        ],
      ChecklistFilterMode.daily => const [ChecklistCategory.dailyWellness],
      ChecklistFilterMode.preparation => const [
          ChecklistCategory.appointments,
          ChecklistCategory.personalPreparation,
        ],
      ChecklistFilterMode.custom => const [ChecklistCategory.custom],
    };
  }

  Future<void> _openTaskDialog({ChecklistTaskItem? existing}) async {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    var selectedCategory = existing?.category ?? ChecklistCategory.custom;
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: palette.scaffoldBackground,
          title: Text(
            existing != null
                ? (l10n.isTamil ? 'பணியைத் திருத்து' : 'Edit Task')
                : (l10n.isTamil ? 'தனிப்பயன் பணி சேர்க்கவும்' : 'Add Custom Task'),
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
                    labelText: l10n.isTamil ? 'பணி தலைப்பு *' : 'Task Title *',
                    hintText: l10n.isTamil
                        ? 'எ.கா. மருந்து எடுத்துக்கொள்ள'
                        : 'e.g. Take evening walk',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? (l10n.isTamil
                            ? 'பணி தலைப்பை உள்ளிடவும்.'
                            : 'Please enter a task title.')
                      : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ChecklistCategory>(
                  initialValue: selectedCategory,
                  dropdownColor: palette.scaffoldBackground,
                  decoration: InputDecoration(
                    labelText: l10n.isTamil ? 'வகை' : 'Category',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: const [
                    ChecklistCategory.dailyWellness,
                    ChecklistCategory.appointments,
                    ChecklistCategory.personalPreparation,
                    ChecklistCategory.custom,
                  ]
                      .map(
                        (c) => DropdownMenuItem(
                          value: c,
                          child: Text(checklistCategoryLabel(c, l10n.isTamil)),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedCategory = val);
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
        _store.updateTask(
          existing.copyWith(
            title: titleCtrl.text.trim(),
            category: selectedCategory,
          ),
        );
      } else {
        _store.addTask(
          title: titleCtrl.text.trim(),
          category: selectedCategory,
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
          l10n.pregnancyChecklistTitle,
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
              onPressed: () => _openTaskDialog(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.addTaskLabel),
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
            animation: Listenable.merge([_store, _healthStore]),
            builder: (context, _) {
              final allTasks = _store.tasks;
              final dailyTasks = allTasks
                  .where((task) => task.category == ChecklistCategory.dailyWellness)
                  .toList();
              final preparationTasks = allTasks
                  .where((task) => task.category != ChecklistCategory.dailyWellness)
                  .toList();
              final dailyDone = dailyTasks.where(_effectiveCompleted).length;
              final preparationDone =
                  preparationTasks.where(_effectiveCompleted).length;
              Widget progressRow({
                required String label,
                required int done,
                required int total,
              }) {
                final ratio = total == 0 ? 0.0 : done / total;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                        ),
                        Text(
                          '$done / $total',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: palette.accentColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 8,
                        backgroundColor: palette.trackColor,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          palette.accentColor,
                        ),
                      ),
                    ),
                  ],
                );
              }
              final visibleCategories = _visibleCategories();

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Progress is split by cadence: daily items reset,
                        // while preparation items remain completed.
                        MomGlassCard(
                          palette: palette,
                          borderRadius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              progressRow(
                                label: l10n.dailyChecklistLabel,
                                done: dailyDone,
                                total: dailyTasks.length,
                              ),
                              const SizedBox(height: 16),
                              progressRow(
                                label: l10n.preparationChecklistLabel,
                                done: preparationDone,
                                total: preparationTasks.length,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Category & Status Filter Dropdowns
                        Row(
                          children: [
                            Expanded(
                              child: MomFilterDropdown<ChecklistFilterMode>(
                                palette: palette,
                                label: l10n.isTamil ? 'வகை' : 'Filter',
                                value: _mode,
                                options: [
                                  MomFilterOption(
                                    value: ChecklistFilterMode.all,
                                    label: l10n.allCategoriesLabel,
                                  ),
                                  MomFilterOption(
                                    value: ChecklistFilterMode.daily,
                                    label: l10n.dailyChecklistLabel,
                                  ),
                                  MomFilterOption(
                                    value: ChecklistFilterMode.preparation,
                                    label: l10n.preparationChecklistLabel,
                                  ),
                                  MomFilterOption(
                                    value: ChecklistFilterMode.custom,
                                    label: l10n.customChecklistLabel,
                                  ),
                                ],
                                onChanged: (next) =>
                                    setState(() => _mode = next),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: MomFilterDropdown<ChecklistStatusFilter>(
                                palette: palette,
                                label: l10n.isTamil ? 'நிலை' : 'Status',
                                value: _statusFilter,
                                options: [
                                  MomFilterOption(
                                    value: ChecklistStatusFilter.all,
                                    label: l10n.allCategoriesLabel,
                                  ),
                                  MomFilterOption(
                                    value: ChecklistStatusFilter.pending,
                                    label: l10n.pendingLabel,
                                  ),
                                  MomFilterOption(
                                    value: ChecklistStatusFilter.completed,
                                    label: l10n.completedLabel,
                                  ),
                                ],
                                onChanged: (next) =>
                                    setState(() => _statusFilter = next),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        ...visibleCategories.map((category) {
                          final catTasksAll = allTasks
                              .where((t) => t.category == category)
                              .toList();
                          final catDone =
                              catTasksAll.where(_effectiveCompleted).length;
                          final catFiltered = catTasksAll.where((t) {
                            final done = _effectiveCompleted(t);
                            return switch (_statusFilter) {
                              ChecklistStatusFilter.all => true,
                              ChecklistStatusFilter.pending => !done,
                              ChecklistStatusFilter.completed => done,
                            };
                          }).toList();

                          if (category == ChecklistCategory.babyPreparation &&
                              catTasksAll.isEmpty) {
                            return const SizedBox.shrink();
                          }

                          if (category == ChecklistCategory.custom &&
                              catTasksAll.isEmpty &&
                              _mode != ChecklistFilterMode.custom) {
                            return const SizedBox.shrink();
                          }

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: MomGlassCard(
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
                                          checklistCategoryLabel(
                                            category,
                                            l10n.isTamil,
                                          ),
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: palette.titleColor,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '$catDone/${catTasksAll.length}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: palette.accentColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  if (catFiltered.isEmpty)
                                    Text(
                                      l10n.isTamil
                                          ? 'இந்தப் பிரிவில் பணிகள் இல்லை.'
                                          : 'No tasks in this view.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: palette.subtitleColor,
                                      ),
                                    )
                                  else
                                    ...catFiltered.map((task) {
                                      final autoState =
                                          _autoCompletedForTask(task);
                                      final isAuto = autoState != null;
                                      final isDone = autoState ?? task.isCompleted;
                                      return Row(
                                        children: [
                                          Checkbox(
                                            value: isDone,
                                            activeColor: palette.accentColor,
                                            onChanged: isAuto
                                                ? (_) =>
                                                    _openLinkedScreen(task.id)
                                                : (_) =>
                                                    _store.toggleTask(task.id),
                                          ),
                                          Expanded(
                                            child: InkWell(
                                              onTap: isAuto
                                                  ? () =>
                                                      _openLinkedScreen(task.id)
                                                  : null,
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    task.title,
                                                    style: TextStyle(
                                                      fontSize: 13.5,
                                                      decoration: isDone
                                                          ? TextDecoration
                                                              .lineThrough
                                                          : null,
                                                      color: isDone
                                                          ? palette
                                                              .subtitleColor
                                                          : palette.titleColor,
                                                    ),
                                                  ),
                                                  if (isAuto)
                                                    Text(
                                                      isDone
                                                          ? (l10n.isTamil
                                                              ? 'தானாக கண்காணிக்கப்பட்டது'
                                                              : 'Auto-tracked')
                                                          : (l10n.isTamil
                                                              ? 'பதிவு செய்ய தட்டவும்'
                                                              : 'Tap to log'),
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        color: palette
                                                            .accentColor,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          if (!isAuto) ...[
                                            IconButton(
                                              onPressed: () =>
                                                  _openTaskDialog(
                                                existing: task,
                                              ),
                                              icon: Icon(
                                                Icons.edit_outlined,
                                                size: 18,
                                                color: palette.accentColor,
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: () =>
                                                  _store.deleteTask(task.id),
                                              icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                size: 18,
                                                color: Color(0xFFD9385A),
                                              ),
                                            ),
                                          ] else
                                            IconButton(
                                              onPressed: () =>
                                                  _openLinkedScreen(task.id),
                                              icon: Icon(
                                                Icons.open_in_new_rounded,
                                                size: 17,
                                                color: palette.accentColor,
                                              ),
                                            ),
                                        ],
                                      );
                                    }),
                                ],
                              ),
                            ),
                          );
                        }),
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
