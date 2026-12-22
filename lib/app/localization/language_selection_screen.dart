import 'package:material_ui/material_ui.dart';

import '../../features/authentication/auth_controller.dart';
import '../../features/authentication/auth_glass_widgets.dart';
import '../../features/authentication/auth_models.dart';
import 'app_locale_controller.dart';
import 'app_localizations.dart';

/// Liquid Glass Language Selection screen for English and Tamil.
class LanguageSelectionScreen extends StatefulWidget {
  const LanguageSelectionScreen({
    super.key,
    this.onContinue,
  });

  final VoidCallback? onContinue;

  @override
  State<LanguageSelectionScreen> createState() =>
      _LanguageSelectionScreenState();
}

class _LanguageSelectionScreenState extends State<LanguageSelectionScreen> {
  late Locale _selectedLocale;

  @override
  void initState() {
    super.initState();
    _selectedLocale = AppLocaleController.locale.value;
  }

  void _selectLocale(Locale locale) {
    setState(() {
      _selectedLocale = locale;
    });
    AppLocaleController.setLocale(locale);
    AuthController.instance.setLanguage(
      locale.languageCode == 'ta' ? AuthLanguage.tamil : AuthLanguage.english,
    );
  }

  void _handleContinue() {
    AppLocaleController.setLocale(_selectedLocale);
    AuthController.instance.setLanguage(
      _selectedLocale.languageCode == 'ta'
          ? AuthLanguage.tamil
          : AuthLanguage.english,
    );
    if (widget.onContinue != null) {
      widget.onContinue!();
      return;
    }
    Navigator.of(context).maybePop(_selectedLocale);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette =
        AuthPortalPalette.resolve(isDark: isDark, role: AuthPortalRole.mom);
    final strings = AppLocalizations(_selectedLocale);

    return Scaffold(
      backgroundColor: palette.backgroundGradient.first,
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: AuthGlassCard(
                  palette: palette,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.badgeFill,
                        ),
                        child: Icon(
                          Icons.translate_rounded,
                          size: 26,
                          color: palette.accentColor,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        strings.chooseLanguageTitle,
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          color: palette.titleColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.chooseLanguageSubtitle,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: palette.subtitleColor,
                        ),
                      ),
                      const SizedBox(height: 22),
                      _LanguageCard(
                        palette: palette,
                        badge: 'EN',
                        title: strings.englishTitle,
                        subtitle: strings.englishSubtitle,
                        isSelected: _selectedLocale.languageCode == 'en',
                        onTap: () => _selectLocale(AppLocaleController.english),
                      ),
                      const SizedBox(height: 12),
                      _LanguageCard(
                        palette: palette,
                        badge: 'த',
                        title: strings.tamilTitle,
                        subtitle: strings.tamilSubtitle,
                        isSelected: _selectedLocale.languageCode == 'ta',
                        onTap: () => _selectLocale(AppLocaleController.tamil),
                      ),
                      const SizedBox(height: 24),
                      AuthPrimaryButton(
                        palette: palette,
                        label: strings.continueLabel,
                        onPressed: _handleContinue,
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

class _LanguageCard extends StatelessWidget {
  const _LanguageCard({
    required this.palette,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  final AuthPortalPalette palette;
  final String badge;
  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: isSelected
                ? palette.accentColor.withValues(
                    alpha: palette.isDark ? 0.18 : 0.10,
                  )
                : palette.inputFill,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected ? palette.accentColor : palette.glassBorder,
              width: isSelected ? 1.6 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? palette.accentColor : palette.badgeFill,
                ),
                child: Center(
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? Colors.white : palette.accentColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: palette.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                isSelected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 22,
                color: isSelected
                    ? palette.accentColor
                    : palette.subtitleColor.withValues(alpha: 0.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
