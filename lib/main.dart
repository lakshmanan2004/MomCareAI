import 'core/data/care_sync.dart';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'app/localization/app_locale_controller.dart';
import 'app/localization/app_localizations.dart';
import 'app/router/app_router.dart';
import 'app/theme/portal_background_controller.dart';
import 'app/theme/theme_controller.dart';
import 'features/splash/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AppLocaleController.loadSavedLocale();
  AppThemeController.loadSavedTheme();
  PortalBackgroundController.loadSaved();
  runApp(const MomCareApp());
}

class MomCareApp extends StatelessWidget {
  const MomCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeController.themeMode,
      builder: (context, mode, _) {
        return ValueListenableBuilder<Locale>(
          valueListenable: AppLocaleController.locale,
          builder: (context, locale, _) {
            return MaterialApp(
              navigatorKey: careNavigatorKey,
              title: 'MomCare AI',
              debugShowCheckedModeBanner: false,
              locale: locale,
              supportedLocales: AppLocaleController.supportedLocales,
              localizationsDelegates: [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
                GlobalCupertinoLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
              themeMode: mode,
              scrollBehavior: const MaterialScrollBehavior().copyWith(
                overscroll: false,
              ),
              theme: ThemeData(
                useMaterial3: true,
                brightness: Brightness.light,
                fontFamily: 'SF Pro Display',
                colorSchemeSeed: const Color(0xFFD95D8A),
                appBarTheme: const AppBarTheme(
                  scrolledUnderElevation: 0,
                  surfaceTintColor: Colors.transparent,
                ),
              ),
              darkTheme: ThemeData(
                useMaterial3: true,
                brightness: Brightness.dark,
                fontFamily: 'SF Pro Display',
                colorSchemeSeed: const Color(0xFFFF7AA8),
                appBarTheme: const AppBarTheme(
                  scrolledUnderElevation: 0,
                  surfaceTintColor: Colors.transparent,
                ),
              ),
              builder: (context, child) => CareStatus(child: child!),
              home: const SplashScreen(),
              onGenerateRoute: AppRouter.onGenerateRoute,
              onUnknownRoute: AppRouter.onUnknownRoute,
            );
          },
        );
      },
    );
  }
}
