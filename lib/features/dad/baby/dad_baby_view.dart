import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../home/dad_dashboard_palette.dart';
import '../home/widgets/dad_glass_card.dart';
import 'dad_baby_data.dart';

/// Detailed Baby Development view for the Dad Portal's Baby tab (Phase 2).
class DadBabyView extends StatefulWidget {
  const DadBabyView({
    super.key,
    this.initialWeek = 24,
    this.memories = DadBabyDataSource.sampleMemories,
    this.isAuthenticated = false,
  });

  final int initialWeek;
  final List<DadBabyMemoryPreview> memories;
  final bool isAuthenticated;

  @override
  State<DadBabyView> createState() => _DadBabyViewState();
}

class _DadBabyViewState extends State<DadBabyView> {
  late final ScrollController _weekScrollController;
  late int _selectedWeek;
  List<DadPrepChecklistItem> _prepChecklist =
      List<DadPrepChecklistItem>.from(DadBabyDataSource.defaultPrepChecklist);

  static const double _weekChipWidth = 54.0;
  static const double _weekChipSpacing = 10.0;

  void _togglePrepItem(String id) {
    setState(() {
      _prepChecklist = _prepChecklist
          .map((item) =>
              item.id == id ? item.copyWith(isDone: !item.isDone) : item)
          .toList();
    });
  }

  @override
  void initState() {
    super.initState();
    _selectedWeek = widget.initialWeek.clamp(
      DadBabyDataSource.minWeek,
      DadBabyDataSource.maxWeek,
    );
    _weekScrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToSelectedWeek(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant DadBabyView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialWeek != widget.initialWeek) {
      final nextWeek = widget.initialWeek.clamp(
        DadBabyDataSource.minWeek,
        DadBabyDataSource.maxWeek,
      );
      if (nextWeek != _selectedWeek) {
        setState(() => _selectedWeek = nextWeek);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollToSelectedWeek(animate: false);
        });
      }
    }
  }

  @override
  void dispose() {
    _weekScrollController.dispose();
    super.dispose();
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
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      _weekScrollController.jumpTo(targetOffset);
    }
  }

  void _selectWeek(int week) {
    if (week == _selectedWeek) return;
    setState(() {
      _selectedWeek = week;
    });
    _scrollToSelectedWeek();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = DadDashboardPalette.fromBrightness(isDark);
    final isTamil = AppLocalizations.of(context).isTamil;
    final info = DadBabyDataSource.weekInfo(_selectedWeek);
    final percent = (info.progress * 100).round();

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Title & Demo Data badge.
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isTamil ? 'குழந்தை வளர்ச்சி' : 'Baby Development',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        color: palette.titleColor,
                      ),
                    ),
                  ),
                  if (!widget.isAuthenticated)
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: palette.trackColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Demo Data',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: palette.subtitleColor,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              // Weekly Timeline horizontal selector.
              SizedBox(
                height: 68,
                child: ListView.separated(
                  controller: _weekScrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: DadBabyDataSource.maxWeek,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: _weekChipSpacing),
                  itemBuilder: (context, index) {
                    final week = index + 1;
                    final isSelected = week == _selectedWeek;

                    return GestureDetector(
                      onTap: () => _selectWeek(week),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        width: _weekChipWidth,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          color: isSelected
                              ? palette.accentColor
                              : palette.glassFill,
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
                                  'Wk',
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
                                    color: isSelected
                                        ? Colors.white
                                        : palette.titleColor,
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
              const SizedBox(height: 16),
              // Pregnancy Overview & Baby Size Card.
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                child: Column(
                  key: ValueKey<int>(info.week),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DadGlassCard(
                      palette: palette,
                      borderRadius: 28,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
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
                                  info.trimesterLabel,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: palette.accentColor,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                info.expectedDueDateLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: palette.subtitleColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Week ${info.week} · Day ${info.dayOfWeek}',
                                      style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.6,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Size of a ${info.sizeComparison.toLowerCase()}',
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: palette.badgeFill,
                                  border: Border.all(
                                    color: palette.accentColor
                                        .withValues(alpha: 0.28),
                                    width: 1.4,
                                  ),
                                ),
                                child: Icon(
                                  Icons.crib_rounded,
                                  size: 34,
                                  color: palette.accentColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Pregnancy Progress',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: palette.subtitleColor,
                                ),
                              ),
                              Text(
                                '$percent% · ${info.week}/${DadBabyDataSource.maxWeek} wks',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: palette.titleColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: info.progress,
                              minHeight: 7,
                              backgroundColor: palette.trackColor,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                palette.accentColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Weekly Development Card.
                    DadGlassCard(
                      palette: palette,
                      borderRadius: 24,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Weekly Development',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            info.overview,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.42,
                              color: palette.subtitleColor,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Growth Highlights',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...info.growthHighlights.map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 16,
                                    color: palette.accentColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      item,
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.4,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            isTamil ? 'மைல்கற்கள்' : 'Milestones',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: info.milestones
                                .map(
                                  (m) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.badgeFill,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text(
                                      m,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'What\'s Changing This Week',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            info.weeklyChanges,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.42,
                              color: palette.subtitleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (!widget.isAuthenticated || widget.memories.isNotEmpty) ...[
              const SizedBox(height: 16),
              // Baby Memories Preview Card.
              Text(
                isTamil ? 'குழந்தை நினைவுகள்' : 'Baby Memories Preview',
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
                child: widget.memories.isEmpty
                    ? Column(
                        children: [
                          Icon(
                            Icons.photo_album_outlined,
                            size: 32,
                            color: palette.accentColor,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No memories saved yet',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Shared milestone photos and notes from Mom will appear here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.subtitleColor,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        children: List.generate(widget.memories.length, (index) {
                          final mem = widget.memories[index];
                          final isLast = index == widget.memories.length - 1;
                          return Column(
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: palette.badgeFill,
                                      ),
                                      child: Icon(
                                        mem.icon,
                                        size: 18,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            mem.title,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: palette.titleColor,
                                            ),
                                          ),
                                          Text(
                                            mem.dateLabel,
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
              ],
              const SizedBox(height: 18),
              // Delivery Preparation Preview (Hospital Bag & Documents).
              _buildDeliveryPrepSection(palette),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeliveryPrepSection(DadDashboardPalette palette) {
    final isTamil = AppLocalizations.of(context).isTamil;
    final completed = _prepChecklist.where((item) => item.isDone).length;
    final progress = _prepChecklist.isEmpty
        ? 0.0
        : (completed / _prepChecklist.length).clamp(0.0, 1.0);

    final hospitalItems =
        _prepChecklist.where((i) => i.category == 'Hospital Bag').toList();
    final documentItems = _prepChecklist
        .where((i) => i.category == 'Important Documents')
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isTamil ? 'பிரசவத் தயாரிப்பு' : 'Delivery Preparation Preview',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
            ),
            Text(
              isTamil
                  ? '$completed/${_prepChecklist.length} தயார்'
                  : '$completed/${_prepChecklist.length} ready',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: palette.accentColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        DadGlassCard(
          palette: palette,
          borderRadius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: palette.trackColor,
                  valueColor:
                      AlwaysStoppedAnimation<Color>(palette.accentColor),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isTamil ? 'மருத்துவமனைப் பை பட்டியல்' : 'Hospital Bag Checklist',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 6),
              ...hospitalItems.map(
                (item) => _buildPrepRow(palette, item),
              ),
              const SizedBox(height: 12),
              Text(
                isTamil ? 'முக்கிய ஆவணங்கள்' : 'Important Documents',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 6),
              ...documentItems.map(
                (item) => _buildPrepRow(palette, item),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPrepRow(
    DadDashboardPalette palette,
    DadPrepChecklistItem item,
  ) {
    return InkWell(
      onTap: () => _togglePrepItem(item.id),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              item.isDone
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: item.isDone ? palette.accentColor : palette.subtitleColor,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                item.title,
                style: TextStyle(
                  fontSize: 13.5,
                  decoration: item.isDone
                      ? TextDecoration.lineThrough
                      : TextDecoration.none,
                  color:
                      item.isDone ? palette.subtitleColor : palette.titleColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
