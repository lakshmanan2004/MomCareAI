import '../../mom/notifications/family_activity_screen.dart';

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/localization/language_controller.dart';
import '../../../app/theme/portal_background_controller.dart';
import '../../../app/theme/theme_controller.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/data/pregnancy_calculations.dart';
import '../../../core/network/ai_chat_api_client.dart';
import '../../../core/widgets/mom_ai_response_view.dart';
import '../../authentication/auth_controller.dart';
import '../../mom/home/widgets/liquid_glass_bottom_nav.dart';
import '../ai_chat/dad_ai_assistant_view.dart';
import '../ai_chat/dad_assistant_service.dart';
import '../baby/dad_baby_data.dart';
import '../baby/dad_baby_view.dart';
import '../mom_updates/dad_mom_health_view.dart';
import '../profile/dad_family_sharing_screen.dart';
import '../profile/dad_profile_models.dart';
import '../profile/dad_profile_view.dart';
import 'dad_dashboard_data.dart';
import 'dad_dashboard_palette.dart';
import 'widgets/dad_glass_card.dart';
import 'widgets/dad_portal_header.dart';

/// Main Dad Portal shell and Dashboard (Phase 1) featuring a soft-blue
/// Liquid Glass interface and the shared 5-tab iOS Liquid Glass navigation bar.
class DadHomeScreen extends StatefulWidget {
  const DadHomeScreen({super.key, this.aiService, this.familyContextStore});

  final DadAssistantService? aiService;
  final FamilyContextStore? familyContextStore;

  @override
  State<DadHomeScreen> createState() => _DadHomeScreenState();
}

class _DadHomeScreenState extends State<DadHomeScreen>
    with WidgetsBindingObserver {
  List<LiquidGlassNavItem> _navItemsFor(AppLanguage lang) {
    if (lang == AppLanguage.tamil) {
      return const [
        LiquidGlassNavItem(label: 'முகப்பு', icon: Icons.home_rounded),
        LiquidGlassNavItem(label: 'குழந்தை', icon: Icons.crib_rounded),
        LiquidGlassNavItem(label: 'அம்மா நலம்', icon: Icons.favorite_rounded),
        LiquidGlassNavItem(
          label: 'AI உதவியாளர்',
          icon: Icons.auto_awesome_rounded,
        ),
        LiquidGlassNavItem(label: 'சுயவிவரம்', icon: Icons.person_rounded),
      ];
    }
    return const [
      LiquidGlassNavItem(label: 'Home', icon: Icons.home_rounded),
      LiquidGlassNavItem(label: 'Baby', icon: Icons.crib_rounded),
      LiquidGlassNavItem(label: 'Mom Care', icon: Icons.favorite_rounded),
      LiquidGlassNavItem(
        label: 'AI Assistant',
        icon: Icons.auto_awesome_rounded,
      ),
      LiquidGlassNavItem(label: 'Profile', icon: Icons.person_rounded),
    ];
  }

  late final PageController _pageController;
  late DadProfileState _profileState;
  int _selectedTabIndex = 0;
  double _pageProgress = 0.0;
  bool _isProgrammaticPageChange = false;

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
    _profileState = _useBackendStore
        ? DadProfileState.empty()
        : DadProfileState.initialSample();
    if (_useBackendStore) {
      _familyStore.addListener(_onFamilyStoreChanged);
      _familyStore.loadAll(forceRefresh: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_useBackendStore) {
      _familyStore.removeListener(_onFamilyStoreChanged);
    }
    _pageController.removeListener(_onPageScroll);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _useBackendStore) {
      _familyStore.loadAll(forceRefresh: true);
    }
  }

  void _onFamilyStoreChanged() {
    if (!mounted || !_useBackendStore) return;
    final user = _familyStore.userProfile;
    _deferredSetState(() {
      if (user == null || user.uid != _familyStore.userProfile?.uid) {
        _profileState = DadProfileState.empty();
      } else {
        _profileState = DadProfileState.fromBackend(
          user: user,
          family: _familyStore.family,
          pregnancy: _familyStore.pregnancyProfile,
          sharing: _familyStore.sharingPermissions,
          isPregnancyShared: _familyStore.isPregnancySharedWithDad,
        );
      }
    });
  }

  void _deferredSetState(VoidCallback update) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(update);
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
    if (index == 0 && _useBackendStore) {
      unawaited(_familyStore.loadAll(forceRefresh: true));
    }
  }

  void _showNotificationsSheet(DadDashboardPalette palette) {
    if (AuthController.instance.isAuthenticated) {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const FamilyActivityScreen(page: ActivityPage.inbox),
        ),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: DadGlassCard(
            palette: palette,
            borderRadius: 28,
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      color: palette.accentColor,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Notifications',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Shared Mom updates, appointment reminders, and weekly baby milestones will appear here.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: palette.subtitleColor,
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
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

  void _handleQuickAction(DadDashboardPalette palette, String id) {
    switch (id) {
      case 'baby':
        _selectDestination(1);
      case 'mom_care':
      case 'appointments':
        _selectDestination(2);
      case 'ai_assistant':
        _selectDestination(3);
      case 'family_sharing':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) => DadFamilySharingScreen(
              initialState: _profileState,
              onStateChanged: (next) {
                _deferredSetState(() => _profileState = next);
              },
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final palette = DadDashboardPalette.fromBrightness(isDark);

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

    return AnnotatedRegion<SystemUiOverlayStyle>(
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
                        DadPortalHeader(
                          palette: palette,
                          onNotificationsTap: () =>
                              _showNotificationsSheet(palette),
                          onProfileTap: () => _selectDestination(4),
                          onThemeToggleTap: () =>
                              AppThemeController.toggleBrightness(brightness),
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
                              _KeepAliveDadTab(
                                child: _buildHomeTab(
                                  palette,
                                  constraints.maxWidth,
                                ),
                              ),
                              _KeepAliveDadTab(
                                child: DadBabyView(
                                  isAuthenticated: _useBackendStore,
                                  initialWeek: _useBackendStore
                                      ? (_profileState.pregnancyWeek > 0
                                            ? _profileState.pregnancyWeek
                                            : 1)
                                      : 24,
                                  memories: _useBackendStore
                                      ? const []
                                      : DadBabyDataSource.sampleMemories,
                                ),
                              ),
                              _KeepAliveDadTab(
                                child: DadMomHealthView(
                                  isAuthenticated: _useBackendStore,
                                  familyContextStore: _familyStore,
                                ),
                              ),
                              _KeepAliveDadTab(
                                child: DadAiAssistantView(
                                  service:
                                      widget.aiService ??
                                      const BackendDadAssistantService(),
                                  pregnancyWeek: _useBackendStore
                                      ? (_profileState.pregnancyWeek > 0
                                            ? _profileState.pregnancyWeek
                                            : null)
                                      : 24,
                                  expectedDeliveryDate: _useBackendStore
                                      ? _profileState.expectedDueDateLabel
                                      : null,
                                  dadDisplayName:
                                      _profileState.displayName.isEmpty
                                      ? 'Dad'
                                      : _profileState.displayName,
                                ),
                              ),
                              _KeepAliveDadTab(
                                child: DadProfileView(
                                  initialState: _profileState,
                                  familyContextStore: widget.familyContextStore,
                                  onStateChanged: (next) {
                                    _deferredSetState(
                                      () => _profileState = next,
                                    );
                                  },
                                ),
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
                          child: ValueListenableBuilder<AppLanguage>(
                            valueListenable: AppLanguageController.language,
                            builder: (context, lang, _) {
                              return LiquidGlassBottomNavBar(
                                items: _navItemsFor(lang),
                                selectedIndex: _selectedTabIndex,
                                externalPageProgress: _pageProgress,
                                activeColor: palette.accentColor,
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
    );
  }

  Widget _buildAmbientBackground(
    DadDashboardPalette palette,
    double shortestSide,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overlayAlpha = isDark ? 0.46 : 0.22;
    final largeCircle = (shortestSide * 0.86).clamp(240.0, 360.0);
    final mediumCircle = (shortestSide * 0.54).clamp(160.0, 240.0);

    return ValueListenableBuilder<String>(
      valueListenable: PortalBackgroundController.dadBg,
      builder: (context, bgMode, _) {
        if (bgMode == PortalBackgroundController.artworkMode) {
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/dad_theme_bg.jpg',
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

  Widget _buildHomeTab(DadDashboardPalette palette, double screenWidth) {
    if (_useBackendStore) {
      return _buildBackendHomeTab(palette, screenWidth);
    }
    const data = DadDashboardDataSource.sample;
    final percent = (data.progress * 100).round();

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Greeting Row.
              ValueListenableBuilder<AppLanguage>(
                valueListenable: AppLanguageController.language,
                builder: (context, lang, _) {
                  final greeting = lang == AppLanguage.tamil
                      ? 'காலை வணக்கம், அப்பா!'
                      : 'Good morning, Dad!';
                  final subtitle = lang == AppLanguage.tamil
                      ? 'ஒவ்வொரு தருணத்திலும் இணைந்திருங்கள்.'
                      : 'Stay connected for every milestone together.';
                  return Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              greeting,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.5,
                                color: palette.titleColor,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              subtitle,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: palette.subtitleColor,
                              ),
                            ),
                          ],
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
                          'Sample Preview',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: palette.subtitleColor,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              // 1. Pregnancy Overview Card.
              DadGlassCard(
                palette: palette,
                borderRadius: 28,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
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
                          Text(
                            '${data.daysRemaining} days to go',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: palette.subtitleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Week ${data.currentWeek} · Day 3',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.7,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      data.expectedDueDateLabel,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: palette.subtitleColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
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
                            '$percent% · ${data.currentWeek}/${data.totalWeeks} wks',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: palette.titleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: data.progress,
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
              // 2. Baby Development Card.
              DadGlassCard(
                palette: palette,
                borderRadius: 24,
                padding: const EdgeInsets.all(18),
                onTap: () => _selectDestination(1),
                child: Row(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.badgeFill,
                        border: Border.all(
                          color: palette.accentColor.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Icon(
                        Icons.crib_rounded,
                        size: 30,
                        color: palette.accentColor,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Baby Development',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            data.babySizeComparison,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: palette.accentColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            data.babyHighlights.first,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.subtitleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // 3. Mom's Wellness Card.
              DadGlassCard(
                palette: palette,
                borderRadius: 24,
                padding: const EdgeInsets.all(18),
                onTap: () => _selectDestination(2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.favorite_rounded,
                          size: 19,
                          color: palette.accentColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Mom Care Summary',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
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
                            color: palette.badgeFill,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            data.momMoodStatus,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: palette.accentColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      data.momWellnessSummary,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: palette.subtitleColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      data.momRecentUpdate,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: palette.titleColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // 4. Upcoming Appointments Card.
              DadGlassCard(
                palette: palette,
                borderRadius: 22,
                padding: const EdgeInsets.all(18),
                onTap: () => _handleQuickAction(palette, 'appointments'),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: palette.badgeFill,
                      ),
                      child: Icon(
                        Icons.calendar_month_rounded,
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
                            'Upcoming Appointment',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: palette.accentColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            data.appointmentTitle,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                          Text(
                            '${data.appointmentDateLabel} · ${data.appointmentTimeLabel}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.subtitleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              // 5. Quick Actions Grid.
              Text(
                'Quick Actions',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: data.quickActions.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: screenWidth >= 520 ? 4 : 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.25,
                ),
                itemBuilder: (context, index) {
                  final action = data.quickActions[index];
                  return DadGlassCard(
                    palette: palette,
                    borderRadius: 20,
                    padding: const EdgeInsets.all(14),
                    onTap: () => _handleQuickAction(palette, action.id),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(11),
                            color: palette.badgeFill,
                          ),
                          child: Icon(
                            action.icon,
                            size: 19,
                            color: palette.accentColor,
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              action.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: palette.titleColor,
                              ),
                            ),
                            Text(
                              action.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: palette.subtitleColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 22),
              // 6. Recent Activity.
              Text(
                'Recent Activity',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 12),
              DadGlassCard(
                palette: palette,
                borderRadius: 24,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                child: Column(
                  children: List.generate(data.recentActivities.length, (
                    index,
                  ) {
                    final item = data.recentActivities[index];
                    final isLast = index == data.recentActivities.length - 1;
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: palette.badgeFill,
                                ),
                                child: Icon(
                                  item.icon,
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
                                      item.title,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    Text(
                                      item.subtitle,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                item.timeLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: palette.subtitleColor,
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
          ),
        ),
      ),
    );
  }

  Widget _buildBackendHomeTab(DadDashboardPalette palette, double screenWidth) {
    if (_familyStore.isLoading && !_familyStore.hasLoaded) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_familyStore.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: DadGlassCard(
            palette: palette,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 32,
                  color: palette.accentColor,
                ),
                const SizedBox(height: 12),
                Text(
                  _familyStore.errorMessage!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => _familyStore.loadAll(forceRefresh: true),
                  child: Text(
                    'Try Again',
                    style: TextStyle(color: palette.accentColor),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final pregnancy = _familyStore.pregnancyProfile;
    final hasFamily = _familyStore.hasFamily;
    final isShared = _familyStore.isPregnancySharedWithDad;

    final stats = pregnancy != null
        ? PregnancyCalculations.calculate(
            lastMenstrualPeriod: pregnancy.lastMenstrualPeriod,
            expectedDueDate: pregnancy.expectedDueDate,
          )
        : null;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ValueListenableBuilder<AppLanguage>(
                valueListenable: AppLanguageController.language,
                builder: (context, lang, _) {
                  final name = _profileState.displayName.trim();
                  final greeting = lang == AppLanguage.tamil
                      ? 'வணக்கம்${name.isEmpty ? ', அப்பா' : ', $name'}!'
                      : 'Good morning${name.isEmpty ? ', Dad' : ', $name'}!';
                  final subtitle = lang == AppLanguage.tamil
                      ? 'ஒவ்வொரு தருணத்திலும் இணைந்திருங்கள்.'
                      : 'Stay connected for every milestone together.';
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        greeting,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          color: palette.titleColor,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: palette.subtitleColor,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              if (stats != null)
                _buildLiveDadPregnancyCard(palette, stats)
              else
                DadGlassCard(
                  palette: palette,
                  borderRadius: 28,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        !hasFamily
                            ? Icons.link_off_rounded
                            : (!isShared
                                  ? Icons.lock_outline_rounded
                                  : Icons.spa_outlined),
                        size: 28,
                        color: palette.accentColor,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        AppLanguageController.language.value ==
                                AppLanguage.tamil
                            ? (!hasFamily
                                  ? 'துணை இன்னும் இணைக்கப்படவில்லை'
                                  : (!isShared
                                        ? 'கர்ப்பக் கால சுயவிவரம் பகிரப்படவில்லை'
                                        : 'கர்ப்பக் கால விவரங்கள் இன்னும் சேர்க்கப்படவில்லை'))
                            : (!hasFamily
                                  ? 'Partner Not Linked Yet'
                                  : (!isShared
                                        ? 'Pregnancy Profile Not Shared'
                                        : 'Pregnancy Details Not Added Yet')),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: palette.titleColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppLanguageController.language.value ==
                                AppLanguage.tamil
                            ? (!hasFamily
                                  ? 'பகிரப்பட்ட கர்ப்பக் கால தகவல்களைப் பார்க்க அம்மா அனுப்பிய குடும்ப அழைப்பை ஏற்கவும்.'
                                  : (!isShared
                                        ? 'அம்மா தற்போது கர்ப்பக் கால சுயவிவரப் பகிர்வை நிறுத்தி வைத்துள்ளார்.'
                                        : 'அம்மா கர்ப்பக் கால அமைப்பை முடித்ததும் பகிரப்பட்ட தகவல்கள் இங்கே தோன்றும்.'))
                            : (!hasFamily
                                  ? 'Accept a family invitation from Mom to view shared pregnancy updates.'
                                  : (!isShared
                                        ? 'Mom has currently disabled pregnancy profile sharing.'
                                        : 'Once Mom completes pregnancy setup, shared updates will appear here.')),
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.4,
                          color: palette.subtitleColor,
                        ),
                      ),
                      if (!hasFamily) ...[
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: () => _selectDestination(4),
                          child: Text(
                            AppLanguageController.language.value ==
                                    AppLanguage.tamil
                                ? 'சுயவிவரத்திற்குச் செல்லவும்'
                                : 'Go to Profile',
                            style: TextStyle(
                              color: palette.accentColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              _DadPartnerBriefCard(palette: palette),
              const SizedBox(height: 14),
              if (AuthController.instance.isAuthenticated &&
                  _familyStore.family?.dadUid != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DadGlassCard(
                    palette: palette,
                    borderRadius: 22,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        leading: Icon(
                          Icons.checklist,
                          color: palette.accentColor,
                        ),
                        title: Text(
                          AppLanguageController.language.value ==
                                  AppLanguage.tamil
                              ? 'குடும்பப் பணிகள்'
                              : 'Family tasks',
                          style: TextStyle(
                            color: palette.titleColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: _familyStore.activeTasks.isEmpty
                            ? null
                            : Builder(
                                builder: (_) {
                                  final tasks = _familyStore.activeTasks;
                                  final done = tasks
                                      .where(
                                        FamilyContextStore
                                            .isTaskCompletedForDay,
                                      )
                                      .length;
                                  final pending = tasks.length - done;
                                  final isTa =
                                      AppLanguageController.language.value ==
                                      AppLanguage.tamil;
                                  final text = pending == 0
                                      ? (isTa
                                            ? 'இன்று அனைத்தும் முடிந்தது ($done)'
                                            : 'All $done done today')
                                      : (isTa
                                            ? 'இன்று $pending நிலுவை · $done/${tasks.length} முடிந்தது'
                                            : '$pending pending today · $done/${tasks.length} done');
                                  return Text(
                                    text,
                                    style: TextStyle(
                                      color: palette.subtitleColor,
                                    ),
                                  );
                                },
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
              if (_familyStore.sharedVisits.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DadGlassCard(
                    palette: palette,
                    borderRadius: 22,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.event_rounded,
                              size: 18,
                              color: palette.accentColor,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              AppLanguageController.language.value ==
                                      AppLanguage.tamil
                                  ? 'வரவிருக்கும் சந்திப்புகள்'
                                  : 'Upcoming Appointments',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: palette.titleColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (var i = 0;
                            i < _familyStore.sharedVisits.length;
                            i++) ...[
                          Builder(
                            builder: (ctx) {
                              final visit = _familyStore.sharedVisits[i];
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      visit.hospitalName.isEmpty
                                          ? visit.doctorName
                                          : '${visit.doctorName} · ${visit.hospitalName}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: palette.titleColor,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${MaterialLocalizations.of(ctx).formatMediumDate(visit.dateTime)} · ${TimeOfDay.fromDateTime(visit.dateTime).format(ctx)}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: palette.subtitleColor,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          if (i != _familyStore.sharedVisits.length - 1)
                            Divider(
                              height: 12,
                              thickness: 0.7,
                              color: palette.trackColor,
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                AppLanguageController.language.value == AppLanguage.tamil
                    ? 'விரைவுச் செயல்கள்'
                    : 'Quick Actions',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 12),
              GridView.count(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: screenWidth < 330 ? 1 : 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: screenWidth < 330 ? 2.6 : 1.35,
                children: DadDashboardDataSource.quickActionsFor(
                  AppLanguageController.language.value == AppLanguage.tamil,
                ).map((action) {
                  return DadGlassCard(
                    palette: palette,
                    padding: const EdgeInsets.all(14),
                    onTap: () => _handleQuickAction(palette, action.id),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: palette.badgeFill,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            action.icon,
                            size: 18,
                            color: palette.accentColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          action.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: palette.titleColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          action.subtitle,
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
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLiveDadPregnancyCard(
    DadDashboardPalette palette,
    CalculatedPregnancyStats stats,
  ) {
    final progress = stats.progress;
    final percent = (progress * 100).round();
    final edd = stats.expectedDueDate;
    final dueLabel =
        '${edd.day.toString().padLeft(2, '0')}/${edd.month.toString().padLeft(2, '0')}/${edd.year}';

    return DadGlassCard(
      palette: palette,
      borderRadius: 28,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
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
                  stats.trimesterLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.accentColor,
                  ),
                ),
              ),
              Text(
                '${stats.daysRemaining} days to go',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: palette.subtitleColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Week ${stats.currentWeek}',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
              color: palette.titleColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${stats.babySizeComparison} · Due $dueLabel',
            style: TextStyle(fontSize: 13.5, color: palette.subtitleColor),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: palette.trackColor,
              valueColor: AlwaysStoppedAnimation<Color>(palette.accentColor),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            Localizations.localeOf(context).languageCode == 'ta'
                ? '$percent% · ${stats.currentWeek} வாரம் ${stats.dayInWeek} நாள்'
                : '$percent% · ${stats.currentWeek} weeks ${stats.dayInWeek} days',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: palette.subtitleColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _KeepAliveDadTab extends StatefulWidget {
  const _KeepAliveDadTab({required this.child});

  final Widget child;

  @override
  State<_KeepAliveDadTab> createState() => _KeepAliveDadTabState();
}

class _KeepAliveDadTabState extends State<_KeepAliveDadTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _DadPartnerBriefCard extends StatefulWidget {
  const _DadPartnerBriefCard({required this.palette});

  final DadDashboardPalette palette;

  @override
  State<_DadPartnerBriefCard> createState() => _DadPartnerBriefCardState();
}

class _DadPartnerBriefCardState extends State<_DadPartnerBriefCard> {
  bool _loading = false;
  String? _brief;
  String? _disclaimer;
  String? _error;

  Future<void> _generate() async {
    final isTamil = AppLanguageController.language.value == AppLanguage.tamil;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await AiChatApiClient().generatePartnerBrief(
        language: isTamil ? 'ta' : 'en',
      );
      if (!mounted) return;
      setState(() {
        _brief = res['brief'] as String? ?? '';
        _disclaimer = res['disclaimer'] as String?;
      });
    } on AiChatApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = isTamil
            ? 'வாராந்திர சுருக்கத்தை உருவாக்க முடியவில்லை.'
            : 'Unable to generate partner brief right now.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final isTamil = AppLanguageController.language.value == AppLanguage.tamil;
    return DadGlassCard(
      palette: palette,
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: palette.accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isTamil ? 'AI வாராந்திர துணை வழிகாட்டி' : 'AI Partner Brief',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _loading ? null : _generate,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accentColor.withValues(alpha: 0.16),
                  foregroundColor: palette.accentColor,
                  disabledBackgroundColor:
                      palette.accentColor.withValues(alpha: 0.10),
                  disabledForegroundColor:
                      palette.accentColor.withValues(alpha: 0.60),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: palette.accentColor.withValues(alpha: 0.30),
                    ),
                  ),
                ),
                icon: _loading
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.accentColor,
                        ),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 16),
                label: Text(
                  isTamil ? 'பார்' : 'Brief',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFFD9385A)),
            ),
          ],
          if (_brief != null && _brief!.isNotEmpty) ...[
            const SizedBox(height: 12),
            MomAiResponseView(
              content: _brief!,
              disclaimer: _disclaimer,
              textColor: palette.titleColor,
              subtitleColor: palette.subtitleColor,
              accentColor: palette.accentColor,
              baseFontSize: 13.5,
            ),
          ],
        ],
      ),
    );
  }
}
