import 'package:material_ui/material_ui.dart';

import '../../core/widgets/ios_cupertino_date_picker.dart';
import '../mom/profile/mom_profile_models.dart';
import '../mom/profile/mom_profile_repository.dart';
import 'auth_controller.dart';
import 'auth_glass_widgets.dart';
import 'auth_models.dart';
import 'auth_navigation.dart';
import 'auth_strings.dart';
import 'auth_validators.dart';

class InitialProfileSetupScreen extends StatefulWidget {
  const InitialProfileSetupScreen({
    super.key,
    required this.role,
    this.controller,
    this.profileRepository,
  });

  final AuthPortalRole role;
  final AuthController? controller;
  final RemoteMomProfileRepository? profileRepository;

  @override
  State<InitialProfileSetupScreen> createState() =>
      _InitialProfileSetupScreenState();
}

class _InitialProfileSetupScreenState extends State<InitialProfileSetupScreen> {
  static const List<String> _timezones = [
    'Asia/Kolkata',
    'Asia/Colombo',
    'Asia/Singapore',
    'UTC',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;

  DateTime? _dateOfBirth;
  bool _notificationsEnabled = true;
  String _timezone = 'Asia/Kolkata';
  bool _isSaving = false;
  bool _isLoadingDraft = true;
  String? _errorMessage;
  String? _dobError;

  AuthController get _controller => widget.controller ?? AuthController.instance;
  late final RemoteMomProfileRepository _profileRepo;

  @override
  void initState() {
    super.initState();
    _profileRepo = widget.profileRepository ?? RemoteMomProfileRepository();
    _nameController = TextEditingController(
      text: _controller.currentUser?.displayName ?? '',
    );
    _phoneController = TextEditingController();
    _addressController = TextEditingController();

    _nameController.addListener(_persistDraft);
    _phoneController.addListener(_persistDraft);
    _addressController.addListener(_persistDraft);

    _restoreDraft();
  }

  Future<void> _restoreDraft() async {
    try {
      final draft = await _profileRepo.loadSetupDraft();
      if (!mounted) return;
      if (draft != null) {
        setState(() {
          if ((draft.fullName ?? '').isNotEmpty) {
            _nameController.text = draft.fullName!;
          }
          if ((draft.phoneNumber ?? '').isNotEmpty) {
            _phoneController.text = draft.phoneNumber!;
          }
          if ((draft.address ?? '').isNotEmpty) {
            _addressController.text = draft.address!;
          }
          _dateOfBirth = draft.dateOfBirth;
          _notificationsEnabled = draft.notificationsEnabled;
          _timezone = _timezones.contains(draft.timezone)
              ? draft.timezone
              : 'Asia/Kolkata';
          _controller.setLanguage(
            draft.language == MomAppLanguage.tamil
                ? AuthLanguage.tamil
                : AuthLanguage.english,
          );
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingDraft = false);
      }
    }
  }

  void _persistDraft() {
    if (_isLoadingDraft) return;
    _profileRepo.saveSetupDraft(
      MomProfileSetupDraft(
        fullName: _nameController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        dateOfBirth: _dateOfBirth,
        address: _addressController.text.trim(),
        language: _controller.language == AuthLanguage.tamil
            ? MomAppLanguage.tamil
            : MomAppLanguage.english,
        notificationsEnabled: _notificationsEnabled,
        timezone: _timezone,
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final initial = _dateOfBirth ?? DateTime(now.year - 26, now.month, now.day);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final picked = await showIosCupertinoDatePicker(
      context: context,
      initialDate: initial,
      minimumDate: DateTime(1950),
      maximumDate: DateTime(now.year - 13, now.month, now.day),
      surfaceColor: isDark ? const Color(0xFF1F1620) : Colors.white,
      accentColor: const Color(0xFFE2477D),
      textSecondaryColor: isDark ? const Color(0xFFD5A9BC) : const Color(0xFF8C5E73),
      borderColor: const Color(0xFFE2477D).withValues(alpha: 0.16),
    );
    if (picked != null && mounted) {
      setState(() {
        _dateOfBirth = picked;
        _dobError = null;
      });
      _persistDraft();
    }
  }

  String? _validatePhone(String? value, AuthStrings strings) {
    final trimmed = (value ?? '').trim();
    if (widget.role == AuthPortalRole.dad && trimmed.isEmpty) {
      return null;
    }
    if (trimmed.isEmpty) {
      return strings.phoneRequired;
    }
    final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.length < 7 || digitsOnly.length > 15) {
      return strings.phoneInvalid;
    }
    return null;
  }

  Future<void> _submit(AuthStrings strings) async {
    FocusScope.of(context).unfocus();
    final formValid = _formKey.currentState?.validate() ?? false;
    final dobValid =
        widget.role != AuthPortalRole.mom || _dateOfBirth != null;

    setState(() {
      _dobError = dobValid ? null : strings.dobRequired;
    });

    if (!formValid || !dobValid) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      if (widget.role == AuthPortalRole.mom) {
        final appLang = _controller.language == AuthLanguage.tamil
            ? MomAppLanguage.tamil
            : MomAppLanguage.english;
        await _profileRepo.completeInitialSetup(
          personalInfo: MomPersonalInfo(
            fullName: _nameController.text.trim(),
            email: _controller.currentUser?.email ?? '',
            phoneNumber: _phoneController.text.trim(),
            dateOfBirth: _dateOfBirth,
            address: _addressController.text.trim().isEmpty
                ? null
                : _addressController.text.trim(),
          ),
          preferences: MomAppPreferences(
            language: appLang,
            medicineReminders: _notificationsEnabled,
            weeklyBabyUpdates: _notificationsEnabled,
            timezone: _timezone,
          ),
        );
      }

      final destination = await _controller.completeProfileSetup(
        displayName: _nameController.text.trim(),
        role: widget.role,
        phoneNumber: _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
      );
      if (!mounted) return;
      await navigateToAuthDestination(
        context,
        destination: destination,
        role: widget.role,
        controller: _controller,
        clearStack: destination == AuthDestination.momDashboard ||
            destination == AuthDestination.dadDashboard,
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to save profile. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _initialsFromName(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'M';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AuthPortalPalette.resolve(isDark: isDark, role: widget.role);

    return AuthGlassScaffold(
      role: widget.role,
      controller: _controller,
      showBackButton: false,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final strings = AuthStrings.fromLanguage(_controller.language);
          final isMom = widget.role == AuthPortalRole.mom;
          final dobText = _dateOfBirth == null
              ? strings.dobPlaceholder
              : '${_dateOfBirth!.day.toString().padLeft(2, '0')}/'
                  '${_dateOfBirth!.month.toString().padLeft(2, '0')}/'
                  '${_dateOfBirth!.year}';

          return AuthGlassCard(
            palette: palette,
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isMom ? strings.setupStepOneMom : strings.setupStepOneDad,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: palette.accentColor,
                          ),
                        ),
                      ),
                      Text(
                        strings.requiredHint,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.subtitleColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: isMom ? 0.5 : 1.0,
                      minHeight: 6,
                      backgroundColor: palette.badgeFill,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        palette.accentColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.badgeFill,
                          border: Border.all(
                            color: palette.accentColor.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Center(
                          child: Text(
                            _initialsFromName(_nameController.text),
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: palette.accentColor,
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
                              strings.profileSetupTitle,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.5,
                                color: palette.titleColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              strings.profileSetupSubtitle,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.35,
                                color: palette.subtitleColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 16),
                    AuthFeedbackBanner(
                      palette: palette,
                      message: _errorMessage!,
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    strings.personalInfoSection,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: palette.accentColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AuthGlassTextField(
                    palette: palette,
                    controller: _nameController,
                    label: '${strings.fullNameLabel} *',
                    hint: strings.fullNameHint,
                    icon: Icons.person_outline_rounded,
                    textInputAction: TextInputAction.next,
                    validator: (v) => AuthValidators.validateFullName(v, strings),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    strings.dobLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: palette.titleColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: _pickDateOfBirth,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: palette.inputFill,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _dobError != null
                              ? palette.errorColor
                              : palette.glassBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.cake_outlined,
                            size: 20,
                            color: palette.subtitleColor,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              dobText,
                              style: TextStyle(
                                fontSize: 15,
                                color: _dateOfBirth == null
                                    ? palette.subtitleColor
                                        .withValues(alpha: 0.75)
                                    : palette.titleColor,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 18,
                            color: palette.accentColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_dobError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _dobError!,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.errorColor,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  AuthGlassTextField(
                    palette: palette,
                    controller: _phoneController,
                    label: strings.phoneLabel,
                    hint: strings.phoneHint,
                    icon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    validator: (v) => _validatePhone(v, strings),
                  ),
                  const SizedBox(height: 14),
                  AuthGlassTextField(
                    palette: palette,
                    controller: _addressController,
                    label: strings.addressLabel,
                    hint: strings.addressHint,
                    icon: Icons.location_on_outlined,
                    textInputAction: TextInputAction.done,
                  ),
                  const SizedBox(height: 22),
                  Text(
                    strings.basicPreferencesSection,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: palette.accentColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings.notificationsPrefLabel,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: palette.titleColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Switch.adaptive(
                        activeTrackColor: palette.accentColor,
                        value: _notificationsEnabled,
                        onChanged: (v) {
                          setState(() => _notificationsEnabled = v);
                          _persistDraft();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    strings.timezoneLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: palette.titleColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: _timezone,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: palette.inputFill,
                      prefixIcon: Icon(
                        Icons.public_rounded,
                        size: 20,
                        color: palette.subtitleColor,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: palette.glassBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: palette.glassBorder),
                      ),
                    ),
                    dropdownColor: palette.backgroundGradient.first,
                    style: TextStyle(color: palette.titleColor, fontSize: 14.5),
                    items: _timezones
                        .map(
                          (tz) => DropdownMenuItem<String>(
                            value: tz,
                            child: Text(tz),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _timezone = value);
                        _persistDraft();
                      }
                    },
                  ),
                  const SizedBox(height: 22),
                  AuthPrimaryButton(
                    palette: palette,
                    label: strings.saveAndContinue,
                    isLoading: _isSaving,
                    onPressed: () => _submit(strings),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
