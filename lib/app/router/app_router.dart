import 'package:material_ui/material_ui.dart';

import '../../features/authentication/pregnancy_setup_screen.dart';
import '../../features/authentication/pregnancy_setup_step2_screen.dart';
import '../../features/authentication/pregnancy_setup_step3_screen.dart';
import '../../features/dad/home/dad_home_screen.dart';
import '../../features/mom/home/mom_dashboard_palette.dart';
import '../../features/mom/home/mom_glass_card.dart';
import '../../features/mom/home/mom_home_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/portal_selection/portal_selection_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../localization/language_selection_screen.dart';

class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String languageSelection = '/language-selection';
  static const String portalSelection = '/portal-selection';
  static const String momHome = '/mom/home';
  static const String dadHome = '/dad/home';
  static const String pregnancySetupStep1 = '/setup/pregnancy/step-1';
  static const String pregnancySetupStep2 = '/setup/pregnancy/step-2';
  static const String pregnancySetupStep3 = '/setup/pregnancy/step-3';
}

/// Centralized route generator and safe unknown-route fallback.
class AppRouter {
  AppRouter._();

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    final Widget? page = switch (settings.name) {
      AppRoutes.splash => const SplashScreen(),
      AppRoutes.onboarding => const OnboardingScreen(),
      AppRoutes.languageSelection => const LanguageSelectionScreen(),
      AppRoutes.portalSelection => const PortalSelectionScreen(),
      AppRoutes.momHome => const MomHomeScreen(),
      AppRoutes.dadHome => const DadHomeScreen(),
      AppRoutes.pregnancySetupStep1 => const PregnancySetupScreen(),
      AppRoutes.pregnancySetupStep2 => const PregnancySetupStep2Screen(),
      AppRoutes.pregnancySetupStep3 => const PregnancySetupStep3Screen(),
      _ => null,
    };

    if (page == null) return null;
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => page,
    );
  }

  static Route<dynamic> onUnknownRoute(RouteSettings settings) {
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (context) => _UnknownRouteScreen(routeName: settings.name),
    );
  }
}

class _UnknownRouteScreen extends StatelessWidget {
  const _UnknownRouteScreen({this.routeName});

  final String? routeName;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);

    return Scaffold(
      backgroundColor: palette.scaffoldBackground,
      body: Container(
        constraints: const BoxConstraints.expand(),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: palette.backgroundGradient,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: MomGlassCard(
                  palette: palette,
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.explore_off_rounded,
                        size: 40,
                        color: palette.accentColor,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Page Not Found',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: palette.titleColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        routeName == null
                            ? 'The requested screen could not be found.'
                            : 'Route "$routeName" is not available.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: palette.subtitleColor,
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: () {
                          Navigator.of(context).pushNamedAndRemoveUntil(
                            AppRoutes.portalSelection,
                            (route) => false,
                          );
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accentColor,
                        ),
                        child: const Text(
                          'Return to Portal Selection',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
