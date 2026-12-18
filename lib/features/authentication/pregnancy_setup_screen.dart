import 'package:material_ui/material_ui.dart';

import 'auth_controller.dart';
import 'auth_glass_widgets.dart';
import 'auth_models.dart';
import 'auth_strings.dart';
import 'auth_navigation.dart';
import 'pregnancy_setup_step2_screen.dart';
import 'pregnancy_setup_step4_screen.dart';

enum PregnancyDateOption { lmp, edd }

enum PregnancyExpectingType { singleton, twins, triplets, notSure }

/// Step 1 of Pregnancy Information Setup (UI-only, local screen state).
class PregnancySetupScreen extends StatefulWidget {
  const PregnancySetupScreen({super.key, this.controller});

  final AuthController? controller;

  @override
  State<PregnancySetupScreen> createState() => _PregnancySetupScreenState();
}

class _PregnancySetupScreenState extends State<PregnancySetupScreen> {
  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  PregnancyDateOption? _selectedDateOption;
  DateTime? _selectedDate;
  PregnancyExpectingType? _selectedExpectingType;
  PregnancyStep2Draft? _step2Draft;

  String? _dateValidationError;
  String? _typeValidationError;

  AuthController get _controller =>
      widget.controller ?? AuthController.instance;

  bool _skipping = false;

  Future<void> _skipDates(AuthStrings strings) async {
    if (_skipping) return;
    setState(() => _skipping = true);
    try {
      if (_controller.isAuthenticated) {
        await _controller.completePregnancySetup();
      }
      if (!mounted) return;
      await navigateToAuthDestination(
        context,
        destination: AuthDestination.momDashboard,
        role: AuthPortalRole.mom,
        controller: _controller,
        clearStack: true,
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _dateValidationError = strings.isTamil
              ? 'மீண்டும் முயற்சிக்கவும்.'
              : 'We couldn’t save this. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _skipping = false);
    }
  }

  Future<void> _selectDateOption(
    PregnancyDateOption option,
    AuthStrings strings,
  ) async {
    final optionChanged = _selectedDateOption != option;
    setState(() {
      _selectedDateOption = option;
      if (optionChanged) {
        _selectedDate = null;
      }
      _dateValidationError = null;
    });
    await _openDatePicker(option, strings);
  }

  Future<void> _openDatePicker(
    PregnancyDateOption option,
    AuthStrings strings,
  ) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isLmp = option == PregnancyDateOption.lmp;

    final firstDate = isLmp
        ? today.subtract(const Duration(days: 294))
        : today.subtract(const Duration(days: 30));
    final lastDate = isLmp
        ? today
        : DateTime(today.year, today.month, today.day + 280);
    final initialDate =
        _selectedDate != null &&
            !_selectedDate!.isBefore(firstDate) &&
            !_selectedDate!.isAfter(lastDate)
        ? _selectedDate!
        : (isLmp
              ? today.subtract(const Duration(days: 70))
              : today.add(const Duration(days: 180)));

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (picked == null || !mounted) return;

    final normalized = DateTime(picked.year, picked.month, picked.day);
    if (isLmp && normalized.isAfter(today)) {
      setState(() {
        _dateValidationError = strings.invalidLmpFuture;
      });
      return;
    }

    setState(() {
      _selectedDate = normalized;
      _dateValidationError = null;
    });
  }

  String _formatReadableDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')} '
        '${_months[date.month - 1]} ${date.year}';
  }

  Future<void> _handleContinue(AuthStrings strings) async {
    String? dateError;
    String? typeError;

    if (_selectedDateOption == null) {
      dateError = strings.selectDateOptionError;
    } else if (_selectedDate == null) {
      dateError = strings.selectDateValueError;
    } else if (_selectedDateOption == PregnancyDateOption.lmp) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      if (_selectedDate!.isAfter(today)) {
        dateError = strings.invalidLmpFuture;
      }
    }

    if (_selectedExpectingType == null) {
      typeError = strings.selectPregnancyTypeError;
    }

    setState(() {
      _dateValidationError = dateError;
      _typeValidationError = typeError;
    });

    if (dateError == null && typeError == null) {
      final step1Summary = PregnancyStep1Summary(
        dateOption: _selectedDateOption!,
        selectedDate: _selectedDate!,
        expectingType: _selectedExpectingType!,
      );
      final result = await Navigator.of(context)
          .push<PregnancySetupStep2Result>(
            MaterialPageRoute<PregnancySetupStep2Result>(
              builder: (_) => PregnancySetupStep2Screen(
                controller: _controller,
                step1Data: step1Summary,
                initialDraft: _step2Draft,
              ),
            ),
          );
      if (result != null && mounted) {
        setState(() {
          _step2Draft = result.draft;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AuthPortalPalette.resolve(
      isDark: isDark,
      role: AuthPortalRole.mom,
    );

    return AuthGlassScaffold(
      role: AuthPortalRole.mom,
      controller: _controller,
      showBackButton: false,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final strings = AuthStrings.fromLanguage(_controller.language);

          return AuthGlassCard(
            palette: palette,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Progress Header
                Text(
                  strings.pregnancyStep1Label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: palette.accentColor,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: 0.5,
                    minHeight: 6,
                    backgroundColor: palette.badgeFill,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      palette.accentColor,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  strings.pregnancyStep1Title,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  strings.pregnancyStep1Subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: palette.subtitleColor,
                  ),
                ),
                const SizedBox(height: 22),

                // Section A – Pregnancy Date
                Text(
                  strings.pregnancyDateQuestion,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 12),
                PregnancyOptionCard(
                  palette: palette,
                  icon: Icons.event_note_rounded,
                  title: strings.lmpCardTitle,
                  subtitle: strings.lmpCardSubtitle,
                  selectedDate: _selectedDateOption == PregnancyDateOption.lmp
                      ? _selectedDate
                      : null,
                  isSelected: _selectedDateOption == PregnancyDateOption.lmp,
                  onTap: () =>
                      _selectDateOption(PregnancyDateOption.lmp, strings),
                ),
                const SizedBox(height: 10),
                PregnancyOptionCard(
                  palette: palette,
                  icon: Icons.calendar_month_rounded,
                  title: strings.eddCardTitle,
                  subtitle: strings.eddCardSubtitle,
                  selectedDate: _selectedDateOption == PregnancyDateOption.edd
                      ? _selectedDate
                      : null,
                  isSelected: _selectedDateOption == PregnancyDateOption.edd,
                  onTap: () =>
                      _selectDateOption(PregnancyDateOption.edd, strings),
                ),
                TextButton(
                  onPressed: _skipping ? null : () => _skipDates(strings),
                  child: Text(
                    strings.isTamil
                        ? 'தேதி தெரியவில்லை. பிறகு சேர்க்கிறேன்'
                        : 'I’m not sure yet. Skip for now',
                  ),
                ),
                Text(
                  strings.isTamil
                      ? 'இது 28 நாள் சுழற்சியை அடிப்படையாகக் கொண்ட கணிப்பு. மாதவிடாய் சீராக இல்லாவிட்டால் உங்கள் மருத்துவர் தேதியை மாற்றலாம்.'
                      : 'We estimate from a 28-day cycle. Your doctor may adjust the date, especially if your periods are irregular.',
                  style: TextStyle(color: palette.subtitleColor, height: 1.4),
                ),
                if (_selectedDateOption != null) ...[
                  const SizedBox(height: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _openDatePicker(_selectedDateOption!, strings),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: palette.inputFill,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _selectedDate != null
                              ? palette.accentColor
                              : palette.glassBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 20,
                            color: palette.accentColor,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.selectedDateLabel,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _selectedDate != null
                                      ? _formatReadableDate(_selectedDate!)
                                      : strings.selectDateButton,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: _selectedDate != null
                                        ? palette.titleColor
                                        : palette.accentColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            _selectedDate != null
                                ? strings.changeDateLabel
                                : strings.selectDateButton,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: palette.accentColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (_dateValidationError != null) ...[
                  const SizedBox(height: 10),
                  AuthFeedbackBanner(
                    palette: palette,
                    message: _dateValidationError!,
                  ),
                ],
                const SizedBox(height: 24),

                // Section B – Pregnancy Type
                Text(
                  strings.pregnancyTypeQuestion,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 12),
                PregnancyOptionCard(
                  palette: palette,
                  icon: Icons.child_care_rounded,
                  title: strings.singletonTitle,
                  subtitle: strings.singletonSubtitle,
                  isSelected:
                      _selectedExpectingType ==
                      PregnancyExpectingType.singleton,
                  onTap: () => setState(() {
                    _selectedExpectingType = PregnancyExpectingType.singleton;
                    _typeValidationError = null;
                  }),
                ),
                const SizedBox(height: 10),
                PregnancyOptionCard(
                  palette: palette,
                  icon: Icons.people_outline_rounded,
                  title: strings.twinsTitle,
                  subtitle: strings.twinsSubtitle,
                  isSelected:
                      _selectedExpectingType == PregnancyExpectingType.twins,
                  onTap: () => setState(() {
                    _selectedExpectingType = PregnancyExpectingType.twins;
                    _typeValidationError = null;
                  }),
                ),
                const SizedBox(height: 10),
                PregnancyOptionCard(
                  palette: palette,
                  icon: Icons.groups_rounded,
                  title: strings.tripletsTitle,
                  subtitle: strings.tripletsSubtitle,
                  isSelected:
                      _selectedExpectingType == PregnancyExpectingType.triplets,
                  onTap: () => setState(() {
                    _selectedExpectingType = PregnancyExpectingType.triplets;
                    _typeValidationError = null;
                  }),
                ),
                const SizedBox(height: 10),
                PregnancyOptionCard(
                  palette: palette,
                  icon: Icons.help_outline_rounded,
                  title: strings.notSureTitle,
                  subtitle: strings.notSureSubtitle,
                  isSelected:
                      _selectedExpectingType == PregnancyExpectingType.notSure,
                  onTap: () => setState(() {
                    _selectedExpectingType = PregnancyExpectingType.notSure;
                    _typeValidationError = null;
                  }),
                ),
                if (_typeValidationError != null) ...[
                  const SizedBox(height: 10),
                  AuthFeedbackBanner(
                    palette: palette,
                    message: _typeValidationError!,
                  ),
                ],
                const SizedBox(height: 24),

                // Section C – Continue Button
                AuthPrimaryButton(
                  palette: palette,
                  label: strings.continueButton,
                  onPressed: () => _handleContinue(strings),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class PregnancyOptionCard extends StatelessWidget {
  const PregnancyOptionCard({
    super.key,
    required this.palette,
    required this.icon,
    required this.title,
    this.subtitle,
    this.selectedDate,
    required this.isSelected,
    required this.onTap,
  });

  final AuthPortalPalette palette;
  final IconData icon;
  final String title;
  final String? subtitle;
  final DateTime? selectedDate;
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
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: palette.accentColor.withValues(alpha: 0.16),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? palette.accentColor : palette.badgeFill,
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: isSelected ? Colors.white : palette.accentColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: palette.subtitleColor,
                        ),
                      ),
                    ],
                    if (selectedDate != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        'Selected: ${_formatOptionDate(selectedDate!)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: palette.accentColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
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

  String _formatOptionDate(DateTime date) {
    const months = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${date.day.toString().padLeft(2, '0')} '
        '${months[date.month - 1]} ${date.year}';
  }
}
