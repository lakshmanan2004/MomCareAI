import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../health/kick_counter_screen.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import 'baby_development_data.dart';
import 'baby_names_screen.dart';

/// Complete Baby Development experience designed to live inside the Mom Portal
/// shell (reusing the persistent AppBar and Liquid Glass bottom navigation).
class BabyDevelopmentView extends StatefulWidget {
  const BabyDevelopmentView({
    super.key,
    this.initialWeek = 24,
  });

  final int initialWeek;

  @override
  State<BabyDevelopmentView> createState() => _BabyDevelopmentViewState();
}

class _BabyDevelopmentViewState extends State<BabyDevelopmentView> {
  late final ScrollController _weekScrollController;
  late int _selectedWeek;
  BabyDevelopmentLoadStatus _status = BabyDevelopmentLoadStatus.loading;
  BabyWeekReference? _weekData;
  final Set<int> _bookmarkedWeeks = {};

  static const double _weekChipWidth = 54.0;
  static const double _weekChipSpacing = 10.0;

  @override
  void initState() {
    super.initState();
    _selectedWeek = widget.initialWeek.clamp(
      BabyDevelopmentDataSource.minWeek,
      BabyDevelopmentDataSource.maxWeek,
    );
    _weekScrollController = ScrollController();
    _loadWeek(_selectedWeek);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToSelectedWeek(animate: false);
    });
  }

  @override
  void dispose() {
    _weekScrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant BabyDevelopmentView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialWeek == oldWidget.initialWeek ||
        widget.initialWeek == _selectedWeek) {
      return;
    }
    final nextWeek = widget.initialWeek.clamp(
      BabyDevelopmentDataSource.minWeek,
      BabyDevelopmentDataSource.maxWeek,
    );
    if (nextWeek != _selectedWeek) {
      _loadWeek(nextWeek);
    }
  }

  void _scrollToSelectedWeek({bool animate = true}) {
    if (!_weekScrollController.hasClients) return;
    final position = _weekScrollController.position;
    final itemExtent = _weekChipWidth + _weekChipSpacing;
    final targetOffset = ((_selectedWeek - 1) * itemExtent -
            (position.viewportDimension / 2) +
            (_weekChipWidth / 2))
        .clamp(0.0, position.maxScrollExtent);

    if (animate) {
      _weekScrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      _weekScrollController.jumpTo(targetOffset);
    }
  }

  Future<void> _loadWeek(int week) async {
    setState(() {
      _status = BabyDevelopmentLoadStatus.loading;
    });

    try {
      final data = await BabyDevelopmentDataSource.loadWeek(week);
      if (!mounted) return;
      setState(() {
        _selectedWeek = data.week;
        _weekData = data;
        _status = BabyDevelopmentLoadStatus.ready;
      });
      _scrollToSelectedWeek();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = BabyDevelopmentLoadStatus.error;
      });
    }
  }

  void _toggleBookmark(int week) {
    setState(() {
      if (_bookmarkedWeeks.contains(week)) {
        _bookmarkedWeeks.remove(week);
      } else {
        _bookmarkedWeeks.add(week);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildPageTitleAndWeekControls(palette),
              const SizedBox(height: 16),
              if (_status == BabyDevelopmentLoadStatus.loading)
                _buildLoadingState(palette)
              else if (_status == BabyDevelopmentLoadStatus.error)
                _buildErrorState(palette)
              else if (_status == BabyDevelopmentLoadStatus.empty ||
                  _weekData == null)
                _buildEmptyState(palette)
              else
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  child: _buildReadyContent(palette, _weekData!),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPageTitleAndWeekControls(MomDashboardPalette palette) {
    final l10n = AppLocalizations.of(context);
    final trimester = l10n.trimesterLabel(_selectedWeek);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.yourBabyLabel,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: palette.subtitleColor,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                '${AppLocalizations.of(context).weekLabel} $_selectedWeek',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.7,
                  color: palette.titleColor,
                ),
              ),
            ),
            Text(
              trimester,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: palette.accentColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 68,
          child: ListView.separated(
            controller: _weekScrollController,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: BabyDevelopmentDataSource.maxWeek,
            separatorBuilder: (_, _) =>
                const SizedBox(width: _weekChipSpacing),
            itemBuilder: (context, index) {
              final week = index + 1;
              final isSelected = week == _selectedWeek;

              return GestureDetector(
                onTap: () {
                  if (week != _selectedWeek) {
                    _loadWeek(week);
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: _weekChipWidth,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: isSelected
                        ? palette.accentColor
                        : palette.glassFillGradient.first,
                    border: Border.all(
                      color: isSelected
                          ? palette.accentColor
                          : palette.glassBorder,
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isSelected
                            ? palette.accentColor.withValues(alpha: 0.30)
                            : palette.glassShadow.withValues(alpha: 0.08),
                        blurRadius: isSelected ? 14 : 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            l10n.weekShortLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? Colors.white.withValues(alpha: 0.92)
                                  : palette.subtitleColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$week',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color:
                                  isSelected ? Colors.white : palette.titleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildReadyContent(
    MomDashboardPalette palette,
    BabyWeekReference data,
  ) {
    final isBookmarked = _bookmarkedWeeks.contains(data.week);
    final progress =
        (data.week / BabyDevelopmentDataSource.maxWeek).clamp(0.0, 1.0);

    return Column(
      key: ValueKey<int>(data.week),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Baby Kick Counter shortcut card.
        MomGlassCard(
          palette: palette,
          borderRadius: 22,
          padding: const EdgeInsets.all(16),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const KickCounterScreen(),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.badgeFill,
                ),
                child: Icon(
                  Icons.touch_app_rounded,
                  size: 22,
                  color: palette.accentColor,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.of(context).kickCounterTitle,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppLocalizations.of(context).kickCounterSubtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.subtitleColor,
                      ),
                    ),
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
        const SizedBox(height: 16),
        // Baby Overview Glass Card.
        MomGlassCard(
          palette: palette,
          borderRadius: 28,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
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
                            data.trimesterLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.accentColor,
                            ),
                          ),
                        ),
                        if (data.isEducationalEstimate)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: palette.trackColor,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              AppLocalizations.of(context)
                                  .educationalEstimateLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: palette.subtitleColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: isBookmarked
                        ? AppLocalizations.of(context).removeBookmarkLabel
                        : AppLocalizations.of(context).bookmarkLabel,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _toggleBookmark(data.week),
                    icon: Icon(
                      isBookmarked
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      color: palette.accentColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                    '${AppLocalizations.of(context).weekLabel} ${data.week}',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.7,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppLocalizations.of(context)
                              .sizeOfLabel(data.sizeComparison.toLowerCase()),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: palette.accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  _AbstractBabyIllustration(palette: palette, week: data.week),
                ],
              ),
              const SizedBox(height: 14),
              // Horizontal Length & Weight row.
              Row(
                children: [
                  Expanded(
                    child: _MetricPill(
                      palette: palette,
                      label: AppLocalizations.of(context).lengthLabel,
                      value: data.estimatedLength,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricPill(
                      palette: palette,
                      label: AppLocalizations.of(context).weightLabel,
                      value: data.estimatedWeight,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: progress),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: value,
                      minHeight: 7,
                      backgroundColor: palette.trackColor,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(palette.accentColor),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          AppLocalizations.of(context).thisWeekBabyLabel,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: palette.titleColor,
          ),
        ),
        const SizedBox(height: 12),
        // Single clean glass card with hairline dividers.
        MomGlassCard(
          palette: palette,
          borderRadius: 24,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Column(
            children: List.generate(data.topics.length, (index) {
              final topic = data.topics[index];
              final isLast = index == data.topics.length - 1;

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: palette.badgeFill,
                          ),
                          child: Icon(
                            topic.icon,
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
                                AppLocalizations.of(context)
                                    .babyTopicTitle(topic.id, topic.title),
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                AppLocalizations.of(context)
                                    .babyTopicSummary(topic.id, topic.summary),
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
        const SizedBox(height: 22),
        Text(
          AppLocalizations.of(context).momsBodyThisWeekLabel,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: palette.titleColor,
          ),
        ),
        const SizedBox(height: 12),
        MomGlassCard(
          palette: palette,
          borderRadius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context)
                    .babyBodyChanges(data.momBodyChanges),
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.48,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: data.momBodySymptoms
                    .map(
                      (symptom) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: palette.trackColor,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          AppLocalizations.of(context).babySymptom(symptom),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.titleColor,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 15,
                    color: palette.accentColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Educational information only. Measurements and symptoms vary—consult your healthcare provider for personal guidance.',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        // Kick Counter & Baby Name Ideas cards.
        Row(
          children: [
            Expanded(
              child: MomGlassCard(
                palette: palette,
                borderRadius: 22,
                padding: const EdgeInsets.all(16),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const KickCounterScreen(),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: palette.badgeFill,
                      ),
                      child: Icon(
                        Icons.touch_app_rounded,
                        size: 20,
                        color: palette.accentColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Kick Counter',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Track baby movements',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MomGlassCard(
                palette: palette,
                borderRadius: 22,
                padding: const EdgeInsets.all(16),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const BabyNamesScreen(),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: palette.badgeFill,
                      ),
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        size: 20,
                        color: palette.accentColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Baby Name Ideas',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Explore & save names',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLoadingState(MomDashboardPalette palette) {
    return MomGlassCard(
      palette: palette,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              minHeight: 6,
              backgroundColor: palette.trackColor,
              valueColor: AlwaysStoppedAnimation<Color>(palette.accentColor),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context).loadingWeekLabel(_selectedWeek),
            style: TextStyle(fontSize: 14, color: palette.subtitleColor),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(MomDashboardPalette palette) {
    return MomGlassCard(
      palette: palette,
      padding: const EdgeInsets.all(24),
      child: Text(
        AppLocalizations.of(context).noDevelopmentDetailsLabel,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, color: palette.subtitleColor),
      ),
    );
  }

  Widget _buildErrorState(MomDashboardPalette palette) {
    return MomGlassCard(
      palette: palette,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            AppLocalizations.of(context).unableToLoadWeekLabel,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.titleColor,
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => _loadWeek(_selectedWeek),
            child: Text(
              AppLocalizations.of(context).tryAgainLabel,
              style: TextStyle(color: palette.accentColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.palette,
    required this.label,
    required this.value,
  });

  final MomDashboardPalette palette;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: palette.trackColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: palette.subtitleColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: palette.titleColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _AbstractBabyIllustration extends StatefulWidget {
  const _AbstractBabyIllustration({required this.palette, required this.week});

  final MomDashboardPalette palette;
  final int week;

  @override
  State<_AbstractBabyIllustration> createState() =>
      _AbstractBabyIllustrationState();
}

class _AbstractBabyIllustrationState extends State<_AbstractBabyIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final growth = (0.94 + (widget.week / 40).clamp(0.0, 1.0) * 0.10);
    return SizedBox(
      width: 82,
      height: 82,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final wave = Curves.easeInOut.transform(_controller.value);
          final pulse = 1.0 + (0.045 * math.sin(_controller.value * math.pi * 2));
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: 0.78 + (wave * 0.25),
                child: Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: palette.accentColor.withValues(
                        alpha: (0.24 * (1 - wave)).clamp(0.0, 1.0),
                      ),
                      width: 1.4,
                    ),
                  ),
                ),
              ),
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.trackColor,
                  border: Border.all(
                    color: palette.accentColor.withValues(alpha: 0.25),
                    width: 1.4,
                  ),
                ),
              ),
              Transform.scale(
                scale: growth * pulse,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.badgeFill,
                  ),
                  child: Icon(
                    Icons.favorite_rounded,
                    size: 28,
                    color: palette.accentColor,
                  ),
                ),
              ),
              Positioned(
                right: 4,
                top: 6,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.scaffoldBackground,
                    border: Border.all(color: palette.glassBorder, width: 1),
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 12,
                    color: palette.accentColor,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
