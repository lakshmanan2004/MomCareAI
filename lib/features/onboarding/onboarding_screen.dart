import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/localization/app_localizations.dart';
import '../portal_selection/portal_selection_screen.dart';
import 'onboarding_palette.dart';
import 'onboarding_storage.dart';
import 'onboarding_visuals.dart';

class _OnboardingPageData {
  const _OnboardingPageData({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;
}

/// Three-page Apple-inspired Liquid Glass onboarding experience for MomCare AI.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const List<_OnboardingPageData> _pages = [
    _OnboardingPageData(
      title: 'Your Journey, Our Care',
      description:
          'Personalised care and guidance for every step of your pregnancy.',
    ),
    _OnboardingPageData(
      title: 'Care for Every Little Moment',
      description:
          'Track your baby\'s development, appointments, nutrition and pregnancy milestones in one place.',
    ),
    _OnboardingPageData(
      title: 'Together Through Every Step',
      description:
          'Stay connected with shared pregnancy updates and support through Mom and Dad portals.',
    ),
  ];

  late final PageController _pageController;
  int _currentPage = 0;
  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    if (_isNavigating) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void _handlePrevious() {
    if (_currentPage > 0) {
      _goToPage(_currentPage - 1);
    }
  }

  void _handleNext() {
    if (_isNavigating) return;
    if (_currentPage < _pages.length - 1) {
      _goToPage(_currentPage + 1);
    } else {
      _completeOnboarding();
    }
  }

  Future<void> _completeOnboarding() async {
    if (_isNavigating) return;
    _isNavigating = true;

    await OnboardingStorage.markCompleted();
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (context, animation, secondaryAnimation) =>
            const PortalSelectionScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOut,
            ),
            child: child,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = OnboardingPalette.fromBrightness(isDark);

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
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            final shortestSide = math.min(width, height);
            final isCompact = height < 660;
            final visualSize = (shortestSide * (isCompact ? 0.50 : 0.62))
                .clamp(168.0, 260.0);

            return SizedBox.expand(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    stops: const [0.0, 0.5, 1.0],
                    colors: palette.backgroundGradient,
                  ),
                ),
                child: Stack(
                  children: [
                    _buildAmbientBackground(palette, shortestSide),
                    SafeArea(
                      child: Column(
                        children: [
                          _buildTopBar(palette, isCompact),
                          Expanded(
                            child: PageView.builder(
                              controller: _pageController,
                              itemCount: _pages.length,
                              physics: const BouncingScrollPhysics(),
                              onPageChanged: (index) {
                                setState(() {
                                  _currentPage = index;
                                });
                              },
                              itemBuilder: (context, index) {
                                return _buildPage(
                                  index: index,
                                  data: _pages[index],
                                  palette: palette,
                                  visualSize: visualSize,
                                  isCompact: isCompact,
                                );
                              },
                            ),
                          ),
                          _buildBottomControls(palette, isCompact),
                        ],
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
    OnboardingPalette palette,
    double shortestSide,
  ) {
    final largeCircle = (shortestSide * 0.85).clamp(240.0, 360.0);
    final mediumCircle = (shortestSide * 0.55).clamp(160.0, 240.0);

    return Stack(
      children: [
        Positioned(
          top: -largeCircle * 0.32,
          right: -largeCircle * 0.25,
          child: _glowCircle(largeCircle, palette.topGlow),
        ),
        Positioned(
          bottom: -largeCircle * 0.30,
          left: -largeCircle * 0.25,
          child: _glowCircle(largeCircle, palette.bottomGlow),
        ),
        Positioned(
          top: largeCircle * 0.42,
          left: -mediumCircle * 0.40,
          child: _glowCircle(mediumCircle, palette.highlightGlow),
        ),
      ],
    );
  }

  Widget _glowCircle(double size, Color color) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 64, sigmaY: 64),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
        ),
      ),
    );
  }

  Widget _buildTopBar(OnboardingPalette palette, bool isCompact) {
    final showBack = _currentPage > 0;
    final showSkip = _currentPage < _pages.length - 1;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        isCompact ? 8 : 14,
        20,
        isCompact ? 4 : 8,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            opacity: showBack ? 1.0 : 0.0,
            child: IgnorePointer(
              ignoring: !showBack,
              child: _GlassActionChip(
                palette: palette,
                onTap: _handlePrevious,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 14,
                      color: palette.subtleButtonText,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      AppLocalizations.of(context).onboardingBack,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: palette.subtleButtonText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            opacity: showSkip ? 1.0 : 0.0,
            child: IgnorePointer(
              ignoring: !showSkip,
              child: _GlassActionChip(
                palette: palette,
                onTap: _completeOnboarding,
                child: Text(
                  AppLocalizations.of(context).onboardingSkip,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: palette.subtleButtonText,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage({
    required int index,
    required _OnboardingPageData data,
    required OnboardingPalette palette,
    required double visualSize,
    required bool isCompact,
  }) {
    final Widget visual = switch (index) {
      0 => YourJourneyVisual(palette: palette, size: visualSize),
      1 => EveryMomentVisual(palette: palette, size: visualSize),
      _ => TogetherVisual(palette: palette, size: visualSize),
    };

    return Center(
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: 24,
          vertical: isCompact ? 8 : 16,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              visual,
              SizedBox(height: isCompact ? 18 : 28),
              LiquidGlassCard(
                palette: palette,
                borderRadius: 28,
                padding: EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: isCompact ? 20 : 26,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      data.title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: isCompact ? 22 : 26,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        height: 1.2,
                        color: palette.titleColor,
                      ),
                    ),
                    SizedBox(height: isCompact ? 10 : 12),
                    Text(
                      data.description,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: isCompact ? 14.5 : 15.5,
                        fontWeight: FontWeight.w400,
                        height: 1.5,
                        color: palette.descriptionColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomControls(OnboardingPalette palette, bool isCompact) {
    final isLastPage = _currentPage == _pages.length - 1;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        isCompact ? 8 : 12,
        24,
        isCompact ? 16 : 24,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_pages.length, (index) {
                final isActive = index == _currentPage;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: isActive ? 28 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: isActive
                        ? palette.indicatorActive
                        : palette.indicatorInactive,
                    borderRadius: BorderRadius.circular(8),
                  ),
                );
              }),
            ),
            SizedBox(height: isCompact ? 16 : 22),
            SizedBox(
              width: double.infinity,
              height: isCompact ? 50 : 56,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: palette.primaryButtonGradient,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: palette.accentColor.withValues(alpha: 0.34),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: _handleNext,
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: Row(
                          key: ValueKey<bool>(isLastPage),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isLastPage
                                  ? AppLocalizations.of(context)
                                      .onboardingGetStarted
                                  : AppLocalizations.of(context).onboardingNext,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.1,
                                color: palette.primaryButtonText,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isLastPage
                                  ? Icons.arrow_forward_rounded
                                  : Icons.arrow_forward_ios_rounded,
                              size: isLastPage ? 18 : 15,
                              color: palette.primaryButtonText,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassActionChip extends StatelessWidget {
  const _GlassActionChip({
    required this.palette,
    required this.onTap,
    required this.child,
  });

  final OnboardingPalette palette;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Material(
          color: palette.subtleButtonFill,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: palette.glassBorder.withValues(alpha: 0.65),
                  width: 1,
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
