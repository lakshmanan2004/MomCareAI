import 'private_profile_photo.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data/backend_models.dart';
import '../../core/data/pregnancy_calculations.dart';
import '../../core/data/family_context_store.dart';
import '../../core/network/authenticated_api_client.dart';
import 'auth_controller.dart';
import 'auth_glass_widgets.dart';
import 'auth_models.dart';
import 'auth_navigation.dart';
import 'auth_strings.dart';
import 'pregnancy_setup_screen.dart';
import 'pregnancy_setup_step2_screen.dart';
import 'pregnancy_setup_step3_screen.dart';

enum PregnancySetupEditTarget { step1, step2, step3 }

class PregnancyStep1Summary {
  const PregnancyStep1Summary({
    required this.dateOption,
    required this.selectedDate,
    required this.expectingType,
    this.dueDateOverride,
  });

  final PregnancyDateOption dateOption;
  final DateTime selectedDate;
  final PregnancyExpectingType expectingType;
  final DateTime? dueDateOverride;
}

/// Step 4 of Pregnancy Information Setup: Review & Confirmation (UI-only).
class PregnancySetupStep4Screen extends StatefulWidget {
  const PregnancySetupStep4Screen({
    super.key,
    required this.step1Data,
    required this.step2Data,
    required this.step3Data,
    this.controller,
    this.onEditStep,
    this.familyContextStore,
    this.partnerEmail,
  });

  final PregnancyStep1Summary step1Data;
  final PregnancyStep2Draft step2Data;
  final PregnancyStep3Draft step3Data;
  final AuthController? controller;
  final ValueChanged<PregnancySetupEditTarget>? onEditStep;
  final FamilyContextStore? familyContextStore;
  final String? partnerEmail;

  @override
  State<PregnancySetupStep4Screen> createState() =>
      _PregnancySetupStep4ScreenState();
}

class _PregnancySetupStep4ScreenState extends State<PregnancySetupStep4Screen> {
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

  bool _isConfirmed = false;
  bool _isCompleting = false;
  String? _validationError;
  String _doctorVisitFrequency = 'none';
  DateTime? _doctorVisitStartDate;

  AuthController get _controller => widget.controller ?? AuthController.instance;

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')} '
        '${_months[date.month - 1]} ${date.year}';
  }

  String _expectingLabel(PregnancyExpectingType type, AuthStrings strings) {
    return switch (type) {
      PregnancyExpectingType.singleton =>
        '${strings.singletonTitle} – ${strings.singletonSubtitle}',
      PregnancyExpectingType.twins =>
        '${strings.twinsTitle} – ${strings.twinsSubtitle}',
      PregnancyExpectingType.triplets =>
        '${strings.tripletsTitle} – ${strings.tripletsSubtitle}',
      PregnancyExpectingType.notSure =>
        '${strings.notSureTitle} – ${strings.notSureSubtitle}',
    };
  }

  String _confirmationLabel(
    PregnancyConfirmationStatus? status,
    AuthStrings strings,
  ) {
    return switch (status) {
      PregnancyConfirmationStatus.homeTest => strings.confirmHomeTest,
      PregnancyConfirmationStatus.doctorOrScan => strings.confirmDoctorScan,
      PregnancyConfirmationStatus.notYetConfirmed => strings.confirmNotYet,
      null => strings.confirmNotYet,
    };
  }

  String _firstPregnancyLabel(
    FirstPregnancyAnswer? answer,
    AuthStrings strings,
  ) {
    return switch (answer) {
      FirstPregnancyAnswer.yes => strings.optionYes,
      FirstPregnancyAnswer.no => strings.optionNo,
      FirstPregnancyAnswer.preferNotToSay => strings.optionPreferNotToSay,
      null => strings.optionPreferNotToSay,
    };
  }

  void _editStep(PregnancySetupEditTarget target) {
    if (widget.onEditStep != null) {
      widget.onEditStep!(target);
      return;
    }
    Navigator.of(context).pop(target);
  }

  Future<void> _completeSetup(AuthStrings strings) async {
    if (!_isConfirmed) {
      setState(() => _validationError = strings.finalConfirmRequiredError);
      return;
    }
    if (_doctorVisitFrequency != 'none') {
      _doctorVisitStartDate ??= DateTime.now();
    }

    setState(() {
      _validationError = null;
      _isCompleting = true;
    });

    try {
      if (_controller.isAuthenticated) {
        final store = widget.familyContextStore ?? FamilyContextStore.shared;
        final isLmp = widget.step1Data.dateOption == PregnancyDateOption.lmp;
        final req = PregnancyCreateRequest.fromSetupDates(
          lmpDate: isLmp ? widget.step1Data.selectedDate : null,
          expectedDueDate: isLmp
              ? widget.step1Data.dueDateOverride
              : widget.step1Data.selectedDate,
          localExtras: PregnancySetupExtras(
            pregnancyType: widget.step1Data.expectingType.name,
            pregnancyConfirmation: widget.step2Data.confirmation?.name,
            isFirstPregnancy: widget.step2Data.firstPregnancy == null || widget.step2Data.firstPregnancy == FirstPregnancyAnswer.preferNotToSay
                ? null
                : widget.step2Data.firstPregnancy == FirstPregnancyAnswer.yes,
            notes: widget.step2Data.additionalNotes.trim().isEmpty
                ? null
                : widget.step2Data.additionalNotes.trim(),
          ),
        );
        try {
          await store.savePregnancyFromSetup(
            req,
            partnerEmail: widget.partnerEmail,
          );
        } on BackendApiException catch (e) {
          if (!mounted) return;
          setState(() => _validationError = e.message);
          return;
        }
        await AuthenticatedApiClient().patchJson(
          '/users/profile',
          body: {
            'doctor_visit_frequency': _doctorVisitFrequency,
            if (_doctorVisitFrequency != 'none' && _doctorVisitStartDate != null)
              'doctor_visit_start_date':
                  '${_doctorVisitStartDate!.year.toString().padLeft(4, '0')}-${_doctorVisitStartDate!.month.toString().padLeft(2, '0')}-${_doctorVisitStartDate!.day.toString().padLeft(2, '0')}',
          },
        );
        final photo = widget.step3Data.photo;
        if (photo != null) await savePrivatePhoto(photo.bytes);
        await _controller.completePregnancySetup();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(strings.setupCompletedLocalMessage),
            duration: const Duration(seconds: 2),
          ),
        );
      await navigateToAuthDestination(
        context,
        destination: AuthDestination.momDashboard,
        role: AuthPortalRole.mom,
        controller: _controller,
        clearStack: true,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _validationError = strings.isTamil
            ? 'மீண்டும் முயற்சிக்கவும்.'
            : 'We couldn’t finish setup. Your entries are still here. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _isCompleting = false);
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
          final dateTypeLabel =
              widget.step1Data.dateOption == PregnancyDateOption.lmp
                  ? strings.lmpCardTitle
                  : strings.eddCardTitle;
          final notes = widget.step2Data.additionalNotes.trim();
          final photo = widget.step3Data.photo;

          return AuthGlassCard(
            palette: palette,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  strings.pregnancyStep4Label,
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
                    value: 1.0,
                    minHeight: 6,
                    backgroundColor: palette.badgeFill,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      palette.accentColor,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  strings.pregnancyStep4Title,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  strings.pregnancyStep4Subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: palette.subtitleColor,
                  ),
                ),
                const SizedBox(height: 20),

                // Section F – Profile Photo
                _SummaryCard(
                  palette: palette,
                  title: strings.summaryPhotoSection,
                  editLabel: strings.editButton,
                  onEdit: () => _editStep(PregnancySetupEditTarget.step3),
                  child: Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.badgeFill,
                          border: Border.all(
                            color: palette.accentColor.withValues(alpha: 0.4),
                          ),
                        ),
                        child: photo != null
                            ? ClipOval(
                                child: Image.memory(
                                  photo.bytes,
                                  width: 56,
                                  height: 56,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : Icon(
                                Icons.person_rounded,
                                size: 28,
                                color: palette.accentColor,
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          photo != null
                              ? photo.fileName
                              : strings.defaultAvatarLabel,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: palette.titleColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Section A – Pregnancy Date
                _SummaryCard(
                  palette: palette,
                  title: strings.summaryDateSection,
                  editLabel: strings.editButton,
                  onEdit: () => _editStep(PregnancySetupEditTarget.step1),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dateTypeLabel,
                        style: TextStyle(fontSize: 12.5, color: palette.subtitleColor),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _formatDate(widget.step1Data.selectedDate),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: palette.titleColor),
                      ),
                      if (widget.step1Data.dateOption == PregnancyDateOption.lmp) ...[
                        const SizedBox(height: 8),
                        Text(
                          '${strings.dueDateLabel}: ${_formatDate(widget.step1Data.dueDateOverride ?? PregnancyCalculations.shift(widget.step1Data.selectedDate, 280))}',
                          style: TextStyle(fontSize: 13, color: palette.titleColor),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Section B – Pregnancy Type
                _SummaryCard(
                  palette: palette,
                  title: strings.summaryTypeSection,
                  editLabel: strings.editButton,
                  onEdit: () => _editStep(PregnancySetupEditTarget.step1),
                  child: Text(
                    _expectingLabel(widget.step1Data.expectingType, strings),
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: palette.titleColor,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Section C – Pregnancy Confirmation
                _SummaryCard(
                  palette: palette,
                  title: strings.summaryConfirmationSection,
                  editLabel: strings.editButton,
                  onEdit: () => _editStep(PregnancySetupEditTarget.step2),
                  child: Text(
                    _confirmationLabel(widget.step2Data.confirmation, strings),
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: palette.titleColor,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Section D – Pregnancy History
                _SummaryCard(
                  palette: palette,
                  title: strings.summaryHistorySection,
                  editLabel: strings.editButton,
                  onEdit: () => _editStep(PregnancySetupEditTarget.step2),
                  child: Text(
                    '${strings.firstPregnancyQuestion}: ${_firstPregnancyLabel(widget.step2Data.firstPregnancy, strings)}',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: palette.titleColor,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Section E – Additional Information
                _SummaryCard(
                  palette: palette,
                  title: strings.summaryAdditionalSection,
                  editLabel: strings.editButton,
                  onEdit: () => _editStep(PregnancySetupEditTarget.step2),
                  child: Text(
                    notes.isEmpty ? strings.noNotesProvided : notes,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: notes.isEmpty
                          ? palette.subtitleColor
                          : palette.titleColor,
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                Text(
                  'Doctor Visit Schedule',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _doctorVisitFrequency,
                  decoration: const InputDecoration(
                    labelText: 'How often do you visit your doctor?',
                  ),
                  items: const [
                    DropdownMenuItem(value: 'none', child: Text('No fixed schedule')),
                    DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
                    DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _doctorVisitFrequency = value;
                        if (value != 'none') _doctorVisitStartDate = DateTime.now();
                      });
                    }
                  },
                ),
                if (_doctorVisitFrequency != 'none') ...[
                  const SizedBox(height: 8),
                  Text(
                    _doctorVisitFrequency == 'weekly'
                        ? 'Starts today and resets every 7 days.'
                        : 'Starts today and resets every month.',
                    style: TextStyle(fontSize: 13, color: palette.subtitleColor),
                  ),
                ],
                const SizedBox(height: 18),

                // Final Confirmation Checkbox
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Checkbox(
                        value: _isConfirmed,
                        activeColor: palette.accentColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                        onChanged: (v) {
                          setState(() {
                            _isConfirmed = v ?? false;
                            if (_isConfirmed) _validationError = null;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _isConfirmed = !_isConfirmed;
                            if (_isConfirmed) _validationError = null;
                          });
                        },
                        child: Text(
                          strings.finalConfirmCheckbox,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: palette.titleColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_validationError != null) ...[
                  const SizedBox(height: 12),
                  AuthFeedbackBanner(
                    palette: palette,
                    message: _validationError!,
                  ),
                ],
                const SizedBox(height: 20),

                AuthPrimaryButton(
                  palette: palette,
                  label: strings.completeSetupButton,
                  isLoading: _isCompleting,
                  onPressed: () => _completeSetup(strings),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.palette,
    required this.title,
    required this.editLabel,
    required this.onEdit,
    required this.child,
  });

  final AuthPortalPalette palette;
  final String title;
  final String editLabel;
  final VoidCallback onEdit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.inputFill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: palette.accentColor,
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onEdit,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.edit_outlined,
                        size: 14,
                        color: palette.accentColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        editLabel,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: palette.accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
