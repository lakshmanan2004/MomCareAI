import '../notifications/family_activity_screen.dart';

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_locale_controller.dart';
import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/portal_background_controller.dart';
import '../../../app/theme/theme_controller.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/data/pregnancy_calculations.dart';
import '../../../core/utils/phone_dialer.dart';
import '../../authentication/auth_controller.dart';
import '../../authentication/pregnancy_setup_screen.dart';
import '../../postpartum/postpartum_dashboard_screen.dart';
import '../../postpartum/postpartum_store.dart';
import '../ai_assistant/mom_assistant_models.dart';
import '../ai_assistant/mom_assistant_view.dart';
import '../baby/baby_development_view.dart';
import '../delivery/delivery_preparation_screen.dart';
import '../delivery/delivery_preparation_store.dart';
import '../health/appointments_screen.dart';
import '../health/doctor_questions_screen.dart';
import '../health/health_entry_screen.dart';
import '../health/health_records_screen.dart';
import '../health/health_tracking_store.dart';
import '../health/kick_counter_screen.dart';
import '../health/mom_health_data.dart';
import '../health/mom_health_view.dart';
import '../health/mood_tracker_screen.dart';
import '../health/nutrition_diet_view.dart';
import '../health/pregnancy_tracker_screen.dart';
import '../memories/memories_checklist_store.dart';
import '../memories/pregnancy_checklist_screen.dart';
import '../memories/pregnancy_memories_screen.dart';
import '../notifications/notifications_center_screen.dart';
import '../notifications/notifications_store.dart';
import '../profile/mom_profile_view.dart';
import 'mom_dashboard_data.dart';
import 'mom_dashboard_palette.dart';
import 'mom_feature_placeholder_screen.dart';
import 'mom_glass_card.dart';
import 'widgets/liquid_glass_bottom_nav.dart';
import 'widgets/mom_portal_header.dart';

/// Main Mom Portal Dashboard with Liquid Glass UI, floating bottom navigation,
/// interactive wellness tracking, and live Light/Dark mode switching.
class MomHomeScreen extends StatefulWidget {
  const MomHomeScreen({super.key, this.familyContextStore});

  final FamilyContextStore? familyContextStore;

  @override
  State<MomHomeScreen> createState() => _MomHomeScreenState();
}

class _MomHomeScreenState extends State<MomHomeScreen>
    with WidgetsBindingObserver {
  List<LiquidGlassNavItem> _localizedNavItems(AppLocalizations l10n) => [
    LiquidGlassNavItem(label: l10n.navHome, icon: Icons.home_rounded),
    LiquidGlassNavItem(label: l10n.navBaby, icon: Icons.crib_rounded),
    LiquidGlassNavItem(label: l10n.navHealth, icon: Icons.favorite_rounded),
    LiquidGlassNavItem(label: l10n.navAi, icon: Icons.auto_awesome_rounded),
    LiquidGlassNavItem(label: l10n.navProfile, icon: Icons.person_rounded),
  ];

  late final PageController _pageController;
  final ValueNotifier<MomHealthTab> _healthTabNotifier =
      ValueNotifier<MomHealthTab>(MomHealthTab.tracker);
  int _selectedTabIndex = 0;
  double _pageProgress = 0.0;
  bool _isProgrammaticPageChange = false;
  bool _showAllFeatures = false;
  MomDashboardLoadStatus _status = MomDashboardLoadStatus.loading;
  MomDashboardData? _data;

  late int _waterGlasses;
  late List<MomWellnessChecklistItem> _checklist;

  bool get _useBackendStore =>
      widget.familyContextStore != null ||
      AuthController.instance.isAuthenticated;

  FamilyContextStore get _familyStore =>
      widget.familyContextStore ?? FamilyContextStore.shared;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController()..addListener(_onPageScroll);
    _waterGlasses = 0;
    _checklist = const [];
    if (_useBackendStore) {
      _familyStore.addListener(_onFamilyStoreChanged);
      LocalHealthTrackingStore.instance.addListener(_onBackendWellnessChanged);
      LocalMemoriesChecklistStore.instance.addListener(
        _onBackendWellnessChanged,
      );
    }
    _loadDashboard();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _useBackendStore) {
      _familyStore.loadAll(forceRefresh: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_useBackendStore) {
      _familyStore.removeListener(_onFamilyStoreChanged);
      LocalHealthTrackingStore.instance.removeListener(
        _onBackendWellnessChanged,
      );
      LocalMemoriesChecklistStore.instance.removeListener(
        _onBackendWellnessChanged,
      );
    }
    _healthTabNotifier.dispose();
    _pageController.removeListener(_onPageScroll);
    _pageController.dispose();
    super.dispose();
  }

  void _onFamilyStoreChanged() {
    if (!mounted || !_useBackendStore) return;
    _applyFamilyStoreState();
  }

  void _onBackendWellnessChanged() {
    if (!mounted || !_useBackendStore || _data == null) return;
    final health = LocalHealthTrackingStore.instance;
    final store = LocalMemoriesChecklistStore.instance;
    final checklist = store.tasks
        .where((item) => item.category == ChecklistCategory.dailyWellness)
        .map(
          (item) => MomWellnessChecklistItem(
            id: item.id,
            title: item.title,
            isDone: store.isTaskEffectivelyCompleted(item),
          ),
        )
        .toList(growable: false);
    setState(() {
      _waterGlasses = health.todayWaterTotalGlasses;
      _checklist = checklist;
      _data = MomDashboardData(
        overview: _data!.overview,
        quickFeatures: _data!.quickFeatures,
        dailyTip: _data!.dailyTip,
        waterGlasses: _waterGlasses,
        waterGoal: health.waterTargetGlasses,
        checklist: checklist,
        isSampleData: false,
      );
    });
  }

  void _applyFamilyStoreState() {
    if (_familyStore.isLoading && !_familyStore.hasLoaded) {
      setState(() => _status = MomDashboardLoadStatus.loading);
      return;
    }
    if (_familyStore.errorMessage != null) {
      setState(() => _status = MomDashboardLoadStatus.error);
      return;
    }
    final pregnancy = _familyStore.pregnancyProfile;
    if (pregnancy == null) {
      setState(() {
        _data = null;
        _status = MomDashboardLoadStatus.empty;
      });
      return;
    }

    final stats = PregnancyCalculations.calculate(
      lastMenstrualPeriod: pregnancy.lastMenstrualPeriod,
      expectedDueDate: pregnancy.expectedDueDate,
    );

    setState(() {
      _data = MomDashboardData(
        isSampleData: false,
        overview: MomPregnancyOverview(
          currentWeek: stats.currentWeek,
          extraDays: stats.dayInWeek,
          totalWeeks: 40,
          trimesterLabel: stats.trimesterLabel,
          daysRemaining: stats.daysRemaining,
          daysPastDue: stats.daysPastDue,
          babySizeComparison: stats.babySizeComparison,
          isSampleData: false,
          expectedDueDate: stats.expectedDueDate,
        ),
        quickFeatures: MomDashboardDataSource.defaultQuickFeatures,
        dailyTip: '',
        waterGlasses: LocalHealthTrackingStore.instance.todayWaterTotalGlasses,
        waterGoal: LocalHealthTrackingStore.instance.waterTargetGlasses,
        checklist: LocalMemoriesChecklistStore.instance.tasks
            .where((item) => item.category == ChecklistCategory.dailyWellness)
            .map(
              (item) => MomWellnessChecklistItem(
                id: item.id,
                title: item.title,
                isDone: LocalMemoriesChecklistStore.instance
                    .isTaskEffectivelyCompleted(item),
              ),
            )
            .toList(growable: false),
      );
      _waterGlasses = _data!.waterGlasses;
      _checklist = List<MomWellnessChecklistItem>.from(_data!.checklist);
      _status = MomDashboardLoadStatus.ready;
    });
  }

  void _onPageScroll() {
    if (_isProgrammaticPageChange || !_pageController.hasClients) return;
    final page = _pageController.page;
    if (page != null && (page - _pageProgress).abs() > 0.001) {
      setState(() {
        _pageProgress = page;
      });
    }
  }

  Future<void> _selectDestination(int index) async {
    if (index == _selectedTabIndex) return;
    if (index == 0 && _useBackendStore) {
      unawaited(_familyStore.loadAll(forceRefresh: true));
    }
    setState(() {
      _selectedTabIndex = index;
      _isProgrammaticPageChange = true;
    });

    if (_pageController.hasClients) {
      await _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    }

    if (!mounted) return;
    setState(() {
      _pageProgress = index.toDouble();
      _isProgrammaticPageChange = false;
    });
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _status = MomDashboardLoadStatus.loading;
    });

    if (_useBackendStore) {
      try {
        await _familyStore
            .loadAll(forceRefresh: true)
            .timeout(const Duration(seconds: 12));
        if (!mounted) return;
        _applyFamilyStoreState();
      } on TimeoutException {
        if (!mounted) return;
        setState(() => _status = MomDashboardLoadStatus.error);
      } catch (_) {
        if (!mounted) return;
        _applyFamilyStoreState();
        if (_status == MomDashboardLoadStatus.loading) {
          setState(() => _status = MomDashboardLoadStatus.error);
        }
      }
      return;
    }

    try {
      final loaded = await MomDashboardDataSource.loadDashboard();
      if (!mounted) return;
      setState(() {
        _data = loaded;
        _waterGlasses = loaded.waterGlasses;
        _checklist = List<MomWellnessChecklistItem>.from(loaded.checklist);
        _status = MomDashboardLoadStatus.ready;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = MomDashboardLoadStatus.error;
      });
    }
  }

  MomPregnancyContext? _buildMomPregnancyContext() {
    final pregnancy = _useBackendStore ? _familyStore.pregnancyProfile : null;
    final lang = AppLocaleController.isTamil ? 'ta' : 'en';
    if (pregnancy == null) {
      return MomPregnancyContext(preferredLanguage: lang);
    }
    final stats = PregnancyCalculations.calculate(
      lastMenstrualPeriod: pregnancy.lastMenstrualPeriod,
      expectedDueDate: pregnancy.expectedDueDate,
    );
    return MomPregnancyContext(
      week: stats.currentWeek,
      trimester: stats.trimesterLabel,
      preferredLanguage: lang,
    );
  }

  void _updateWater(int delta) {
    if (_useBackendStore) {
      final health = LocalHealthTrackingStore.instance;
      if (delta > 0) {
        health.addWaterEntry(delta);
      } else if (delta < 0 && health.todayWaterTotalGlasses > 0) {
        health.undoLastWaterEntry();
      }
      return;
    }
    final goal = _data?.waterGoal ?? 8;
    setState(() {
      _waterGlasses = (_waterGlasses + delta).clamp(0, goal + 4);
    });
  }

  void _toggleChecklistItem(String id) {
    if (_useBackendStore) {
      LocalMemoriesChecklistStore.instance.toggleTask(id);
      return;
    }
    setState(() {
      _checklist = _checklist
          .map(
            (item) =>
                item.id == id ? item.copyWith(isDone: !item.isDone) : item,
          )
          .toList();
    });
  }

  void _openFeature(MomQuickFeature feature) {
    if (feature.id == 'baby_development') {
      _selectDestination(1);
      return;
    }
    if (feature.id == 'nutrition_diet') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const NutritionDashboardScreen(),
        ),
      );
      return;
    }
    if (feature.id == 'mood_tracker') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const MoodTrackerScreen()),
      );
      return;
    }
    if (feature.id == 'kick_counter') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const KickCounterScreen()),
      );
      return;
    }
    if (feature.id == 'pregnancy_tracker') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PregnancyTrackerScreen()),
      );
      return;
    }
    if (feature.id == 'health_records') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const HealthRecordsScreen()),
      );
      return;
    }
    if (feature.id == 'baby_development') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const BabyDevelopmentView()),
      );
      return;
    }
    if (feature.id == 'nutrition_diet') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const NutritionDashboardScreen(),
        ),
      );
      return;
    }
    if (feature.id == 'appointments') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const AppointmentsDashboardScreen(),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => MomFeaturePlaceholderScreen(
          title: feature.title,
          description: '${feature.description} — dedicated view coming soon.',
          icon: feature.icon,
        ),
      ),
    );
  }

  void _openNotificationsCenter() {
    if (AuthController.instance.isAuthenticated) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const FamilyActivityScreen(page: ActivityPage.inbox),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const NotificationsCenterScreen(),
      ),
    );
  }

  Future<void> _openFamilyTasks() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const FamilyActivityScreen(page: ActivityPage.tasks),
      ),
    );
    if (mounted && _useBackendStore) {
      await _familyStore.loadAll(forceRefresh: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);

    final overlayStyle = isDark
        ? SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
          )
        : SystemUiOverlayStyle.dark.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.dark,
          );

    return PopScope(
      canPop: _selectedTabIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedTabIndex != 0) {
          _selectDestination(0);
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: Scaffold(
          backgroundColor: palette.scaffoldBackground,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final shortestSide = math.min(
                constraints.maxWidth,
                constraints.maxHeight,
              );

              return SizedBox.expand(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      stops: const [0.0, 0.48, 1.0],
                      colors: palette.backgroundGradient,
                    ),
                  ),
                  child: Stack(
                    children: [
                      _buildAmbientBackground(palette, shortestSide),
                      Column(
                        children: [
                          AnimatedBuilder(
                            animation: Listenable.merge([
                              LocalNotificationsStore.instance,
                              _familyStore,
                            ]),
                            builder: (context, _) {
                              return MomPortalHeader(
                                palette: palette,
                                unreadNotificationCount: _useBackendStore
                                    ? _familyStore.notifications
                                          .where((n) => n['read'] != true)
                                          .length
                                    : LocalNotificationsStore
                                          .instance
                                          .unreadCount,
                                onNotificationsTap: _openNotificationsCenter,
                                onProfileTap: () => _selectDestination(4),
                                onThemeToggleTap: () =>
                                    AppThemeController.toggleBrightness(
                                      brightness,
                                    ),
                              );
                            },
                          ),
                          Expanded(
                            child: PageView(
                              controller: _pageController,
                              physics: const BouncingScrollPhysics(),
                              onPageChanged: (index) {
                                if (!_isProgrammaticPageChange) {
                                  setState(() {
                                    _selectedTabIndex = index;
                                  });
                                }
                              },
                              children: [
                                _KeepAliveTabPage(
                                  child: _buildHomeTab(
                                    palette,
                                    constraints.maxWidth,
                                  ),
                                ),
                                _KeepAliveTabPage(
                                  child: BabyDevelopmentView(
                                    // Authenticated dashboards are the source
                                    // of truth; retain the preview default
                                    // only when no live pregnancy is loaded.
                                    initialWeek:
                                        _data?.overview.currentWeek ?? 24,
                                  ),
                                ),
                                _KeepAliveTabPage(
                                  child: MomHealthView(
                                    tabNotifier: _healthTabNotifier,
                                  ),
                                ),
                                _KeepAliveTabPage(
                                  child: MomAssistantView(
                                    pregnancyContext:
                                        _buildMomPregnancyContext(),
                                  ),
                                ),
                                const _KeepAliveTabPage(
                                  child: MomProfileView(),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 0,
                        child: SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: ValueListenableBuilder<Locale>(
                              valueListenable: AppLocaleController.locale,
                              builder: (context, locale, _) {
                                final l10n = AppLocalizations(locale);
                                return LiquidGlassBottomNavBar(
                                  items: _localizedNavItems(l10n),
                                  selectedIndex: _selectedTabIndex,
                                  externalPageProgress: _pageProgress,
                                  onDestinationSelected: _selectDestination,
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildAmbientBackground(
    MomDashboardPalette palette,
    double shortestSide,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overlayAlpha = isDark ? 0.46 : 0.22;
    final largeCircle = (shortestSide * 0.86).clamp(240.0, 360.0);
    final mediumCircle = (shortestSide * 0.54).clamp(160.0, 240.0);

    return ValueListenableBuilder<String>(
      valueListenable: PortalBackgroundController.momBg,
      builder: (context, bgMode, _) {
        if (bgMode == PortalBackgroundController.artworkMode) {
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/mom_theme_bg.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: palette.backgroundGradient
                        .map((c) => c.withValues(alpha: overlayAlpha))
                        .toList(),
                  ),
                ),
              ),
            ],
          );
        }
        return Stack(
          children: [
            Positioned(
              top: -largeCircle * 0.30,
              right: -largeCircle * 0.24,
              child: _glowCircle(largeCircle, palette.topGlow),
            ),
            Positioned(
              bottom: -largeCircle * 0.25,
              left: -largeCircle * 0.26,
              child: _glowCircle(largeCircle, palette.bottomGlow),
            ),
            Positioned(
              top: largeCircle * 0.48,
              left: -mediumCircle * 0.40,
              child: _glowCircle(mediumCircle, palette.highlightGlow),
            ),
          ],
        );
      },
    );
  }

  Widget _glowCircle(double size, Color color) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 32, sigmaY: 32),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
    );
  }

  String _timeBasedGreeting(BuildContext context) {
    final isTamil = AppLocalizations.of(context).isTamil;
    final hour = DateTime.now().hour;
    if (hour < 12) {
      return isTamil ? 'காலை வணக்கம் அம்மா!' : 'Good Morning Mom!';
    }
    if (hour < 17) {
      return isTamil ? 'மதிய வணக்கம் அம்மா!' : 'Good Afternoon Mom!';
    }
    if (hour < 21) {
      return isTamil ? 'மாலை வணக்கம் அம்மா!' : 'Good Evening Mom!';
    }
    return isTamil ? 'இனிய இரவு அம்மா!' : 'Good Night Mom!';
  }

  Widget _buildHomeTab(MomDashboardPalette palette, double screenWidth) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 112),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _timeBasedGreeting(context),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      AppLocalizations.of(context).homeSubtitle,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (_useBackendStore &&
                  (_status == MomDashboardLoadStatus.ready ||
                      _status == MomDashboardLoadStatus.empty) &&
                  (_data == null ||
                      _familyStore.userProfile?.actualDeliveryDate != null))
                TextButton.icon(
                  icon: const Icon(Icons.event),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const AppointmentsDashboardScreen(),
                    ),
                  ),
                  label: Text(
                    AppLocalizations.of(context).isTamil
                        ? 'சந்திப்புகள்'
                        : 'Appointments',
                  ),
                ),
              if (_status == MomDashboardLoadStatus.loading)
                _buildLoadingState(palette)
              else if (_status == MomDashboardLoadStatus.error)
                _buildErrorState(palette)
              else if (_useBackendStore &&
                  _familyStore.userProfile?.actualDeliveryDate != null)
                _buildPostpartumHomeCard(
                  palette,
                  _familyStore.userProfile!.actualDeliveryDate!,
                )
              else if (_status == MomDashboardLoadStatus.empty || _data == null)
                _buildEmptyState(palette)
              else ...[
                _buildPregnancyOverviewCard(palette, _data!.overview),
                AnimatedBuilder(
                  animation: LocalHealthTrackingStore.instance,
                  builder: (context, _) {
                    final nextAppt = LocalHealthTrackingStore
                        .instance
                        .nearestUpcomingAppointment;
                    if (nextAppt == null) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: MomGlassCard(
                        palette: palette,
                        borderRadius: 22,
                        padding: const EdgeInsets.all(16),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => AppointmentDetailsScreen(
                              appointmentId: nextAppt.id,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                color: palette.badgeFill,
                              ),
                              child: Icon(
                                Icons.calendar_month_rounded,
                                color: palette.accentColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppLocalizations.of(context).isTamil
                                        ? 'அடுத்த சந்திப்பு'
                                        : 'Next Appointment',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: palette.accentColor,
                                    ),
                                  ),
                                  Text(
                                    nextAppt.reminderAt?.isBefore(
                                              DateTime.now(),
                                            ) ==
                                            true
                                        ? '${AppLocalizations.of(context).isTamil ? "நினைவூட்டல்" : "Reminder"} · ${nextAppt.doctorName}'
                                        : '${nextAppt.doctorName} · ${nextAppt.hospitalName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: palette.titleColor,
                                    ),
                                  ),
                                  Text(
                                    '${formatRecordDate(nextAppt.dateTime)} · ${formatEntryTime(nextAppt.dateTime)}',
                                    style: TextStyle(
                                      fontSize: 12,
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
                    );
                  },
                ),
                if (AuthController.instance.isAuthenticated &&
                    _familyStore.family?.dadUid != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: MomGlassCard(
                      palette: palette,
                      borderRadius: 22,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          title: Text(
                            AppLocalizations.of(context).isTamil
                                ? 'குடும்பப் பணிகள்'
                                : 'Family tasks',
                          ),
                          subtitle: _familyStore.activeTasks.isEmpty
                              ? null
                              : Builder(
                                  builder: (ctx) {
                                    final tasks = _familyStore.activeTasks;
                                    final done = tasks
                                        .where(
                                          FamilyContextStore
                                              .isTaskCompletedForDay,
                                        )
                                        .length;
                                    final pending = tasks.length - done;
                                    final isTa = AppLocalizations.of(ctx).isTamil;
                                    final text = pending == 0
                                        ? (isTa
                                              ? 'இன்று அனைத்தும் முடிந்தது ($done)'
                                              : 'All $done done today')
                                        : (isTa
                                              ? 'இன்று $pending நிலுவை · $done/${tasks.length} முடிந்தது'
                                              : '$pending pending today · $done/${tasks.length} done');
                                    return Text(text);
                                  },
                                ),
                          leading: Icon(
                            Icons.checklist,
                            color: palette.accentColor,
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: palette.subtitleColor,
                          ),
                          onTap: _openFamilyTasks,
                        ),
                      ),
                    ),
                  ),
                if (_useBackendStore && _familyStore.reminders.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: MomGlassCard(
                      palette: palette,
                      borderRadius: 22,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          leading: Icon(
                            Icons.notifications_active_outlined,
                            color: palette.accentColor,
                          ),
                          title: Text(
                            AppLocalizations.of(context).isTamil
                                ? 'தனிப்பட்ட நினைவூட்டல்கள்'
                                : 'Personal reminders',
                          ),
                          subtitle: Builder(
                            builder: (context) {
                              final now = DateTime.now();
                              var upcoming = 0;
                              var overdue = 0;
                              for (final r in _familyStore.reminders) {
                                if (r['completed'] == true) continue;
                                final at = DateTime.tryParse(
                                  (r['remind_at'] ?? '').toString(),
                                )?.toLocal();
                                if (at != null && at.isBefore(now)) {
                                  overdue++;
                                } else {
                                  upcoming++;
                                }
                              }
                              final isTamil =
                                  AppLocalizations.of(context).isTamil;
                              final label = upcoming > 0 && overdue > 0
                                  ? (isTamil
                                        ? '$upcoming வரவிருப்பவை · $overdue கடந்தவை'
                                        : '$upcoming upcoming · $overdue overdue')
                                  : overdue > 0
                                  ? (isTamil
                                        ? '$overdue கடந்தவை'
                                        : '$overdue overdue')
                                  : upcoming > 0
                                  ? (isTamil
                                        ? '$upcoming வரவிருப்பவை'
                                        : '$upcoming upcoming')
                                  : (isTamil
                                        ? 'எல்லாம் முடிந்தது'
                                        : 'All caught up');
                              return Text(
                                label,
                                style: overdue > 0 && upcoming == 0
                                    ? const TextStyle(color: Color(0xFFD9385A))
                                    : null,
                              );
                            },
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: palette.subtitleColor,
                          ),
                          onTap: () {
                            _healthTabNotifier.value = MomHealthTab.reminders;
                            _selectDestination(2);
                          },
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                _buildSectionHeader(
                  palette: palette,
                  title: AppLocalizations.of(context).quickAccess,
                ),
                const SizedBox(height: 12),
                Builder(
                  builder: (ctx) {
                    final l10n = AppLocalizations.of(ctx);
                    final allFeatures = _data!.quickFeatures;
                    final primaryFeatures = allFeatures.take(4).toList();
                    final extraFeatures = allFeatures.skip(4).toList();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildQuickAccessGrid(
                          palette,
                          primaryFeatures,
                          screenWidth,
                        ),
                        if (extraFeatures.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          if (_showAllFeatures) ...[
                            _buildQuickAccessGrid(
                              palette,
                              extraFeatures,
                              screenWidth,
                            ),
                            const SizedBox(height: 6),
                          ],
                          Align(
                            alignment: Alignment.center,
                            child: TextButton.icon(
                              onPressed: () => setState(
                                () => _showAllFeatures = !_showAllFeatures,
                              ),
                              icon: Icon(
                                _showAllFeatures
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 20,
                                color: palette.accentColor,
                              ),
                              label: Text(
                                _showAllFeatures
                                    ? (l10n.isTamil
                                          ? 'குறைவாகக் காட்டு'
                                          : 'Show Less')
                                    : (l10n.isTamil
                                          ? 'அனைத்து அம்சங்களையும் காண்க'
                                          : 'View All Features'),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: palette.accentColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),
                _buildSectionHeader(
                  palette: palette,
                  title: AppLocalizations.of(context).dailyWellness,
                  badgeLabel: _data!.isSampleData
                      ? AppLocalizations.of(context).samplePreview
                      : null,
                ),
                const SizedBox(height: 12),
                _buildDailyWellnessSection(palette, _data!),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    AppLocalizations.of(context).isTamil
                        ? 'இந்தத் தகவல்கள் பொது வழிகாட்டுதலுக்கானவை மட்டுமே; மருத்துவ நோயறிதல் அல்ல.'
                        : 'Information shown is general guidance only and not a medical diagnosis.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: palette.subtitleColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPregnancyOverviewCard(
    MomDashboardPalette palette,
    MomPregnancyOverview overview,
  ) {
    final percent = (overview.progress * 100).round();

    return MomGlassCard(
      palette: palette,
      borderRadius: 28,
      padding: const EdgeInsets.all(20),
      onTap: () =>
          _openFeature(MomDashboardDataSource.defaultQuickFeatures.first),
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
                  overview.trimesterLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.accentColor,
                  ),
                ),
              ),
              const Spacer(),
              if (overview.isSampleData)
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
                    'Sample Preview',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: palette.subtitleColor,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${AppLocalizations.of(context).weekLabel} ${overview.currentWeek}',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.8,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      overview.daysPastDue > 0
                          ? '${overview.daysPastDue} days past estimated due date'
                          : overview.daysRemaining == 0
                          ? 'Today is the estimated due date'
                          : '${overview.daysRemaining} days until due date',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: palette.accentColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      overview.babySizeComparison,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              // Flutter-native baby development illustration.
              SizedBox(
                width: 84,
                height: 84,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            palette.accentColor.withValues(alpha: 0.22),
                            palette.accentColor.withValues(alpha: 0.03),
                          ],
                        ),
                        border: Border.all(
                          color: palette.accentColor.withValues(alpha: 0.25),
                          width: 1.4,
                        ),
                      ),
                    ),
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.badgeFill,
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/images/momcare_logo.png',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Icon(
                            Icons.favorite_rounded,
                            size: 28,
                            color: palette.accentColor,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 4,
                      top: 6,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.scaffoldBackground,
                          border: Border.all(
                            color: palette.glassBorder,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          size: 13,
                          color: palette.accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Pregnancy Progress',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: palette.subtitleColor,
                ),
              ),
              Text(
                AppLocalizations.of(context).isTamil
                    ? '$percent% · ${overview.currentWeek} வாரம் ${overview.extraDays} நாள்'
                    : '$percent% · ${overview.currentWeek} weeks ${overview.extraDays} days',
                style: TextStyle(
                  fontSize: 12.5,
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
              value: overview.progress,
              minHeight: 7,
              backgroundColor: palette.trackColor,
              valueColor: AlwaysStoppedAnimation<Color>(palette.accentColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required MomDashboardPalette palette,
    required String title,
    String? badgeLabel,
  }) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: palette.titleColor,
          ),
        ),
        if (badgeLabel != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: palette.trackColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              badgeLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: palette.subtitleColor,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildQuickAccessGrid(
    MomDashboardPalette palette,
    List<MomQuickFeature> features,
    double screenWidth,
  ) {
    final crossAxisCount = screenWidth >= 520 ? 3 : 2;

    return GridView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: features.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        // Keep enough vertical room for wrapped titles/descriptions on
        // devices with larger system font sizes. The previous wide ratio
        // clipped the second subtitle line on real phones.
        childAspectRatio: crossAxisCount == 3 ? 0.92 : 0.88,
      ),
      itemBuilder: (context, index) {
        final feature = features[index];
        return MomGlassCard(
          palette: palette,
          borderRadius: 22,
          padding: const EdgeInsets.all(15),
          expand: true,
          onTap: () => _openFeature(feature),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: palette.badgeFill,
                ),
                child: Icon(feature.icon, size: 22, color: palette.accentColor),
              ),
              const SizedBox(height: 14),
              Text(
                AppLocalizations.of(context)
                    .quickFeatureTitle(feature.id, feature.title),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Text(
                  AppLocalizations.of(context)
                      .quickFeatureDesc(feature.id, feature.description),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.25,
                    color: palette.subtitleColor,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDailyWellnessSection(
    MomDashboardPalette palette,
    MomDashboardData data,
  ) {
    final waterProgress = (_waterGlasses / data.waterGoal).clamp(0.0, 1.0);
    final completedChecklist = _checklist.where((item) => item.isDone).length;
    final checklistProgress = _checklist.isEmpty
        ? 0.0
        : (completedChecklist / _checklist.length).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_useBackendStore) ...[
          // Daily pregnancy care tip.
          MomGlassCard(
            palette: palette,
            borderRadius: 22,
            padding: const EdgeInsets.all(18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.badgeFill,
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 20,
                    color: palette.accentColor,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context).dailyCareTipLabel,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: palette.titleColor,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        data.dailyTip,
                        style: TextStyle(
                          fontSize: 13.5,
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
          const SizedBox(height: 12),
          // Water intake tracker.
          MomGlassCard(
            palette: palette,
            borderRadius: 22,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.water_drop_rounded,
                      size: 20,
                      color: palette.accentColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context).waterIntakeLabel,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.titleColor,
                        ),
                      ),
                    ),
                    Text(
                      '$_waterGlasses / ${data.waterGoal} ${AppLocalizations.of(context).glassesLabel}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: palette.accentColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: waterProgress,
                          minHeight: 7,
                          backgroundColor: palette.trackColor,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            palette.accentColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    _SmallRoundButton(
                      palette: palette,
                      icon: Icons.remove_rounded,
                      onTap: () => _updateWater(-1),
                    ),
                    const SizedBox(width: 8),
                    _SmallRoundButton(
                      palette: palette,
                      icon: Icons.add_rounded,
                      onTap: () => _updateWater(1),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Daily wellness checklist.
          MomGlassCard(
            palette: palette,
            borderRadius: 22,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.checklist_rounded,
                      size: 20,
                      color: palette.accentColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Daily Wellness Checklist',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.titleColor,
                        ),
                      ),
                    ),
                    Text(
                      '$completedChecklist/${_checklist.length}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: palette.accentColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PregnancyChecklistScreen(),
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'View All',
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
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: checklistProgress,
                    minHeight: 6,
                    backgroundColor: palette.trackColor,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      palette.accentColor,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ..._checklist.map(
                  (item) => InkWell(
                    onTap: () => _toggleChecklistItem(item.id),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          Icon(
                            item.isDone
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 20,
                            color: item.isDone
                                ? palette.accentColor
                                : palette.subtitleColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.title,
                              style: TextStyle(
                                fontSize: 14,
                                decoration: item.isDone
                                    ? TextDecoration.lineThrough
                                    : TextDecoration.none,
                                color: item.isDone
                                    ? palette.subtitleColor
                                    : palette.titleColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                AnimatedBuilder(
                  animation: Listenable.merge([
                    LocalMemoriesChecklistStore.instance,
                    LocalHealthTrackingStore.instance,
                  ]),
                  builder: (context, _) {
                    final store = LocalMemoriesChecklistStore.instance;
                    return Text(
                      'Pregnancy Checklist: ${store.overallCompletionPercent}% (${store.completedTaskCount}/${store.tasks.length})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.subtitleColor,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (_useBackendStore) ...[
          MomGlassCard(
            palette: palette,
            borderRadius: 22,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                AnimatedBuilder(
                  animation: LocalHealthTrackingStore.instance,
                  builder: (context, _) {
                    final health = LocalHealthTrackingStore.instance;
                    final labels = AppLocalizations.of(context);
                    return Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        leading: Icon(
                          Icons.water_drop_outlined,
                          color: palette.accentColor,
                        ),
                        title: Text(labels.waterIntakeLabel),
                        subtitle: Text(
                          '${health.todayWaterTotalGlasses} / ${health.waterTargetGlasses} ${labels.glassesLabel}',
                        ),
                        trailing: IconButton(
                          tooltip: labels.isTamil
                              ? 'ஒரு டம்ளர் சேர்க்கவும்'
                              : 'Add one glass',
                          onPressed: () => health.addWaterEntry(),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const NutritionDashboardScreen(),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                AnimatedBuilder(
                  animation: Listenable.merge([
                    LocalMemoriesChecklistStore.instance,
                    LocalHealthTrackingStore.instance,
                  ]),
                  builder: (context, _) {
                    final store = LocalMemoriesChecklistStore.instance;
                    return Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        leading: Icon(
                          Icons.checklist,
                          color: palette.accentColor,
                        ),
                        title: Text(
                          AppLocalizations.of(context).isTamil
                              ? 'கர்ப்பகாலப் பட்டியல்'
                              : 'Pregnancy checklist',
                        ),
                        subtitle: Text(
                          '${store.completedTaskCount} / ${store.tasks.length}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const PregnancyChecklistScreen(),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        // Emergency & SOS Quick-Access Card
        MomGlassCard(
          palette: palette,
          borderRadius: 22,
          padding: const EdgeInsets.all(14),
          onTap: () => _openEmergencySheet(palette),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFD9385A).withValues(alpha: 0.14),
                ),
                child: const Icon(
                  Icons.emergency_rounded,
                  color: Color(0xFFD9385A),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.of(context).isTamil
                          ? 'அவசர உதவி (SOS)'
                          : 'Emergency & SOS',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    Text(
                      AppLocalizations.of(context).isTamil
                          ? 'ஆம்புலன்ஸ் 108 · அவசரத் தொடர்புகள் · எச்சரிக்கை அறிகுறிகள்'
                          : 'Ambulance 108 · Saved contacts · Warning signs',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFFD9385A)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Pregnancy Memories shortcut card.
        AnimatedBuilder(
          animation: LocalMemoriesChecklistStore.instance,
          builder: (context, _) {
            final count = LocalMemoriesChecklistStore.instance.memories.length;
            return MomGlassCard(
              palette: palette,
              borderRadius: 22,
              padding: const EdgeInsets.all(16),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PregnancyMemoriesScreen(),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: palette.badgeFill,
                    ),
                    child: Icon(
                      Icons.auto_stories_rounded,
                      color: palette.accentColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLocalizations.of(context).pregnancyMemoriesTitle,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        Text(
                          _useBackendStore
                              ? (AppLocalizations.of(context).isTamil
                                    ? '$count நினைவுகள்'
                                    : 'Memories · $count')
                              : '$count saved in this session',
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
            );
          },
        ),
        const SizedBox(height: 12),
        // Delivery Preparation & Postpartum Care shortcuts.
        Row(
          children: [
            Expanded(
              child: AnimatedBuilder(
                animation: LocalDeliveryPreparationStore.instance,
                builder: (context, _) {
                  final pct =
                      LocalDeliveryPreparationStore.instance.progressPercent;
                  return MomGlassCard(
                    palette: palette,
                    borderRadius: 20,
                    padding: const EdgeInsets.all(14),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DeliveryPreparationScreen(),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.luggage_outlined,
                          color: palette.accentColor,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppLocalizations.of(context).deliveryPrepTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        Text(
                          '$pct% ready',
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.subtitleColor,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MomGlassCard(
                palette: palette,
                borderRadius: 20,
                padding: const EdgeInsets.all(14),
                onTap: _openPostpartum,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.child_care_rounded, color: palette.accentColor),
                    const SizedBox(height: 8),
                    Text(
                      AppLocalizations.of(context).postpartumDashboardTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    Text(
                      AppLocalizations.of(context).isTamil
                          ? 'மீட்பு & குழந்தை பராமரிப்பு'
                          : 'Recovery & baby care',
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
        const SizedBox(height: 12),
        // Questions for Doctor quick shortcut.
        AnimatedBuilder(
          animation: LocalHealthTrackingStore.instance,
          builder: (context, _) {
            final pending =
                LocalHealthTrackingStore.instance.pendingDoctorQuestionsCount;
            return MomGlassCard(
              palette: palette,
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DoctorQuestionsScreen(),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: palette.badgeFill,
                    ),
                    child: Icon(
                      Icons.question_answer_outlined,
                      color: palette.accentColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLocalizations.of(context).doctorQuestionsTitle,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        Text(
                          pending > 0
                              ? (AppLocalizations.of(context).isTamil
                                    ? 'அடுத்த சந்திப்புக்கு $pending கேள்விகள்'
                                    : '$pending questions to ask on your next visit')
                              : AppLocalizations.of(context)
                                    .doctorQuestionsSubtitle,
                          style: TextStyle(
                            fontSize: 12,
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
            );
          },
        ),
      ],
    );
  }

  Widget _buildLoadingState(MomDashboardPalette palette) {
    return MomGlassCard(
      palette: palette,
      padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 24),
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
          const SizedBox(height: 14),
          Text(
            'Loading your Mom Portal...',
            style: TextStyle(fontSize: 14.5, color: palette.subtitleColor),
          ),
        ],
      ),
    );
  }

  Future<void> _openPostpartum() async {
    final store = _familyStore;
    if (_useBackendStore) {
      final account = store.userProfile?.uid;
      final tamil = AppLocalizations.of(context).isTamil;
      if (account == null) return;
      var delivered = store.userProfile?.actualDeliveryDate;
      if (delivered == null) {
        final today = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          helpText: tamil ? 'குழந்தை பிறந்த தேதி' : 'When was your baby born?',
          firstDate:
              store.pregnancyProfile?.lastMenstrualPeriod ?? DateTime(1900),
          lastDate: today,
          initialDate: today,
        );
        if (!mounted || picked == null || account != store.userProfile?.uid) {
          return;
        }
        final date = '${picked.day}/${picked.month}/${picked.year}';
        final expectedDue = store.pregnancyProfile?.expectedDueDate;
        final isEarly =
            expectedDue != null &&
            DateTime(picked.year, picked.month, picked.day).isBefore(
              DateTime(expectedDue.year, expectedDue.month, expectedDue.day),
            );
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(
              tamil
                  ? '$date அன்று குழந்தை பிறந்ததா?'
                  : 'Was your baby born on $date?',
            ),
            content: Text(
              isEarly
                  ? (tamil
                        ? 'கவனம்: இந்தத் தேதி உங்கள் எதிர்பார்க்கப்படும் பிரசவத் தேதியை (${formatRecordDate(expectedDue)}) விட முந்தையது. உண்மையிலேயே குழந்தை பிறந்திருந்தால் மட்டுமே உறுதி செய்யவும்.'
                        : 'Warning: This date is earlier than your expected due date (${formatRecordDate(expectedDue)}). Only confirm if your baby has actually arrived.')
                  : (tamil
                        ? 'கர்ப்பப் பதிவுகள் பாதுகாக்கப்படும். பிறப்புக்குப் பிந்தைய பராமரிப்பு தொடங்கும்.'
                        : 'We’ll keep your pregnancy history and switch to postpartum care.'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tamil ? 'ரத்து' : 'Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tamil ? 'பிறப்பை உறுதி செய்' : 'Confirm birth'),
              ),
            ],
          ),
        );
        if (!mounted ||
            confirmed != true ||
            account != store.userProfile?.uid) {
          return;
        }
        try {
          await store.confirmDelivery(picked);
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  tamil ? 'தேதியைச் சரிபார்த்து மீண்டும் முயற்சிக்கவும்.' : 'We couldn’t confirm the birth. Check the date and try again.',
                ),
              ),
            );
          }
          return;
        }
        if (!mounted || account != store.userProfile?.uid) return;
        delivered = store.userProfile?.actualDeliveryDate;
      }
      if (delivered == null) return;
      LocalPostpartumStore.instance.setDeliveryDate(delivered);
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const PostpartumDashboardScreen(),
      ),
    );
  }

  Future<void> _openEmergencySheet(MomDashboardPalette palette) async {
    final isTamil = AppLocalizations.of(context).isTamil;
    final delivery = LocalDeliveryPreparationStore.instance;
    final family = _familyStore.family;
    final profile = _familyStore.userProfile;
    final seenPhones = <String>{};
    final contacts = <DeliveryEmergencyContact>[];

    void addUnique(DeliveryEmergencyContact contact) {
      final phone = contact.phoneNumber.trim();
      final name = contact.name.trim();
      if (phone.isEmpty || name.isEmpty) return;
      if (!seenPhones.add(phone)) return;
      contacts.add(contact);
    }

    // 1. Linked Partner (Dad)
    if (family?.dadUid != null && (family?.partnerPhone?.isNotEmpty ?? false)) {
      addUnique(
        DeliveryEmergencyContact(
          id: 'linked_partner',
          name: (family!.partnerName?.isNotEmpty ?? false)
              ? family.partnerName!
              : (isTamil ? 'துணை' : 'Partner'),
          relationship:
              isTamil ? 'துணை (தானாக இணைக்கப்பட்டது)' : 'Partner (Linked)',
          phoneNumber: family.partnerPhone!,
        ),
      );
    }

    // 2. Saved Mom Profile Emergency Contacts
    for (final raw in profile?.emergencyContacts ?? const []) {
      addUnique(
        DeliveryEmergencyContact(
          id: (raw['id'] as String?) ?? 'profile_ec_${contacts.length}',
          name: (raw['name'] as String?) ?? '',
          relationship: (raw['role'] as String?) ?? 'Emergency Contact',
          phoneNumber: (raw['phone_number'] as String?) ?? '',
        ),
      );
    }

    // 3. Delivery Preparation Emergency Contacts
    for (final c in delivery.contacts) {
      addUnique(c);
    }

    Future<void> dialNumber(String number) async {
      await openPhoneDialer(context, number, isTamil: isTamil);
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.scaffoldBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.emergency_rounded, color: Color(0xFFD9385A)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isTamil ? 'அவசர உதவி (SOS)' : 'Emergency & SOS',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: Color(0x22D9385A),
                  child: Icon(
                    Icons.local_hospital_rounded,
                    color: Color(0xFFD9385A),
                  ),
                ),
                title: Text(isTamil ? 'ஆம்புலன்ஸ்' : 'Ambulance (India)'),
                subtitle: const Text('108 / 112'),
                trailing: IconButton(
                  tooltip: isTamil ? 'அழைக்கவும்' : 'Call 108',
                  icon: const Icon(
                    Icons.phone_rounded,
                    color: Color(0xFF1C8F5B),
                  ),
                  onPressed: () => dialNumber('108'),
                ),
              ),
              if (contacts.isNotEmpty) ...[
                const Divider(),
                Text(
                  isTamil
                      ? 'சேமிக்கப்பட்ட அவசரத் தொடர்புகள்'
                      : 'Saved Emergency Contacts',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.subtitleColor,
                  ),
                ),
                const SizedBox(height: 4),
                ...contacts
                    .take(4)
                    .map(
                      (c) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.person_rounded,
                          color: palette.accentColor,
                        ),
                        title: Text(c.name),
                        subtitle: Text('${c.relationship} · ${c.phoneNumber}'),
                        trailing: IconButton(
                          tooltip: isTamil ? 'அழைக்கவும்' : 'Call',
                          icon: const Icon(
                            Icons.phone_rounded,
                            color: Color(0xFF1C8F5B),
                          ),
                          onPressed: () => dialNumber(c.phoneNumber),
                        ),
                      ),
                    ),
              ],
              const Divider(),
              Text(
                isTamil
                    ? 'உடனடி மருத்துவ உதவி தேவைப்படும் அறிகுறிகள்:'
                    : 'Seek immediate medical care for:',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFD9385A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isTamil
                    ? '• அதிக இரத்தப்போக்கு அல்லது நீர் கசிவு\n• கடுமையான தலைவலி, பார்வை மங்குதல் அல்லது முகம்/கை வீக்கம்\n• கடுமையான வயிற்று வலி, காய்ச்சல் அல்லது மூச்சுத் திணறல்\n• குழந்தை அசைவு மிகவும் குறைதல்'
                    : '• Heavy bleeding or leaking fluid\n• Severe headache, vision changes, or sudden swelling\n• Severe abdominal pain, high fever, or shortness of breath\n• Noticeably reduced baby movements',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DeliveryPreparationScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.contacts_outlined, size: 18),
                label: Text(
                  isTamil
                      ? 'தொடர்புகளை நிர்வகிக்கவும்'
                      : 'Manage Emergency Contacts',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(MomDashboardPalette palette) {
    return MomGlassCard(
      palette: palette,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(Icons.spa_rounded, size: 34, color: palette.accentColor),
          const SizedBox(height: 12),
          Text(
            'No pregnancy profile yet',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: palette.titleColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Add your due date in Profile to personalize your weekly dashboard.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, color: palette.subtitleColor),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PregnancySetupScreen(),
                ),
              );
            },
            child: Text(
              'Set Up Pregnancy',
              style: TextStyle(
                color: palette.accentColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (_useBackendStore)
            TextButton(
              onPressed: _openPostpartum,
              child: Text(
                AppLocalizations.of(context).isTamil
                    ? 'குழந்தை பிறந்துவிட்டது'
                    : 'My baby has arrived',
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPostpartumHomeCard(
    MomDashboardPalette palette,
    DateTime deliveryDate,
  ) {
    final tamil = AppLocalizations.of(context).isTamil;
    final localDate = deliveryDate.toLocal();
    final daysSinceBirth = DateTime.now()
        .difference(DateTime(localDate.year, localDate.month, localDate.day))
        .inDays
        .clamp(0, 9999);

    return MomGlassCard(
      palette: palette,
      borderRadius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.badgeFill,
                ),
                child: Icon(
                  Icons.child_care_rounded,
                  color: palette.accentColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tamil
                          ? 'பிரசவத்திற்குப் பிந்தைய பராமரிப்பு'
                          : 'Postpartum care',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tamil
                          ? 'உங்கள் குழந்தை பிறந்தது · நாள் $daysSinceBirth'
                          : 'Your baby arrived · Day $daysSinceBirth',
                      style: TextStyle(
                        fontSize: 13,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            tamil
                ? 'பிறந்த தேதி: ${formatRecordDate(localDate)}'
                : 'Birth date: ${formatRecordDate(localDate)}',
            style: TextStyle(fontSize: 13, color: palette.subtitleColor),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.favorite_outline_rounded),
              onPressed: _openPostpartum,
              label: Text(
                AppLocalizations.of(context).postpartumDashboardTitle,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _confirmUndoDelivery,
              child: Text(
                tamil
                    ? 'தவறுதலாகத் தேர்ந்தெடுக்கப்பட்டதா? கர்ப்ப நிலைக்குத் திரும்புக'
                    : 'Selected by mistake? Switch back to Pregnancy',
                style: TextStyle(fontSize: 12.5, color: palette.subtitleColor),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmUndoDelivery() async {
    final tamil = AppLocalizations.of(context).isTamil;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          tamil ? 'கர்ப்ப நிலைக்குத் திரும்பவா?' : 'Switch back to Pregnancy?',
        ),
        content: Text(
          tamil
              ? 'உங்கள் பிரசவத் தேதி அழிக்கப்பட்டு கர்ப்பக் கால முகப்பு மீண்டும் காட்டப்படும்.'
              : 'This clears the recorded birth date and restores your pregnancy dashboard.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tamil ? 'ரத்து' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tamil ? 'திரும்புக' : 'Switch back'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _familyStore.clearDelivery();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tamil
                ? 'மாற்றத்தைச் சேமிக்க முடியவில்லை. மீண்டும் முயற்சிக்கவும்.'
                : 'Unable to switch back right now. Please try again.',
          ),
        ),
      );
    }
  }

  Widget _buildErrorState(MomDashboardPalette palette) {
    return MomGlassCard(
      palette: palette,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 34,
            color: palette.accentColor,
          ),
          const SizedBox(height: 12),
          Text(
            _useBackendStore && _familyStore.errorMessage != null
                ? _familyStore.errorMessage!
                : 'Unable to load dashboard',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.titleColor,
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _loadDashboard,
            child: Text(
              'Try Again',
              style: TextStyle(
                color: palette.accentColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallRoundButton extends StatelessWidget {
  const _SmallRoundButton({
    required this.palette,
    required this.icon,
    required this.onTap,
  });

  final MomDashboardPalette palette;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.badgeFill,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 30,
          height: 30,
          child: Icon(icon, size: 17, color: palette.accentColor),
        ),
      ),
    );
  }
}

class _KeepAliveTabPage extends StatefulWidget {
  const _KeepAliveTabPage({required this.child});

  final Widget child;

  @override
  State<_KeepAliveTabPage> createState() => _KeepAliveTabPageState();
}

class _KeepAliveTabPageState extends State<_KeepAliveTabPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
