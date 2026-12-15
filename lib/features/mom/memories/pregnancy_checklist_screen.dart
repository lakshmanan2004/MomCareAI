import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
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

  ChecklistFilterMode _mode = ChecklistFilterMode.all;
  ChecklistStatusFilter _statusFilter = ChecklistStatusFilter.all;

  List<ChecklistCategory> _visibleCategories() {
    return switch (_mode) {
      ChecklistFilterMode.all => ChecklistCategory.values,
      ChecklistFilterMode.daily => const [ChecklistCategory.dailyWellness],
      ChecklistFilterMode.preparation => const [
          ChecklistCategory.appointments,
          ChecklistCategory.babyPreparation,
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
            existing != null ? 'Edit Task' : 'Add Custom Task',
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
                    labelText: 'Task Title *',
                    hintText: 'e.g. Pack baby blanket',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Please enter a task title.'
                      : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ChecklistCategory>(
                  initialValue: selectedCategory,
                  dropdownColor: palette.scaffoldBackground,
                  decoration: InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: ChecklistCategory.values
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
            animation: _store,
            builder: (context, _) {
              final allTasks = _store.tasks;
              final visibleCategories = _visibleCategories();

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Overall Completion Card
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
                                      '${_store.overallCompletionPercent}% Completed',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${_store.completedTaskCount} / ${allTasks.length} tasks',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: palette.accentColor,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: _store.overallCompletionRatio,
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

                        // Checklist Mode Chips
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final entry in [
                                (
                                  mode: ChecklistFilterMode.all,
                                  label: l10n.allCategoriesLabel
                                ),
                                (
                                  mode: ChecklistFilterMode.daily,
                                  label: l10n.dailyChecklistLabel
                                ),
                                (
                                  mode: ChecklistFilterMode.preparation,
                                  label: l10n.preparationChecklistLabel
                                ),
                                (
                                  mode: ChecklistFilterMode.custom,
                                  label: l10n.customChecklistLabel
                                ),
                              ])
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(entry.label),
                                    selected: _mode == entry.mode,
                                    onSelected: (_) =>
                                        setState(() => _mode = entry.mode),
                                    selectedColor: palette.accentColor
                                        .withValues(alpha: 0.18),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),

                        // Status Filter Chips
                        Row(
                          children: [
                            for (final st in ChecklistStatusFilter.values)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(switch (st) {
                                    ChecklistStatusFilter.all =>
                                      l10n.allCategoriesLabel,
                                    ChecklistStatusFilter.pending =>
                                      l10n.pendingLabel,
                                    ChecklistStatusFilter.completed =>
                                      l10n.completedLabel,
                                  }),
                                  selected: _statusFilter == st,
                                  onSelected: (_) =>
                                      setState(() => _statusFilter = st),
                                  selectedColor: palette.accentColor
                                      .withValues(alpha: 0.18),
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
                              catTasksAll.where((t) => t.isCompleted).length;
                          final catFiltered = catTasksAll.where((t) {
                            return switch (_statusFilter) {
                              ChecklistStatusFilter.all => true,
                              ChecklistStatusFilter.pending => !t.isCompleted,
                              ChecklistStatusFilter.completed => t.isCompleted,
                            };
                          }).toList();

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
                                      'No tasks in this view.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: palette.subtitleColor,
                                      ),
                                    )
                                  else
                                    ...catFiltered.map(
                                      (task) => Row(
                                        children: [
                                          Checkbox(
                                            value: task.isCompleted,
                                            activeColor: palette.accentColor,
                                            onChanged: (_) =>
                                                _store.toggleTask(task.id),
                                          ),
                                          Expanded(
                                            child: Text(
                                              task.title,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                decoration: task.isCompleted
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                                color: task.isCompleted
                                                    ? palette.subtitleColor
                                                    : palette.titleColor,
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            onPressed: () =>
                                                _openTaskDialog(existing: task),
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
                                        ],
                                      ),
                                    ),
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
