import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/localization/app_localizations.dart';
import '../authentication/auth_controller.dart';
import '../authentication/auth_models.dart';
import '../authentication/auth_navigation.dart';
import '../authentication/login_screen.dart';
import '../dad/home/dad_home_screen.dart';
import '../mom/home/mom_home_screen.dart';

enum _PortalType { mom, dad }

/// Production-quality Apple-inspired Liquid Glass Portal Selection screen.
///
/// Allows the user to choose between the Mom Portal and Dad Portal.
class PortalSelectionScreen extends StatefulWidget {
  const PortalSelectionScreen({
    super.key,
    this.authController,
    this.bypassAuth = false,
  });

  final AuthController? authController;
  final bool bypassAuth;

  @override
  State<PortalSelectionScreen> createState() => _PortalSelectionScreenState();
}

class _PortalSelectionScreenState extends State<PortalSelectionScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final Animation<double> _headerFade;
  late final Animation<Offset> _headerSlide;
  late final Animation<double> _momFade;
  late final Animation<Offset> _momSlide;
  late final Animation<double> _dadFade;
  late final Animation<Offset> _dadSlide;

  _PortalType? _selectedPortal;
  bool _isNavigating = false;
  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );

    _headerFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
    );
    _headerSlide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
      ),
    );

    _momFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.18, 0.78, curve: Curves.easeOut),
    );
    _momSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.18, 0.78, curve: Curves.easeOutCubic),
      ),
    );

    _dadFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.32, 0.95, curve: Curves.easeOut),
    );
    _dadSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.32, 0.95, curve: Curves.easeOutCubic),
      ),
    );

    _entranceController.forward();
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _entranceController.dispose();
    super.dispose();
  }

  void _onSelectPortal(_PortalType portal) {
    if (_isNavigating) return;

    setState(() {
      _selectedPortal = portal;
      _isNavigating = true;
    });

    _navigationTimer?.cancel();
    _navigationTimer = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;

      final authRole =
          portal == _PortalType.mom ? AuthPortalRole.mom : AuthPortalRole.dad;
      final controller = widget.authController ?? AuthController.instance;

      late final Widget destination;
      if (widget.bypassAuth) {
        destination = portal == _PortalType.mom
            ? const MomHomeScreen()
            : const DadHomeScreen();
      } else if (controller.isAuthenticated && controller.currentUser != null) {
        final next = controller.resolveNextDestination(
          controller.currentUser!,
          fallbackRole: authRole,
        );
        destination = buildAuthDestinationWidget(
          destination: next,
          role: controller.currentUser!.role ?? authRole,
          controller: controller,
        );
      } else {
        destination = LoginScreen(
          role: authRole,
          controller: controller,
        );
      }

      Navigator.of(context)
          .push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 420),
          reverseTransitionDuration: const Duration(milliseconds: 320),
          pageBuilder: (context, animation, secondaryAnimation) => destination,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.03),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        ),
      )
          .then((_) {
        if (!mounted) return;
        setState(() {
          _selectedPortal = null;
          _isNavigating = false;
        });
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = _PortalPalette.fromBrightness(isDark);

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
                      child: Center(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: isCompact ? 18 : 28,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                FadeTransition(
                                  opacity: _headerFade,
                                  child: SlideTransition(
                                    position: _headerSlide,
                                    child: _buildHeader(palette, isCompact),
                                  ),
                                ),
                                SizedBox(height: isCompact ? 22 : 34),
                                FadeTransition(
                                  opacity: _momFade,
                                  child: SlideTransition(
                                    position: _momSlide,
                                    child: _PortalCard(
                                      palette: palette,
                                      title: AppLocalizations.of(context)
                                          .momPortalTitle,
                                      description: AppLocalizations.of(context)
                                          .momPortalDesc,
                                      icon: Icons.favorite_rounded,
                                      accentColor: const Color(0xFFD95D8A),
                                      tintColor: palette.momTint,
                                      isSelected:
                                          _selectedPortal == _PortalType.mom,
                                      isCompact: isCompact,
                                      onTap: () =>
                                          _onSelectPortal(_PortalType.mom),
                                    ),
                                  ),
                                ),
                                SizedBox(height: isCompact ? 16 : 20),
                                FadeTransition(
                                  opacity: _dadFade,
                                  child: SlideTransition(
                                    position: _dadSlide,
                                    child: _PortalCard(
                                      palette: palette,
                                      title: AppLocalizations.of(context)
                                          .dadPortalTitle,
                                      description: AppLocalizations.of(context)
                                          .dadPortalDesc,
                                      icon: Icons.family_restroom_rounded,
                                      accentColor: const Color(0xFF5794D6),
                                      tintColor: palette.dadTint,
                                      isSelected:
                                          _selectedPortal == _PortalType.dad,
                                      isCompact: isCompact,
                                      onTap: () =>
                                          _onSelectPortal(_PortalType.dad),
                                    ),
                                  ),
                                ),
                              ],
                            ),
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

  Widget _buildHeader(_PortalPalette palette, bool isCompact) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: isCompact ? 56 : 64,
          height: isCompact ? 56 : 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: palette.badgeFill,
            border: Border.all(color: palette.glassBorder, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: palette.headerShadow,
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset(
            'assets/images/momcare_logo.png',
            fit: BoxFit.cover,
          ),
        ),
        SizedBox(height: isCompact ? 14 : 20),
        Text(
          AppLocalizations.of(context).isTamil
              ? 'MomCare AI-க்கு வரவேற்கிறோம்'
              : 'Welcome to MomCare AI',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: isCompact ? 26 : 30,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
            height: 1.15,
            color: palette.titleColor,
          ),
        ),
        SizedBox(height: isCompact ? 8 : 10),
        Text(
          AppLocalizations.of(context).isTamil
              ? 'உங்கள் போர்டலைத் தேர்வு செய்யுங்கள். பின்னர் சுயவிவரத்தில் எப்போது வேண்டுமானாலும் மாற்றலாம்.'
              : 'Choose your space. You can switch accounts or portals anytime from Profile.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: isCompact ? 14.5 : 15.5,
            fontWeight: FontWeight.w400,
            height: 1.45,
            color: palette.subtitleColor,
          ),
        ),
      ],
    );
  }

  Widget _buildAmbientBackground(
    _PortalPalette palette,
    double shortestSide,
  ) {
    final largeCircle = (shortestSide * 0.85).clamp(240.0, 360.0);
    final mediumCircle = (shortestSide * 0.56).clamp(160.0, 240.0);

    return Stack(
      children: [
        Positioned(
          top: -largeCircle * 0.30,
          right: -largeCircle * 0.25,
          child: _glowCircle(largeCircle, palette.topGlow),
        ),
        Positioned(
          bottom: -largeCircle * 0.28,
          left: -largeCircle * 0.25,
          child: _glowCircle(largeCircle, palette.bottomGlow),
        ),
        Positioned(
          top: largeCircle * 0.45,
          left: -mediumCircle * 0.42,
          child: _glowCircle(mediumCircle, palette.highlightGlow),
        ),
      ],
    );
  }

  Widget _glowCircle(double size, Color color) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 66, sigmaY: 66),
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

class _PortalCard extends StatefulWidget {
  const _PortalCard({
    required this.palette,
    required this.title,
    required this.description,
    required this.icon,
    required this.accentColor,
    required this.tintColor,
    required this.isSelected,
    required this.isCompact,
    required this.onTap,
  });

  final _PortalPalette palette;
  final String title;
  final String description;
  final IconData icon;
  final Color accentColor;
  final Color tintColor;
  final bool isSelected;
  final bool isCompact;
  final VoidCallback onTap;

  @override
  State<_PortalCard> createState() => _PortalCardState();
}

class _PortalCardState extends State<_PortalCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final scale = _isPressed
        ? 0.975
        : (widget.isSelected ? 1.015 : 1.0);

    final borderColor = widget.isSelected
        ? widget.accentColor.withValues(alpha: 0.85)
        : widget.palette.glassBorder;

    final borderWidth = widget.isSelected ? 2.0 : 1.4;

    return AnimatedScale(
      scale: scale,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: widget.isSelected
                  ? widget.accentColor.withValues(alpha: 0.28)
                  : widget.palette.cardShadow,
              blurRadius: widget.isSelected ? 36 : 28,
              spreadRadius: widget.isSelected ? 2 : 0,
              offset: Offset(0, widget.isSelected ? 14 : 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(28),
                splashColor: widget.accentColor.withValues(alpha: 0.14),
                highlightColor: widget.accentColor.withValues(alpha: 0.08),
                onHighlightChanged: (pressed) {
                  setState(() {
                    _isPressed = pressed;
                  });
                },
                onTap: widget.onTap,
                child: Stack(
                  children: [
                    // Translucent Liquid Glass base.
                    Container(
                      padding: EdgeInsets.all(widget.isCompact ? 18 : 22),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            widget.palette.glassTopFill,
                            widget.tintColor,
                          ],
                        ),
                        border: Border.all(
                          color: borderColor,
                          width: borderWidth,
                        ),
                      ),
                      child: Row(
                        children: [
                          // Portal icon container.
                          Container(
                            width: widget.isCompact ? 56 : 64,
                            height: widget.isCompact ? 56 : 64,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  widget.accentColor.withValues(alpha: 0.22),
                                  widget.accentColor.withValues(alpha: 0.10),
                                ],
                              ),
                              border: Border.all(
                                color:
                                    widget.accentColor.withValues(alpha: 0.28),
                                width: 1.2,
                              ),
                            ),
                            child: Icon(
                              widget.icon,
                              size: widget.isCompact ? 28 : 32,
                              color: widget.accentColor,
                            ),
                          ),
                          const SizedBox(width: 16),
                          // Text content.
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  widget.title,
                                  style: TextStyle(
                                    fontSize: widget.isCompact ? 18.5 : 20,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.4,
                                    color: widget.palette.titleColor,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  widget.description,
                                  style: TextStyle(
                                    fontSize: widget.isCompact ? 13 : 13.8,
                                    fontWeight: FontWeight.w400,
                                    height: 1.42,
                                    color: widget.palette.subtitleColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          // Selection / navigation indicator.
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: widget.isSelected
                                  ? widget.accentColor
                                  : widget.accentColor.withValues(alpha: 0.12),
                            ),
                            child: Icon(
                              widget.isSelected
                                  ? Icons.check_rounded
                                  : Icons.arrow_forward_ios_rounded,
                              size: widget.isSelected ? 18 : 14,
                              color: widget.isSelected
                                  ? Colors.white
                                  : widget.accentColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Top-left specular highlight sheen.
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.center,
                              colors: [
                                widget.palette.specularHighlight,
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PortalPalette {
  const _PortalPalette({
    required this.scaffoldBackground,
    required this.backgroundGradient,
    required this.topGlow,
    required this.bottomGlow,
    required this.highlightGlow,
    required this.glassTopFill,
    required this.momTint,
    required this.dadTint,
    required this.glassBorder,
    required this.specularHighlight,
    required this.badgeFill,
    required this.headerShadow,
    required this.cardShadow,
    required this.titleColor,
    required this.subtitleColor,
  });

  final Color scaffoldBackground;
  final List<Color> backgroundGradient;
  final Color topGlow;
  final Color bottomGlow;
  final Color highlightGlow;
  final Color glassTopFill;
  final Color momTint;
  final Color dadTint;
  final Color glassBorder;
  final Color specularHighlight;
  final Color badgeFill;
  final Color headerShadow;
  final Color cardShadow;
  final Color titleColor;
  final Color subtitleColor;

  factory _PortalPalette.fromBrightness(bool isDark) {
    if (isDark) {
      return _PortalPalette(
        scaffoldBackground: const Color(0xFF1A1016),
        backgroundGradient: const [
          Color(0xFF2B1622),
          Color(0xFF21121B),
          Color(0xFF140B10),
        ],
        topGlow: const Color(0xFFD95D8A).withValues(alpha: 0.24),
        bottomGlow: const Color(0xFF5794D6).withValues(alpha: 0.16),
        highlightGlow: const Color(0xFFFFB6D0).withValues(alpha: 0.12),
        glassTopFill: Colors.white.withValues(alpha: 0.14),
        momTint: const Color(0xFFD95D8A).withValues(alpha: 0.12),
        dadTint: const Color(0xFF5794D6).withValues(alpha: 0.12),
        glassBorder: Colors.white.withValues(alpha: 0.24),
        specularHighlight: Colors.white.withValues(alpha: 0.18),
        badgeFill: Colors.white.withValues(alpha: 0.12),
        headerShadow: Colors.black.withValues(alpha: 0.35),
        cardShadow: Colors.black.withValues(alpha: 0.42),
        titleColor: const Color(0xFFFFE7F0),
        subtitleColor: const Color(0xFFD5A9BC),
      );
    }

    return _PortalPalette(
      scaffoldBackground: const Color(0xFFFFF5F9),
      backgroundGradient: const [
        Color(0xFFFFDDE9),
        Color(0xFFFFEEF4),
        Color(0xFFFFFFFF),
      ],
      topGlow: const Color(0xFFFF8FB7).withValues(alpha: 0.38),
      bottomGlow: const Color(0xFF8ABAE8).withValues(alpha: 0.22),
      highlightGlow: Colors.white.withValues(alpha: 0.52),
      glassTopFill: Colors.white.withValues(alpha: 0.64),
      momTint: const Color(0xFFFFE2ED).withValues(alpha: 0.45),
      dadTint: const Color(0xFFE5F0FC).withValues(alpha: 0.45),
      glassBorder: Colors.white.withValues(alpha: 0.84),
      specularHighlight: Colors.white.withValues(alpha: 0.50),
      badgeFill: Colors.white.withValues(alpha: 0.65),
      headerShadow: const Color(0xFFB94D79).withValues(alpha: 0.12),
      cardShadow: const Color(0xFFB94D79).withValues(alpha: 0.12),
      titleColor: const Color(0xFF6B354E),
      subtitleColor: const Color(0xFF8C5E73),
    );
  }
}
