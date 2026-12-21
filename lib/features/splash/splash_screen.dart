import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../authentication/auth_controller.dart';
import '../authentication/auth_models.dart';
import '../authentication/auth_navigation.dart';
import '../onboarding/onboarding_screen.dart';
import '../onboarding/onboarding_storage.dart';
import '../portal_selection/portal_selection_screen.dart';

/// Production-quality Apple-inspired Liquid Glass splash screen for MomCare AI.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.authController,
  });

  final AuthController? authController;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const Duration _entranceDuration = Duration(milliseconds: 1400);
  static const Duration _ambientDuration = Duration(milliseconds: 3600);
  static const Duration _loadingDuration = Duration(milliseconds: 1450);
  static const Duration _splashHoldDuration = Duration(milliseconds: 2600);

  late final AnimationController _entranceController;
  late final AnimationController _ambientController;
  late final AnimationController _loadingController;

  late final Animation<double> _logoScaleAnimation;
  late final Animation<double> _logoFadeAnimation;
  late final Animation<double> _textFadeAnimation;
  late final Animation<Offset> _textSlideAnimation;
  late final Animation<double> _ambientAnimation;

  Timer? _navigationTimer;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();

    _entranceController = AnimationController(
      vsync: this,
      duration: _entranceDuration,
    );

    _ambientController = AnimationController(
      vsync: this,
      duration: _ambientDuration,
    )..repeat(reverse: true);

    _loadingController = AnimationController(
      vsync: this,
      duration: _loadingDuration,
    )..repeat();

    _logoScaleAnimation = Tween<double>(
      begin: 0.86,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.72, curve: Curves.easeOutCubic),
      ),
    );

    _logoFadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
    );

    _textFadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.28, 0.95, curve: Curves.easeOut),
    );

    _textSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.28, 0.95, curve: Curves.easeOutCubic),
      ),
    );

    _ambientAnimation = CurvedAnimation(
      parent: _ambientController,
      curve: Curves.easeInOutSine,
    );

    _entranceController.forward();

    _navigationTimer = Timer(_splashHoldDuration, _navigateToOnboarding);
  }

  Future<void> _navigateToOnboarding() async {
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;

    final isCompleted = await OnboardingStorage.isCompleted();
    if (!mounted) return;

    Widget destination;
    if (!isCompleted) {
      destination = const OnboardingScreen();
    } else {
      final authController = widget.authController ?? AuthController.instance;
      final restoredDestination = await authController.restoreSession();
      if (!mounted) return;
      if (restoredDestination != null) {
        final role = authController.currentUser?.role ?? AuthPortalRole.mom;
        destination = buildAuthDestinationWidget(
          destination: restoredDestination,
          role: role,
          controller: authController,
        );
      } else {
        destination = const PortalSelectionScreen();
      }
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 550),
        pageBuilder: (context, animation, secondaryAnimation) => destination,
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
  void dispose() {
    _navigationTimer?.cancel();
    _entranceController.dispose();
    _ambientController.dispose();
    _loadingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = _SplashPalette.fromBrightness(isDark);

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

            final isCompactHeight = height < 620;
            final logoSize = (shortestSide * 0.34).clamp(96.0, 148.0);
            final titleSize = (shortestSide * 0.088).clamp(26.0, 36.0);
            final taglineSize = (shortestSide * 0.039).clamp(13.0, 16.0);
            final barWidth = (width * 0.40).clamp(120.0, 176.0);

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
                    SafeArea(
                      child: SizedBox.expand(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: isCompactHeight ? 16 : 28,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Mirrors the bottom loading bar height + spacing
                              // so the brand centerpiece sits at true center.
                              SizedBox(height: isCompactHeight ? 12.5 : 20.5),
                              const Spacer(),
                              _buildBrandCenterpiece(
                                palette: palette,
                                logoSize: logoSize,
                                titleSize: titleSize,
                                taglineSize: taglineSize,
                                isCompactHeight: isCompactHeight,
                              ),
                              const Spacer(),
                              FadeTransition(
                                opacity: _textFadeAnimation,
                                child: _buildLoadingBar(palette, barWidth),
                              ),
                              SizedBox(height: isCompactHeight ? 8 : 16),
                            ],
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
    _SplashPalette palette,
    double shortestSide,
  ) {
    final largeCircle = (shortestSide * 0.85).clamp(240.0, 380.0);
    final mediumCircle = (shortestSide * 0.56).clamp(160.0, 260.0);

    return AnimatedBuilder(
      animation: _ambientAnimation,
      builder: (context, child) {
        final t = _ambientAnimation.value;
        final primaryScale = 1.0 + (t * 0.06);
        final secondaryScale = 1.04 - (t * 0.05);
        final opacityScale = 0.86 + (t * 0.14);

        return Stack(
          children: [
            Positioned(
              top: -largeCircle * 0.34,
              right: -largeCircle * 0.28,
              child: Transform.scale(
                scale: primaryScale,
                child: _glowCircle(
                  size: largeCircle,
                  color: palette.topGlowColor.withValues(
                    alpha: palette.glowAlpha * opacityScale,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -largeCircle * 0.32,
              left: -largeCircle * 0.28,
              child: Transform.scale(
                scale: secondaryScale,
                child: _glowCircle(
                  size: largeCircle * 1.05,
                  color: palette.bottomGlowColor.withValues(
                    alpha: palette.glowAlpha * opacityScale,
                  ),
                ),
              ),
            ),
            Positioned(
              top: largeCircle * 0.36,
              left: -mediumCircle * 0.42,
              child: Transform.scale(
                scale: primaryScale,
                child: _glowCircle(
                  size: mediumCircle,
                  color: palette.highlightGlowColor.withValues(
                    alpha: (palette.glowAlpha * 0.95) * opacityScale,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBrandCenterpiece({
    required _SplashPalette palette,
    required double logoSize,
    required double titleSize,
    required double taglineSize,
    required bool isCompactHeight,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FadeTransition(
          opacity: _logoFadeAnimation,
          child: ScaleTransition(
            scale: _logoScaleAnimation,
            child: _buildGlassLogo(palette, logoSize),
          ),
        ),
        SizedBox(height: isCompactHeight ? 22 : 34),
        FadeTransition(
          opacity: _textFadeAnimation,
          child: SlideTransition(
            position: _textSlideAnimation,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'MomCare AI',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: titleSize,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1.1,
                    height: 1.1,
                    color: palette.titleColor,
                  ),
                ),
                SizedBox(height: isCompactHeight ? 8 : 12),
                Text(
                  'Every moment, a little more care.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: taglineSize,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 0.2,
                    height: 1.35,
                    color: palette.taglineColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGlassLogo(_SplashPalette palette, double size) {
    final radius = size * 0.295;
    final iconSize = size * 0.48;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: palette.logoShadowColor,
            blurRadius: 38,
            spreadRadius: 2,
            offset: const Offset(0, 18),
          ),
          BoxShadow(
            color: palette.logoTopHighlightShadow,
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Translucent Liquid Glass base fill + border.
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: palette.glassFillGradient,
                  ),
                  border: Border.all(
                    color: palette.glassBorderColor,
                    width: 1.5,
                  ),
                ),
              ),
              // Subtle top-left specular reflection sheen.
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(radius),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.center,
                        colors: [
                          palette.specularHighlightColor,
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Soft inner ambient heart halo.
              Container(
                width: iconSize * 1.18,
                height: iconSize * 1.18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      palette.heartColor.withValues(alpha: 0.16),
                      palette.heartColor.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
              // Custom MomCare AI logo filling the rounded glass box edge-to-edge.
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: Image.asset(
                    'assets/images/momcare_logo.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Icon(
                      Icons.favorite_rounded,
                      size: iconSize,
                      color: palette.heartColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingBar(_SplashPalette palette, double width) {
    const barHeight = 4.5;
    final segmentWidth = width * 0.34;

    return SizedBox(
      width: width,
      height: barHeight,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(barHeight),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final trackWidth = constraints.maxWidth;
            final travelDistance = trackWidth + segmentWidth;

            return Stack(
              children: [
                Container(color: palette.trackColor),
                AnimatedBuilder(
                  animation: _loadingController,
                  builder: (context, child) {
                    final eased = Curves.easeInOutCubic.transform(
                      _loadingController.value,
                    );
                    final dx = (eased * travelDistance) - segmentWidth;

                    return Transform.translate(
                      offset: Offset(dx, 0),
                      child: child,
                    );
                  },
                  child: Container(
                    width: segmentWidth,
                    height: barHeight,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(barHeight),
                      gradient: LinearGradient(
                        colors: [
                          palette.segmentColor.withValues(alpha: 0.72),
                          palette.segmentColor,
                          palette.segmentColor.withValues(alpha: 0.72),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _glowCircle({required double size, required Color color}) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 68, sigmaY: 68),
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
}

class _SplashPalette {
  const _SplashPalette({
    required this.scaffoldBackground,
    required this.backgroundGradient,
    required this.topGlowColor,
    required this.bottomGlowColor,
    required this.highlightGlowColor,
    required this.glowAlpha,
    required this.glassFillGradient,
    required this.glassBorderColor,
    required this.specularHighlightColor,
    required this.logoShadowColor,
    required this.logoTopHighlightShadow,
    required this.heartColor,
    required this.titleColor,
    required this.taglineColor,
    required this.trackColor,
    required this.segmentColor,
  });

  final Color scaffoldBackground;
  final List<Color> backgroundGradient;
  final Color topGlowColor;
  final Color bottomGlowColor;
  final Color highlightGlowColor;
  final double glowAlpha;
  final List<Color> glassFillGradient;
  final Color glassBorderColor;
  final Color specularHighlightColor;
  final Color logoShadowColor;
  final Color logoTopHighlightShadow;
  final Color heartColor;
  final Color titleColor;
  final Color taglineColor;
  final Color trackColor;
  final Color segmentColor;

  factory _SplashPalette.fromBrightness(bool isDark) {
    if (isDark) {
      return _SplashPalette(
        scaffoldBackground: const Color(0xFF1A1016),
        backgroundGradient: const [
          Color(0xFF2B1622),
          Color(0xFF21121B),
          Color(0xFF140B10),
        ],
        topGlowColor: const Color(0xFFD95D8A),
        bottomGlowColor: const Color(0xFF9C3E68),
        highlightGlowColor: const Color(0xFFFFB6D0),
        glowAlpha: 0.24,
        glassFillGradient: [
          Colors.white.withValues(alpha: 0.18),
          const Color(0xFFFFB6D0).withValues(alpha: 0.08),
        ],
        glassBorderColor: Colors.white.withValues(alpha: 0.28),
        specularHighlightColor: Colors.white.withValues(alpha: 0.22),
        logoShadowColor: Colors.black.withValues(alpha: 0.45),
        logoTopHighlightShadow: const Color(0xFFFF9EC0).withValues(alpha: 0.10),
        heartColor: const Color(0xFFFF7AA8),
        titleColor: const Color(0xFFFFE7F0),
        taglineColor: const Color(0xFFD5A9BC),
        trackColor: const Color(0xFFFF7AA8).withValues(alpha: 0.18),
        segmentColor: const Color(0xFFFF7AA8),
      );
    }

    return _SplashPalette(
      scaffoldBackground: const Color(0xFFFFF5F9),
      backgroundGradient: const [
        Color(0xFFFFDDE9),
        Color(0xFFFAD0E1),
        Color(0xFFFFF7FA),
      ],
      topGlowColor: const Color(0xFFFF8FB7),
      bottomGlowColor: const Color(0xFFE99EC0),
      highlightGlowColor: Colors.white,
      glowAlpha: 0.44,
      glassFillGradient: [
        Colors.white.withValues(alpha: 0.52),
        const Color(0xFFFFEAF2).withValues(alpha: 0.24),
      ],
      glassBorderColor: Colors.white.withValues(alpha: 0.80),
      specularHighlightColor: Colors.white.withValues(alpha: 0.45),
      logoShadowColor: const Color(0xFFB94D79).withValues(alpha: 0.16),
      logoTopHighlightShadow: Colors.white.withValues(alpha: 0.60),
      heartColor: const Color(0xFFD95D8A),
      titleColor: const Color(0xFF793D59),
      taglineColor: const Color(0xFF95647A),
      trackColor: const Color(0xFFD95D8A).withValues(alpha: 0.16),
      segmentColor: const Color(0xFFD95D8A),
    );
  }
}
