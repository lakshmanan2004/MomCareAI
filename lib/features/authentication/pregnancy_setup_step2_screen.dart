import 'package:material_ui/material_ui.dart';

import 'auth_controller.dart';
import 'auth_glass_widgets.dart';
import 'auth_models.dart';
import 'auth_strings.dart';
import 'pregnancy_setup_screen.dart';
import 'pregnancy_setup_step3_screen.dart';
import 'pregnancy_setup_step4_screen.dart';

enum PregnancyConfirmationStatus { homeTest, doctorOrScan, notYetConfirmed }

enum FirstPregnancyAnswer { yes, no, preferNotToSay }

class PregnancyStep2Draft {
  const PregnancyStep2Draft({
    this.confirmation,
    this.firstPregnancy,
    this.additionalNotes = '',
  });

  final PregnancyConfirmationStatus? confirmation;
  final FirstPregnancyAnswer? firstPregnancy;
  final String additionalNotes;
}

class PregnancySetupStep2Result {
  const PregnancySetupStep2Result({
    required this.draft,
    this.editTarget,
  });

  final PregnancyStep2Draft draft;
  final PregnancySetupEditTarget? editTarget;
}

/// Step 2 of Pregnancy Information Setup (UI-only, local screen state).
class PregnancySetupStep2Screen extends StatefulWidget {
  const PregnancySetupStep2Screen({
    super.key,
    this.controller,
    this.step1Data,
    this.initialDraft,
  });

  final AuthController? controller;
  final PregnancyStep1Summary? step1Data;
  final PregnancyStep2Draft? initialDraft;

  @override
  State<PregnancySetupStep2Screen> createState() =>
      _PregnancySetupStep2ScreenState();
}

class _PregnancySetupStep2ScreenState extends State<PregnancySetupStep2Screen> {
  PregnancyConfirmationStatus? _confirmation;
  FirstPregnancyAnswer? _firstPregnancy;
  late final TextEditingController _notesController;
  PregnancyStep3Draft? _step3Draft;

  String? _confirmationError;
  String? _firstPregnancyError;

  AuthController get _controller => widget.controller ?? AuthController.instance;

  @override
  void initState() {
    super.initState();
    _confirmation = widget.initialDraft?.confirmation;
    _firstPregnancy = widget.initialDraft?.firstPregnancy;
    _notesController = TextEditingController(
      text: widget.initialDraft?.additionalNotes ?? '',
    );
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  void _handleBack() {
    Navigator.of(context).pop(
      PregnancySetupStep2Result(
        draft: PregnancyStep2Draft(
          confirmation: _confirmation,
          firstPregnancy: _firstPregnancy,
          additionalNotes: _notesController.text,
        ),
      ),
    );
  }

  Future<void> _handleContinue(AuthStrings strings) async {
    FocusScope.of(context).unfocus();
    String? confirmationErr;
    String? firstPregnancyErr;

    if (_confirmation == null) {
      confirmationErr = strings.confirmationRequiredError;
    }
    if (_firstPregnancy == null) {
      firstPregnancyErr = strings.firstPregnancyRequiredError;
    }

    setState(() {
      _confirmationError = confirmationErr;
      _firstPregnancyError = firstPregnancyErr;
    });

    if (confirmationErr == null && firstPregnancyErr == null) {
      final step2Draft = PregnancyStep2Draft(
        confirmation: _confirmation,
        firstPregnancy: _firstPregnancy,
        additionalNotes: _notesController.text,
      );
      final result = await Navigator.of(context).push<PregnancySetupStep3Result>(
        MaterialPageRoute<PregnancySetupStep3Result>(
          builder: (_) => PregnancySetupStep3Screen(
            controller: _controller,
            step1Data: widget.step1Data,
            step2Data: step2Draft,
            initialDraft: _step3Draft,
          ),
        ),
      );
      if (result != null && mounted) {
        setState(() {
          _step3Draft = result.draft;
        });
        if (result.editTarget == PregnancySetupEditTarget.step1) {
          Navigator.of(context).pop(
            PregnancySetupStep2Result(
              draft: step2Draft,
              editTarget: PregnancySetupEditTarget.step1,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette =
        AuthPortalPalette.resolve(isDark: isDark, role: AuthPortalRole.mom);

    return AuthGlassScaffold(
      role: AuthPortalRole.mom,
      controller: _controller,
      showBackButton: true,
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
                  strings.pregnancyStep2Label,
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
                    value: 0.85,
                    minHeight: 6,
                    backgroundColor: palette.badgeFill,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      palette.accentColor,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  strings.pregnancyStep2Title,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  strings.pregnancyStep2Subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: palette.subtitleColor,
                  ),
                ),
                const SizedBox(height: 22),

                // Section A – Pregnancy Confirmation
                Text(
                  strings.confirmationQuestion,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 12),
                PregnancyOptionCard(
                  palette: palette,
                  icon: Icons.science_outlined,
                  title: strings.confirmHomeTest,
                  isSelected:
                      _confirmation == PregnancyConfirmationStatus.homeTest,
                  onTap: () => setState(() {
                    _confirmation = PregnancyConfirmationStatus.homeTest;
                    _confirmationError = null;
                  }),
                ),
                const SizedBox(height: 10),
                PregnancyOptionCard(
                  palette: palette,
                  icon: Icons.medical_services_outlined,
                  title: strings.confirmDoctorScan,
                  isSelected:
                      _confirmation == PregnancyConfirmationStatus.doctorOrScan,
                  onTap: () => setState(() {
                    _confirmation = PregnancyConfirmationStatus.doctorOrScan;
                    _confirmationError = null;
                  }),
                ),
                const SizedBox(height: 10),
                PregnancyOptionCard(
                  palette: palette,
                  icon: Icons.schedule_rounded,
                  title: strings.confirmNotYet,
                  isSelected: _confirmation ==
                      PregnancyConfirmationStatus.notYetConfirmed,
                  onTap: () => setState(() {
                    _confirmation = PregnancyConfirmationStatus.notYetConfirmed;
                    _confirmationError = null;
                  }),
                ),
                if (_confirmationError != null) ...[
                  const SizedBox(height: 10),
                  AuthFeedbackBanner(
                    palette: palette,
                    message: _confirmationError!,
                  ),
                ],
                const SizedBox(height: 24),

                // Section B – First Pregnancy
                Text(
                  strings.firstPregnancyQuestion,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 12),
                PregnancyOptionCard(
                  palette: palette,
                  icon: Icons.favorite_outline_rounded,
                  title: strings.optionYes,
                  isSelected: _firstPregnancy == FirstPregnancyAnswer.yes,
                  onTap: () => setState(() {
                    _firstPregnancy = FirstPregnancyAnswer.yes;
                    _firstPregnancyError = null;
                  }),
                ),
                const SizedBox(height: 10),
                PregnancyOptionCard(
                  palette: palette,
                  icon: Icons.family_restroom_rounded,
                  title: strings.optionNo,
                  isSelected: _firstPregnancy == FirstPregnancyAnswer.no,
                  onTap: () => setState(() {
                    _firstPregnancy = FirstPregnancyAnswer.no;
                    _firstPregnancyError = null;
                  }),
                ),
                const SizedBox(height: 10),
                PregnancyOptionCard(
                  palette: palette,
                  icon: Icons.privacy_tip_outlined,
                  title: strings.optionPreferNotToSay,
                  isSelected:
                      _firstPregnancy == FirstPregnancyAnswer.preferNotToSay,
                  onTap: () => setState(() {
                    _firstPregnancy = FirstPregnancyAnswer.preferNotToSay;
                    _firstPregnancyError = null;
                  }),
                ),
                if (_firstPregnancyError != null) ...[
                  const SizedBox(height: 10),
                  AuthFeedbackBanner(
                    palette: palette,
                    message: _firstPregnancyError!,
                  ),
                ],
                const SizedBox(height: 24),

                // Section C – Additional Information
                Text(
                  strings.additionalInfoQuestion,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notesController,
                  minLines: 3,
                  maxLines: 5,
                  style: TextStyle(fontSize: 14.5, color: palette.titleColor),
                  decoration: InputDecoration(
                    hintText: strings.additionalInfoPlaceholder,
                    hintStyle: TextStyle(
                      color: palette.subtitleColor.withValues(alpha: 0.7),
                    ),
                    filled: true,
                    fillColor: palette.inputFill,
                    contentPadding: const EdgeInsets.all(16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(color: palette.glassBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(color: palette.glassBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(
                        color: palette.accentColor,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Navigation Buttons
                Row(
                  children: [
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: OutlinedButton(
                          onPressed: _handleBack,
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: palette.accentColor),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            strings.backButton,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: palette.accentColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: AuthPrimaryButton(
                        palette: palette,
                        label: strings.continueButton,
                        onPressed: () => _handleContinue(strings),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
