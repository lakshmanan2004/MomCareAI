import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/widgets/ios_segmented_control.dart';
import '../home/dad_dashboard_palette.dart';
import '../home/widgets/dad_glass_card.dart';
import 'dad_shared_health_records_view.dart';
import 'dad_shared_wellness_view.dart';
import 'dad_mom_health_data.dart';

/// Detailed Mom's Health view for the Dad Portal's Mom's Health tab (Phase 2).
class DadMomHealthView extends StatefulWidget {
  const DadMomHealthView({
    super.key,
    this.showUnavailableMetrics = true,
    this.isAuthenticated = false,
    this.familyContextStore,
  });

  final bool showUnavailableMetrics;
  final bool isAuthenticated;
  final FamilyContextStore? familyContextStore;

  @override
  State<DadMomHealthView> createState() => _DadMomHealthViewState();
}

class _DadMomHealthViewState extends State<DadMomHealthView> {
  final Set<String> _completedSuggestions = {};
  int _selectedSection = 0;

  void _toggleSuggestion(String id) {
    setState(() {
      if (_completedSuggestions.contains(id)) {
        _completedSuggestions.remove(id);
      } else {
        _completedSuggestions.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = DadDashboardPalette.fromBrightness(isDark);
    if (widget.isAuthenticated) {
      final store = widget.familyContextStore ?? FamilyContextStore.shared;
      final isTamil = AppLocalizations.of(context).isTamil;
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
            child: IosSegmentedControl(
              options: isTamil
                  ? const ['நலத் தகவல்கள்', 'மருத்துவப் பதிவுகள்']
                  : const ['Wellness', 'Health Records'],
              selectedIndex: _selectedSection,
              onChanged: (idx) => setState(() => _selectedSection = idx),
              accentColor: palette.accentColor,
              subtitleColor: palette.subtitleColor,
              trackColor: palette.trackColor,
              height: 38,
            ),
          ),
          Expanded(
            child: _selectedSection == 0
                ? DadSharedWellnessView(familyContextStore: store)
                : DadSharedHealthRecordsView(familyContextStore: store),
          ),
        ],
      );
    }
    const data = DadMomHealthDataSource.sample;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Mom Care',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        color: palette.titleColor,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.trackColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Preview content',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // 1. Wellness Overview Card.
              DadGlassCard(
                palette: palette,
                borderRadius: 26,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: palette.badgeFill,
                          ),
                          child: Icon(
                            Icons.favorite_rounded,
                            size: 21,
                            color: palette.accentColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Wellness Overview',
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              Text(
                                data.wellnessStatus,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: palette.accentColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.badgeFill,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            data.latestMood,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.titleColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: palette.trackColor,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            data.lastSharedUpdate,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: palette.titleColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            data.lastUpdatedLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: palette.subtitleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              // 2. Shared health summary remains unavailable until sharing is
              // implemented in Phase 10A Step 6.
              Text(
                'Health Summary (No shared data)',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 10),
              if (widget.showUnavailableMetrics)
                DadGlassCard(
                  palette: palette,
                  borderRadius: 22,
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'Shared health readings are currently unavailable.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: palette.subtitleColor,
                    ),
                  ),
                )
              else
                Row(
                  children: data.sharedMetrics.asMap().entries.map((entry) {
                    final index = entry.key;
                    final metric = entry.value;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: index < data.sharedMetrics.length - 1 ? 8 : 0,
                        ),
                        child: DadGlassCard(
                          palette: palette,
                          borderRadius: 20,
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                metric.icon,
                                size: 18,
                                color: metric.isAvailable
                                    ? palette.accentColor
                                    : palette.subtitleColor,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                metric.label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: palette.subtitleColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                metric.isAvailable
                                    ? metric.demoValue
                                    : 'Unavailable',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: metric.isAvailable
                                      ? palette.titleColor
                                      : palette.subtitleColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 20),
              // 3. Mood Updates & Trend Chart.
              Text(
                'Mood Updates',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 10),
              DadGlassCard(
                palette: palette,
                borderRadius: 24,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: data.moodHistory.map((entry) {
                        final barHeight = 20 + (entry.level * 44);
                        return Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                entry.emoji,
                                style: const TextStyle(fontSize: 18),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                width: 16,
                                height: barHeight,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  color: palette.accentColor.withValues(
                                    alpha: 0.72,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                entry.dayLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: palette.subtitleColor,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      data.moodSupportNote,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.42,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // 4. Nutrition & Daily Care Preview.
              Text(
                'Nutrition & Daily Care',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 10),
              DadGlassCard(
                palette: palette,
                borderRadius: 24,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.nutritionPreview,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Hydration Preview',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: palette.subtitleColor,
                          ),
                        ),
                        Text(
                          '${data.hydrationGlasses} / ${data.hydrationGoal} glasses (Demo)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: palette.accentColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: (data.hydrationGlasses / data.hydrationGoal)
                            .clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: palette.trackColor,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          palette.accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...data.dailyWellnessActivities.map(
                      (activity) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              size: 16,
                              color: palette.accentColor,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                activity,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: palette.subtitleColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // 5. Upcoming Appointments.
              Text(
                'Appointments',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 10),
              DadGlassCard(
                palette: palette,
                borderRadius: 24,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                child: Column(
                  children: List.generate(data.appointments.length, (index) {
                    final appt = data.appointments[index];
                    final isLast = index == data.appointments.length - 1;
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  color: palette.badgeFill,
                                ),
                                child: Icon(
                                  Icons.calendar_month_rounded,
                                  size: 18,
                                  color: palette.accentColor,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      appt.title,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    Text(
                                      '${appt.dateLabel} · ${appt.timeLabel} · ${appt.typeLabel}',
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
                        if (!isLast)
                          Divider(
                            height: 14,
                            thickness: 0.7,
                            color: palette.trackColor,
                          ),
                      ],
                    );
                  }),
                ),
              ),
              const SizedBox(height: 20),
              // 6. Health Records Preview.
              Text(
                'Health Records Preview',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 10),
              DadGlassCard(
                palette: palette,
                borderRadius: 24,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                child: Column(
                  children: List.generate(data.recordCategories.length, (
                    index,
                  ) {
                    final cat = data.recordCategories[index];
                    final isLast = index == data.recordCategories.length - 1;
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: cat.isShared
                                      ? palette.badgeFill
                                      : palette.trackColor,
                                ),
                                child: Icon(
                                  cat.icon,
                                  size: 18,
                                  color: cat.isShared
                                      ? palette.accentColor
                                      : palette.subtitleColor,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cat.title,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    Text(
                                      cat.statusLabel,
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
                        if (!isLast)
                          Divider(
                            height: 14,
                            thickness: 0.7,
                            color: palette.trackColor,
                          ),
                      ],
                    );
                  }),
                ),
              ),
              const SizedBox(height: 20),
              // 5. Partner Support Suggestions.
              Text(
                'Partner Support',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 10),
              ...data.supportSuggestions.map((item) {
                final isDone = _completedSuggestions.contains(item.id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: DadGlassCard(
                    palette: palette,
                    borderRadius: 20,
                    padding: const EdgeInsets.all(15),
                    onTap: () => _toggleSuggestion(item.id),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: palette.badgeFill,
                          ),
                          child: Icon(
                            isDone ? Icons.check_rounded : item.icon,
                            size: 18,
                            color: palette.accentColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.category,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.suggestion,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.38,
                                  color: palette.subtitleColor,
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
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Always communicate openly with Mom and respect her comfort and preferences.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: palette.subtitleColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
