import '../../authentication/private_profile_photo.dart';
import '../../../core/data/family_context_store.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_locale_controller.dart';
import '../../../app/localization/app_localizations.dart';
import '../../../app/localization/language_selection_screen.dart';
import '../../../app/theme/portal_background_controller.dart';
import '../../../app/theme/theme_controller.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../../../core/utils/phone_dialer.dart';
import '../../../core/widgets/ios_cupertino_date_picker.dart';
import '../../../core/widgets/ios_segmented_control.dart';
import '../../authentication/auth_controller.dart';
import '../../authentication/auth_models.dart';
import '../../portal_selection/portal_selection_screen.dart';
import '../family/family_linking_models.dart';
import '../family/family_linking_screen.dart';
import '../family/family_sharing_screen.dart';
import '../family/family_sharing_store.dart';
import '../home/mom_dashboard_palette.dart';
import '../home/mom_glass_card.dart';
import '../privacy/privacy_dashboard_screen.dart';
import 'backend_mom_profile_repository.dart';
import 'mom_profile_models.dart';
import 'mom_profile_repository.dart';

/// Complete Mom Profile & Settings view for the Mom Portal's Profile tab.
///
/// Reuses the persistent AppBar and 5-tab Liquid Glass bottom navigation.
class MomProfileView extends StatefulWidget {
  const MomProfileView({
    super.key,
    this.repository,
  });

  final MomProfileRepository? repository;

  @override
  State<MomProfileView> createState() => _MomProfileViewState();
}

class _MomProfileViewState extends State<MomProfileView> {
  late final MomProfileRepository _repository;
  MomProfileLoadStatus _status = MomProfileLoadStatus.loading;
  MomProfileData? _data;
  String? _errorMessage;
  bool _isMutating = false;
  bool _isSigningOut = false;
  int _sharingVersion = 0;

  static const List<String> _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? BackendMomProfileRepository();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    // A profile request must never be started after logout has begun. This
    // also prevents a pending screen rebuild from making a second request
    // with the token that logout has already cleared.
    if (_isSigningOut) return;
    if (widget.repository == null && !AuthController.instance.isAuthenticated) {
      return;
    }
    setState(() {
      _status = MomProfileLoadStatus.loading;
      _errorMessage = null;
    });

    try {
      final loaded = await _repository.loadProfile();
      if (!mounted || _isSigningOut) return;
      setState(() {
        _data = loaded;
        _status = MomProfileLoadStatus.ready;
      });
    } on MomProfileEmptyException {
      if (!mounted || _isSigningOut) return;
      setState(() {
        _status = MomProfileLoadStatus.empty;
      });
    } on BackendApiException catch (e) {
      if (!mounted || _isSigningOut) return;
      setState(() {
        _errorMessage = e.message;
        _status = MomProfileLoadStatus.error;
      });
    } catch (_) {
      if (!mounted || _isSigningOut) return;
      setState(() {
        _errorMessage = 'Unable to load profile';
        _status = MomProfileLoadStatus.error;
      });
    }
  }

  String _formatDate(DateTime date) =>
      '${date.day} ${_months[date.month - 1]} ${date.year}';

  Future<void> _updateSharing(MomSharingPreferences updated) async {
    final version = ++_sharingVersion;
    final previous = _data;
    if (previous != null) {
      setState(() {
        _data = previous.copyWith(sharing: updated);
      });
    }
    try {
      final saved = await _repository.updateSharing(updated);
      if (!mounted || version != _sharingVersion) return;
      setState(() {
        _data = saved;
      });
    } catch (_) {
      if (!mounted || version != _sharingVersion) return;
      if (previous != null) {
        setState(() {
          _data = previous;
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).isTamil
                ? 'பகிர்வு மாற்றத்தைச் சேமிக்க முடியவில்லை.'
                : 'Unable to update sharing permission. Please try again.',
          ),
        ),
      );
    }
  }

  Future<void> _updatePreferences(MomAppPreferences updated) async {
    final previous = _data;
    final languageChanged =
        previous != null && previous.preferences.language != updated.language;
    if (previous != null) {
      setState(() {
        _data = previous.copyWith(preferences: updated);
      });
    }
    if (languageChanged) {
      AppLocaleController.setTamil(updated.language == MomAppLanguage.tamil);
      AuthController.instance.setLanguage(
        updated.language == MomAppLanguage.tamil
            ? AuthLanguage.tamil
            : AuthLanguage.english,
      );
    }
    try {
      final saved = await _repository.updatePreferences(updated);
      if (!mounted) return;
      if (_data?.preferences.language == saved.preferences.language) {
        setState(() {
          _data = saved;
        });
      }
    } catch (_) {
      // Keep the user's immediate UI selection visible even if sync fails.
    }
  }

  Future<void> _openViewProfileSheet(
    MomDashboardPalette palette,
    MomProfileData data,
  ) async {
    final info = data.personalInfo;
    final preg = data.pregnancyInfo;
    final isTamil = AppLocalizations.of(context).isTamil;
    String fmtDate(DateTime? d) => d == null
        ? (isTamil ? 'அமைக்கப்படவில்லை' : 'Not set')
        : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

    final rows = <(String, String)>[
      (isTamil ? 'பெயர்' : 'Full Name', info.fullName.isEmpty ? '-' : info.fullName),
      (isTamil ? 'மின்னஞ்சல்' : 'Email', info.email.isEmpty ? '-' : info.email),
      (
        isTamil ? 'தொலைபேசி' : 'Phone',
        info.phoneNumber.isEmpty ? (isTamil ? 'அமைக்கப்படவில்லை' : 'Not set') : info.phoneNumber,
      ),
      (isTamil ? 'பிறந்த தேதி' : 'Date of Birth', fmtDate(info.dateOfBirth)),
      if ((info.city ?? '').trim().isNotEmpty ||
          (info.state ?? '').trim().isNotEmpty ||
          (info.country ?? '').trim().isNotEmpty)
        (
          isTamil ? 'இருப்பிடம்' : 'Location',
          [info.city, info.state, info.country]
              .where((e) => (e ?? '').trim().isNotEmpty)
              .join(', '),
        ),
      if (preg.lmpDate != null)
        (isTamil ? 'கடைசி மாதவிடாய் (LMP)' : 'LMP Date', fmtDate(preg.lmpDate)),
      if (preg.dueDate != null)
        (isTamil ? 'பிரசவ தேதி (EDD)' : 'Estimated Due Date', fmtDate(preg.dueDate)),
      if (preg.currentWeek() != null)
        (
          isTamil ? 'கர்ப்ப வாரம்' : 'Current Week',
          isTamil ? 'வாரம் ${preg.currentWeek()}' : 'Week ${preg.currentWeek()}',
        ),
      if (preg.pregnancyType.trim().isNotEmpty)
        (isTamil ? 'கர்ப்ப வகை' : 'Pregnancy Type', preg.pregnancyType),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.78,
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          decoration: BoxDecoration(
            color: palette.scaffoldBackground,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.subtitleColor.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(Icons.badge_outlined, color: palette.accentColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isTamil ? 'சுயவிவரத்தைக் காண்க' : 'View Profile',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: palette.titleColor,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: Icon(Icons.close_rounded, color: palette.subtitleColor),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                MomGlassCard(
                  palette: palette,
                  borderRadius: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    children: [
                      for (var i = 0; i < rows.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rows[i].$1,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: palette.subtitleColor,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  rows[i].$2,
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: palette.titleColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (i != rows.length - 1)
                          Divider(
                            height: 1,
                            thickness: 0.6,
                            color: palette.trackColor,
                          ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _openEditProfileSheet(palette, data);
                  },
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(AppLocalizations.of(context).editProfileLabel),
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accentColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openEditProfileSheet(
    MomDashboardPalette palette,
    MomProfileData data,
  ) async {
    final updated = await showModalBottomSheet<MomPersonalInfo>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _EditPersonalInfoSheet(
        palette: palette,
        initialInfo: data.personalInfo,
      ),
    );

    if (updated != null && mounted) {
      try {
        final saved = await _repository.updatePersonalInfo(updated);
        if (!mounted) return;
        setState(() {
          _data = saved.copyWith(isSampleData: false);
          _status = MomProfileLoadStatus.ready;
        });
      } on BackendApiException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _openPregnancyInfoSheet(
    MomDashboardPalette palette,
    MomProfileData data,
  ) async {
    final updated = await showModalBottomSheet<MomPregnancyInfo>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _EditPregnancyInfoSheet(
        palette: palette,
        initialInfo: data.pregnancyInfo,
      ),
    );

    if (updated != null && mounted) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: palette.scaffoldBackground,
          title: Text(
            'Update pregnancy dates?',
            style: TextStyle(
              color: palette.titleColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            'Your saved LMP and estimated due date will be updated exactly as shown.',
            style: TextStyle(color: palette.subtitleColor),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Cancel',
                style: TextStyle(color: palette.subtitleColor),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                'Confirm',
                style: TextStyle(
                  color: palette.accentColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );

      if (confirmed == true && mounted) {
        try {
          final saved = await _repository.updatePregnancyInfo(updated);
          if (!mounted) return;
          setState(() {
            _data = saved.copyWith(isSampleData: false);
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pregnancy dates saved successfully.')),
          );
        } on BackendApiException catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Couldn\'t save pregnancy dates: ${e.message}')),
          );
        } catch (_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Couldn\'t save pregnancy dates. Please try again.')),
          );
        }
      }
    }
  }

  Future<void> _openFamilyLinking(MomProfileData data) async {
    final result = await Navigator.of(context).push<FamilyInvitationState>(
      MaterialPageRoute<FamilyInvitationState>(
        builder: (_) => FamilyLinkingScreen(
          momName: data.personalInfo.fullName,
          momEmail: data.personalInfo.email,
          initialInvitation: data.sharing.isPartnerLinked
              ? FamilyInvitationState(
                  partnerName: data.sharing.partnerName,
                  status: MockInvitationStatus.accepted,
                )
              : null,
        ),
      ),
    );
    if (result != null && mounted) {
      LocalFamilySharingStore.instance.setInvitation(result);
      await _updateSharing(
        data.sharing.copyWith(
          partnerName: result.partnerName ?? data.sharing.partnerName,
          isPartnerLinked: result.isConnected,
        ),
      );
    }
  }

  Future<void> _openAddEmergencyContactDialog(
    MomDashboardPalette palette,
  ) async {
    final created = await showDialog<MomEmergencyContact>(
      context: context,
      builder: (context) => _AddEmergencyContactDialog(palette: palette),
    );

    if (created != null && mounted) {
      final saved = await _repository.addEmergencyContact(created);
      if (!mounted) return;
      setState(() {
        _data = saved;
      });
    }
  }

  Future<void> _openEditEmergencyContactDialog(
    MomDashboardPalette palette,
    MomEmergencyContact contact,
  ) async {
    final updated = await showDialog<MomEmergencyContact>(
      context: context,
      builder: (context) => _AddEmergencyContactDialog(
        palette: palette,
        initialContact: contact,
      ),
    );

    if (updated != null && mounted) {
      final saved = await _repository.updateEmergencyContact(updated);
      if (!mounted) return;
      setState(() {
        _data = saved;
      });
    }
  }

  Future<void> _confirmDeleteEmergencyContact(
    MomDashboardPalette palette,
    MomEmergencyContact contact,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          'Delete contact?',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Remove ${contact.name} from your emergency contacts?',
          style: TextStyle(color: palette.subtitleColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Cancel',
              style: TextStyle(color: palette.subtitleColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(
                color: Color(0xFFD9385A),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final saved = await _repository.deleteEmergencyContact(contact.id);
      if (!mounted) return;
      setState(() {
        _data = saved;
      });
    }
  }

  Future<void> _handleSignOut(MomDashboardPalette palette) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          'Log out?',
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Are you sure you want to sign out of MomCare AI?',
          style: TextStyle(color: palette.subtitleColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Cancel',
              style: TextStyle(color: palette.subtitleColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Log out',
              style: TextStyle(
                color: palette.accentColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() {
      _isMutating = true;
      _isSigningOut = true;
    });
    await AuthController.instance.logout();
    // AuthController performs best-effort backend token revocation before the
    // profile repository clears its cached profile and family context.
    await _repository.signOut();
    if (!mounted) return;
    setState(() => _isMutating = false);

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (context) => const PortalSelectionScreen(),
      ),
      (route) => false,
    );
  }

  void _showInfoDialog(
    MomDashboardPalette palette,
    String title,
    String message,
  ) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: palette.scaffoldBackground,
        title: Text(
          title,
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          message,
          style: TextStyle(color: palette.subtitleColor, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'OK',
              style: TextStyle(
                color: palette.accentColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MomDashboardPalette.fromBrightness(isDark);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      AppLocalizations.of(context).myProfileTitle,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        color: palette.titleColor,
                      ),
                    ),
                  ),
                  if (_data?.isSampleData ?? false)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: palette.trackColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Sample Preview',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: palette.subtitleColor,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (_status == MomProfileLoadStatus.loading)
                _buildLoadingState(palette)
              else if (_status == MomProfileLoadStatus.error)
                _buildErrorState(palette)
              else if (_status == MomProfileLoadStatus.empty || _data == null)
                _buildEmptyState(palette)
              else
                _buildReadyContent(palette, isDark, _data!),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReadyContent(
    MomDashboardPalette palette,
    bool isDark,
    MomProfileData data,
  ) {
    final week = data.pregnancyInfo.currentWeek();
    final age = data.personalInfo.ageYears;
    final metaParts = <String>[
      if (age != null) '$age yrs',
      if (data.personalInfo.address != null &&
          data.personalInfo.address!.isNotEmpty)
        data.personalInfo.address!,
      data.pregnancyInfo.pregnancyType,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Profile Overview Card.
        MomGlassCard(
          palette: palette,
          borderRadius: 28,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 82,
                    height: 82,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.badgeFill,
                      border: Border.all(color: palette.glassBorder, width: 2),
                    ),
                    child: AuthController.instance.isAuthenticated
                        ? PrivateProfilePhoto(hasPhoto: FamilyContextStore.shared.userProfile?.hasProfilePhoto == true,
                            fallback: Icon(Icons.person_rounded, size: 44, color: palette.accentColor))
                        : Icon(
                      Icons.person_rounded,
                      size: 44,
                      color: palette.accentColor,
                    ),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Material(
                      color: palette.accentColor,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => _openEditProfileSheet(palette, data),
                        child: const SizedBox(
                          width: 28,
                          height: 28,
                          child: Icon(
                            Icons.edit_rounded,
                            size: 15,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                data.personalInfo.fullName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                metaParts.join(' · '),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: palette.subtitleColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${data.personalInfo.email} · ${data.personalInfo.phoneNumber}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: palette.subtitleColor,
                ),
              ),
              const SizedBox(height: 16),
              // Due Date + Week inner glass pill.
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _openPregnancyInfoSheet(palette, data),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: palette.trackColor,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: palette.badgeFill,
                        ),
                        child: Icon(
                          Icons.calendar_month_rounded,
                          size: 18,
                          color: palette.accentColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Due date',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: palette.subtitleColor,
                              ),
                            ),
                            Text(
                              data.pregnancyInfo.dueDate != null
                                  ? _formatDate(data.pregnancyInfo.dueDate!)
                                  : 'Tap to set due date',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: palette.titleColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (week != null)
                        Text(
                          'Week $week',
                          style: TextStyle(
                            fontSize: 13.5,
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
        ),
        const SizedBox(height: 20),
        // 2. Partner & Sharing Section.
        _buildSectionTitleRow(
          palette: palette,
          title: AppLocalizations.of(context).partnerSection,
          actionLabel: 'Manage',
          onAction: () => _openFamilyLinking(data),
        ),
        const SizedBox(height: 10),
        _buildPartnerCard(palette, isDark, data),
        const SizedBox(height: 20),
        // 3. Preferences Section.
        _buildSectionTitleRow(
          palette: palette,
          title: AppLocalizations.of(context).preferencesSection,
        ),
        const SizedBox(height: 10),
        _buildPreferencesCard(palette, isDark, data.preferences),
        const SizedBox(height: 20),
        _buildSectionTitleRow(
          palette: palette,
          title: 'Doctor Visit Schedule',
        ),
        const SizedBox(height: 10),
        _buildDoctorVisitScheduleCard(palette, data.preferences),
        const SizedBox(height: 20),
        // 4. Emergency Contacts Section.
        _buildSectionTitleRow(
          palette: palette,
          title: AppLocalizations.of(context).emergencyContactsSection,
          actionLabel: AppLocalizations.of(context).addLabel,
          onAction: () => _openAddEmergencyContactDialog(palette),
        ),
        const SizedBox(height: 10),
        _buildEmergencyContactsCard(palette, isDark, data.emergencyContacts),
        const SizedBox(height: 20),
        // 5. Account & Support Sections.
        _buildSectionTitleRow(
          palette: palette,
          title: AppLocalizations.of(context).accountSection,
        ),
        const SizedBox(height: 10),
        _buildAccountCard(palette, data),
        const SizedBox(height: 20),
        _buildSectionTitleRow(
          palette: palette,
          title: AppLocalizations.of(context).supportSection,
        ),
        const SizedBox(height: 10),
        _buildSupportCard(palette),
        const SizedBox(height: 20),
        // 6. Log out button.
        MomGlassCard(
          palette: palette,
          borderRadius: 22,
          padding: const EdgeInsets.symmetric(vertical: 15),
          onTap: _isMutating ? null : () => _handleSignOut(palette),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.logout_rounded,
                size: 19,
                color: Color(0xFFD64550),
              ),
              const SizedBox(width: 8),
              Text(
                AppLocalizations.of(context).logoutLabel,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFD64550),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'MomCare AI · v1.0.0',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: palette.subtitleColor,
          ),
        ),
      ],
    );
  }

  Widget _buildDoctorVisitScheduleCard(
    MomDashboardPalette palette,
    MomAppPreferences preferences,
  ) {
    final frequency = switch (preferences.doctorVisitFrequency) {
      DoctorVisitFrequency.weekly => 'Weekly',
      DoctorVisitFrequency.monthly => 'Monthly',
      DoctorVisitFrequency.none => 'No fixed schedule',
    };
    final start = preferences.doctorVisitStartDate;
    Future<void> saveFrequency(DoctorVisitFrequency value) async {
      if (_isMutating || value == preferences.doctorVisitFrequency) return;
      setState(() => _isMutating = true);
      try {
        await _updatePreferences(
          preferences.copyWith(
            doctorVisitFrequency: value,
            doctorVisitStartDate: value == DoctorVisitFrequency.none
                ? null
                : DateTime.now(),
          ),
        );
      } on BackendApiException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.message)),
          );
        }
      } finally {
        if (mounted) setState(() => _isMutating = false);
      }
    }

    return MomGlassCard(
      palette: palette,
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_repeat_rounded, color: palette.accentColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(frequency, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: palette.titleColor)),
                    const SizedBox(height: 4),
                    Text(
                      start == null
                          ? 'Choose Weekly or Monthly to reset the checklist automatically.'
                          : frequency == 'Weekly'
                          ? 'Resets every 7 days from the day you save this option.'
                          : 'Resets every month from the day you save this option.',
                      style: TextStyle(fontSize: 13, color: palette.subtitleColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Choose appointment frequency',
            style: TextStyle(fontSize: 13, color: palette.subtitleColor),
          ),
          const SizedBox(height: 8),
          IosSegmentedControl(
            options: const ['No schedule', 'Weekly', 'Monthly'],
            selectedIndex: switch (preferences.doctorVisitFrequency) {
              DoctorVisitFrequency.none => 0,
              DoctorVisitFrequency.weekly => 1,
              DoctorVisitFrequency.monthly => 2,
            },
            onChanged: (idx) {
              if (_isMutating) return;
              final next = switch (idx) {
                1 => DoctorVisitFrequency.weekly,
                2 => DoctorVisitFrequency.monthly,
                _ => DoctorVisitFrequency.none,
              };
              saveFrequency(next);
            },
            accentColor: palette.accentColor,
            subtitleColor: palette.subtitleColor,
            trackColor: palette.trackColor,
            height: 36,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitleRow({
    required MomDashboardPalette palette,
    required String title,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: palette.titleColor,
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              actionLabel,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: palette.accentColor,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPartnerCard(
    MomDashboardPalette palette,
    bool isDark,
    MomProfileData data,
  ) {
    final sharing = data.sharing;
    final l10n = AppLocalizations.of(context);
    final isAuthenticated = AuthController.instance.isAuthenticated;
    final liveLinked =
        isAuthenticated && FamilyContextStore.shared.family?.dadUid != null;
    final isLinked = liveLinked || sharing.isPartnerLinked;

    if (!isLinked) {
      const dadBlue = Color(0xFF5794D6);
      return MomGlassCard(
        palette: palette,
        borderRadius: 24,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dadBlue.withValues(alpha: 0.14),
                  ),
                  child: const Icon(
                    Icons.person_add_alt_1_rounded,
                    size: 21,
                    color: dadBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.invitePartnerButton,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: palette.titleColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.familyLinkingSubtitle,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: palette.subtitleColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton.icon(
                onPressed: () => _openFamilyLinking(data),
                icon: const Icon(Icons.favorite_outline_rounded, size: 18),
                label: Text(l10n.invitePartnerButton),
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accentColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => FamilySharingScreen(
                      momName: data.personalInfo.fullName,
                      momEmail: data.personalInfo.email,
                    ),
                  ),
                ),
                icon: Icon(
                  Icons.family_restroom_rounded,
                  size: 18,
                  color: palette.accentColor,
                ),
                label: Text(
                  AppLocalizations.of(context).familySharingTitle,
                  style: TextStyle(color: palette.accentColor),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final badgeBg = isDark
        ? const Color(0xFF1F9D63).withValues(alpha: 0.22)
        : const Color(0xFFE1F5EC);
    final badgeFg =
        isDark ? const Color(0xFF6EE7B7) : const Color(0xFF1C8F5B);

    final liveFamily = isAuthenticated ? FamilyContextStore.shared.family : null;
    final partnerDisplayName = (liveFamily?.partnerName?.isNotEmpty ?? false)
        ? liveFamily!.partnerName!
        : ((sharing.partnerName?.isNotEmpty ?? false)
              ? sharing.partnerName!
              : (l10n.isTamil ? 'துணை' : 'Partner'));
    final partnerDisplayPhone = (liveFamily?.partnerPhone?.isNotEmpty ?? false)
        ? liveFamily!.partnerPhone!
        : (sharing.partnerPhone ?? '');
    final partnerDisplayEmail = liveFamily?.partnerEmail ?? '';

    return MomGlassCard(
      palette: palette,
      borderRadius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF5794D6),
                ),
                child: Center(
                  child: Text(
                    partnerDisplayName[0].toUpperCase(),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      partnerDisplayName,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    Text(
                      isLinked
                          ? (partnerDisplayPhone.isNotEmpty
                                ? 'Connected · $partnerDisplayPhone'
                                : (l10n.isTamil
                                      ? 'இணைக்கப்பட்டது'
                                      : 'Connected'))
                          : (l10n.isTamil
                                ? 'இன்னும் இணைக்கப்படவில்லை'
                                : 'Not linked yet'),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.subtitleColor,
                      ),
                    ),
                    if (isLinked && partnerDisplayEmail.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        partnerDisplayEmail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.subtitleColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isLinked
                      ? (l10n.isTamil ? 'இணைக்கப்பட்டது' : 'Linked')
                      : 'Preview',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Share with partner',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: palette.subtitleColor,
            ),
          ),
          const SizedBox(height: 6),
          _SwitchSettingRow(
            palette: palette,
            icon: Icons.mood_rounded,
            label: 'Mood',
            value: sharing.shareMood,
            onChanged: (v) => _updateSharing(sharing.copyWith(shareMood: v)),
          ),
          _SwitchSettingRow(
            palette: palette,
            icon: Icons.touch_app_rounded,
            label: 'Kick counts',
            value: sharing.shareKickCounts,
            onChanged: (v) =>
                _updateSharing(sharing.copyWith(shareKickCounts: v)),
          ),
          _SwitchSettingRow(
            palette: palette,
            icon: Icons.calendar_month_rounded,
            label: 'Appointments',
            value: sharing.shareAppointments,
            onChanged: (v) =>
                _updateSharing(sharing.copyWith(shareAppointments: v)),
          ),
          _SwitchSettingRow(
            palette: palette,
            icon: Icons.description_outlined,
            label: 'Medical reports',
            value: sharing.shareMedicalReports,
            onChanged: (v) =>
                _updateSharing(sharing.copyWith(shareMedicalReports: v)),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FamilySharingScreen(
                    momName: data.personalInfo.fullName,
                    momEmail: data.personalInfo.email,
                  ),
                ),
              ),
              icon: Icon(
                Icons.family_restroom_rounded,
                size: 18,
                color: palette.accentColor,
              ),
              label: Text(AppLocalizations.of(context).familySharingTitle),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreferencesCard(
    MomDashboardPalette palette,
    bool isDark,
    MomAppPreferences prefs,
  ) {
    return MomGlassCard(
      palette: palette,
      borderRadius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          // Language EN / தமிழ்.
          Row(
            children: [
              Icon(Icons.translate_rounded,
                  size: 19, color: palette.subtitleColor),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const LanguageSelectionScreen(),
                      ),
                    );
                  },
                  child: Text(
                    AppLocalizations.of(context).languageLabel,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: palette.titleColor,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 136,
                child: IosSegmentedControl(
                  options: const ['EN', 'தமிழ்'],
                  selectedIndex:
                      prefs.language == MomAppLanguage.tamil ? 1 : 0,
                  accentColor: palette.accentColor,
                  subtitleColor: palette.subtitleColor,
                  trackColor: palette.trackColor,
                  onChanged: (idx) => _updatePreferences(
                    prefs.copyWith(
                      language: idx == 1
                          ? MomAppLanguage.tamil
                          : MomAppLanguage.english,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Appearance System / Light / Dark.
          ValueListenableBuilder<ThemeMode>(
            valueListenable: AppThemeController.themeMode,
            builder: (context, mode, _) {
              return Row(
                children: [
                  Icon(Icons.palette_outlined,
                      size: 19, color: palette.subtitleColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      AppLocalizations.of(context).appearanceLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: palette.titleColor,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 174,
                    child: IosSegmentedControl(
                      options: [
                        AppLocalizations.of(context).themeSystem,
                        AppLocalizations.of(context).themeLight,
                        AppLocalizations.of(context).themeDark,
                      ],
                      selectedIndex: switch (mode) {
                        ThemeMode.system => 0,
                        ThemeMode.light => 1,
                        ThemeMode.dark => 2,
                      },
                      accentColor: palette.accentColor,
                      subtitleColor: palette.subtitleColor,
                      trackColor: palette.trackColor,
                      onChanged: (idx) => AppThemeController.setThemeMode(
                        switch (idx) {
                          1 => ThemeMode.light,
                          2 => ThemeMode.dark,
                          _ => ThemeMode.system,
                        },
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          // Portal Background Theme (Default gradient / Illustrated wallpaper).
          ValueListenableBuilder<String>(
            valueListenable: PortalBackgroundController.momBg,
            builder: (context, bgMode, _) {
              final isTamil = AppLocalizations.of(context).isTamil;
              return Row(
                children: [
                  Icon(
                    Icons.wallpaper_rounded,
                    size: 19,
                    color: palette.subtitleColor,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isTamil ? 'பின்னணி' : 'Background',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: palette.titleColor,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 146,
                    child: IosSegmentedControl(
                      options: [
                        isTamil ? 'எதுவுமில்லை' : 'Default',
                        isTamil ? 'படம்' : 'Artwork',
                      ],
                      selectedIndex:
                          bgMode == PortalBackgroundController.artworkMode
                              ? 1
                              : 0,
                      accentColor: palette.accentColor,
                      subtitleColor: palette.subtitleColor,
                      trackColor: palette.trackColor,
                      onChanged: (idx) => PortalBackgroundController.setMomBg(
                        idx == 1
                            ? PortalBackgroundController.artworkMode
                            : PortalBackgroundController.defaultMode,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 6),
          _SwitchSettingRow(
            palette: palette,
            icon: Icons.medication_outlined,
            label: AppLocalizations.of(context).medicineRemindersLabel,
            value: prefs.medicineReminders,
            onChanged: (v) =>
                _updatePreferences(prefs.copyWith(medicineReminders: v)),
          ),
          _SwitchSettingRow(
            palette: palette,
            icon: Icons.notifications_none_rounded,
            label: AppLocalizations.of(context).weeklyBabyUpdatesLabel,
            value: prefs.weeklyBabyUpdates,
            onChanged: (v) =>
                _updatePreferences(prefs.copyWith(weeklyBabyUpdates: v)),
          ),
          _SwitchSettingRow(
            palette: palette,
            icon: Icons.nightlight_outlined,
            label: AppLocalizations.of(context).quietHoursLabel,
            value: prefs.quietHoursEnabled,
            onChanged: (v) =>
                _updatePreferences(prefs.copyWith(quietHoursEnabled: v)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmergencyContactsCard(
    MomDashboardPalette palette,
    bool isDark,
    List<MomEmergencyContact> contacts,
  ) {
    final callBg = isDark
        ? const Color(0xFF1F9D63).withValues(alpha: 0.22)
        : const Color(0xFFE1F5EC);
    final callFg = isDark ? const Color(0xFF6EE7B7) : const Color(0xFF1C8F5B);
    final family = FamilyContextStore.shared.family;
    final rawPartnerPhone = (family?.partnerPhone ?? '').trim();
    final partnerDigits = rawPartnerPhone.replaceAll(RegExp(r'\D'), '');
    final existingDigits = contacts
        .map((c) => c.phoneNumber.replaceAll(RegExp(r'\D'), ''))
        .where((d) => d.isNotEmpty)
        .toSet();
    final showPartner =
        rawPartnerPhone.isNotEmpty &&
        (partnerDigits.isEmpty || !existingDigits.contains(partnerDigits));
    final partnerName = (family?.partnerName?.trim().isNotEmpty ?? false)
        ? family!.partnerName!.trim()
        : (AppLocalizations.of(context).isTamil
              ? 'இணைக்கப்பட்ட துணை'
              : 'Partner');

    return MomGlassCard(
      palette: palette,
      borderRadius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: contacts.isEmpty && !showPartner
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'No emergency contacts added yet. Tap Add above to include a doctor or family member.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: palette.subtitleColor,
                ),
              ),
            )
          : Column(
              children: [
                if (showPartner) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: palette.badgeFill,
                          ),
                          child: Icon(
                            Icons.favorite_rounded,
                            size: 18,
                            color: palette.accentColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                partnerName,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                              Text(
                                '${AppLocalizations.of(context).isTamil ? 'துணை (இணைக்கப்பட்டது)' : 'Partner (Linked)'} · $rawPartnerPhone',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.subtitleColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: () => openPhoneDialer(
                            context,
                            rawPartnerPhone,
                            isTamil: AppLocalizations.of(context).isTamil,
                          ),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: callBg,
                            ),
                            child: Icon(
                              Icons.call_outlined,
                              size: 17,
                              color: callFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (contacts.isNotEmpty)
                    Divider(
                      height: 1,
                      thickness: 0.7,
                      color: palette.trackColor,
                    ),
                ],
                ...List.generate(contacts.length, (index) {
                final contact = contacts[index];
                final isLast = index == contacts.length - 1;

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: palette.badgeFill,
                            ),
                            child: Icon(
                              contact.isClinic
                                  ? Icons.local_hospital_rounded
                                  : Icons.phone_rounded,
                              size: 18,
                              color: palette.accentColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  contact.name,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.titleColor,
                                  ),
                                ),
                                Text(
                                  contact.phoneNumber.trim().isEmpty
                                      ? contact.role
                                      : '${contact.role} · ${contact.phoneNumber}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.subtitleColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit contact',
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: palette.subtitleColor,
                            ),
                            onPressed: () => _openEditEmergencyContactDialog(
                              palette,
                              contact,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Delete contact',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: Color(0xFFD9385A),
                            ),
                            onPressed: () => _confirmDeleteEmergencyContact(
                              palette,
                              contact,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Material(
                            color: callBg,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => openPhoneDialer(
                                context,
                                contact.phoneNumber,
                                isTamil: AppLocalizations.of(context).isTamil,
                              ),
                              child: SizedBox(
                                width: 34,
                                height: 34,
                                child: Icon(
                                  Icons.phone_outlined,
                                  size: 17,
                                  color: callFg,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isLast)
                      Divider(
                        height: 12,
                        thickness: 0.7,
                        color: palette.trackColor,
                      ),
                  ],
                );
              }),
              ],
            ),
    );
  }

  Widget _buildAccountCard(
    MomDashboardPalette palette,
    MomProfileData data,
  ) {
    return MomGlassCard(
      palette: palette,
      borderRadius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Column(
        children: [
          _ActionListRow(
            palette: palette,
            icon: Icons.badge_outlined,
            label: AppLocalizations.of(context).isTamil
                ? 'சுயவிவரத்தைக் காண்க'
                : 'View Profile',
            onTap: () => _openViewProfileSheet(palette, data),
          ),
          Divider(height: 1, thickness: 0.7, color: palette.trackColor),
          _ActionListRow(
            palette: palette,
            icon: Icons.person_outline_rounded,
            label: AppLocalizations.of(context).editProfileLabel,
            onTap: () => _openEditProfileSheet(palette, data),
          ),
          Divider(height: 1, thickness: 0.7, color: palette.trackColor),
          _ActionListRow(
            palette: palette,
            icon: Icons.calendar_today_rounded,
            label: AppLocalizations.of(context).pregnancyInfoLabel,
            onTap: () => _openPregnancyInfoSheet(palette, data),
          ),
          Divider(height: 1, thickness: 0.7, color: palette.trackColor),
          _ActionListRow(
            palette: palette,
            icon: Icons.privacy_tip_outlined,
            label: AppLocalizations.of(context).privacySecurityTitle,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PrivacyDashboardScreen(),
              ),
            ),
          ),
          Divider(height: 1, thickness: 0.7, color: palette.trackColor),
          _ActionListRow(
            palette: palette,
            icon: Icons.security_rounded,
            label: AppLocalizations.of(context).accountSecurityLabel,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SecuritySettingsScreen(),
              ),
            ),
          ),
          Divider(height: 1, thickness: 0.7, color: palette.trackColor),
          _ActionListRow(
            palette: palette,
            icon: Icons.delete_outline_rounded,
            label: AppLocalizations.of(context).deleteAccountLabel,
            isDestructive: true,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DeleteAccountScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSupportCard(MomDashboardPalette palette) {
    return MomGlassCard(
      palette: palette,
      borderRadius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Column(
        children: [
          _ActionListRow(
            palette: palette,
            icon: Icons.help_outline_rounded,
            label: AppLocalizations.of(context).helpSupportLabel,
            onTap: () => _showInfoDialog(
              palette,
              AppLocalizations.of(context).helpSupportLabel,
              'Need assistance? Contact MomCare AI support or consult your care provider.',
            ),
          ),
          Divider(height: 1, thickness: 0.7, color: palette.trackColor),
          _ActionListRow(
            palette: palette,
            icon: Icons.info_outline_rounded,
            label: AppLocalizations.of(context).aboutAppLabel,
            onTap: () => _showInfoDialog(
              palette,
              AppLocalizations.of(context).aboutAppLabel,
              'MomCare AI helps expectant mothers and partners stay informed and connected throughout pregnancy.',
            ),
          ),
          Divider(height: 1, thickness: 0.7, color: palette.trackColor),
          _ActionListRow(
            palette: palette,
            icon: Icons.privacy_tip_outlined,
            label: AppLocalizations.of(context).privacyPolicyLabel,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PrivacyInfoScreen(
                  topic: PrivacyInfoTopic.privacyPolicy,
                ),
              ),
            ),
          ),
          Divider(height: 1, thickness: 0.7, color: palette.trackColor),
          _ActionListRow(
            palette: palette,
            icon: Icons.article_outlined,
            label: AppLocalizations.of(context).termsConditionsLabel,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PrivacyInfoScreen(
                  topic: PrivacyInfoTopic.termsConditions,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState(MomDashboardPalette palette) {
    return MomGlassCard(
      palette: palette,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              minHeight: 6,
              backgroundColor: palette.trackColor,
              valueColor: AlwaysStoppedAnimation<Color>(palette.accentColor),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Loading profile...',
            style: TextStyle(fontSize: 14, color: palette.subtitleColor),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(MomDashboardPalette palette) {
    return MomGlassCard(
      palette: palette,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            'No profile data available yet.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: palette.subtitleColor),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => _openEditProfileSheet(
              palette,
              MomProfileData(
                isSampleData: false,
                personalInfo: const MomPersonalInfo(
                  fullName: '',
                  email: '',
                  phoneNumber: '',
                ),
                pregnancyInfo: const MomPregnancyInfo(),
                sharing: const MomSharingPreferences(),
                preferences: const MomAppPreferences(),
                emergencyContacts: const [],
              ),
            ),
            child: Text(
              'Complete Profile',
              style: TextStyle(
                color: palette.accentColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(MomDashboardPalette palette) {
    return MomGlassCard(
      palette: palette,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            _errorMessage ?? 'Unable to load profile',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: palette.titleColor,
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: _loadProfile,
            child: Text(
              'Try Again',
              style: TextStyle(color: palette.accentColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchSettingRow extends StatelessWidget {
  const _SwitchSettingRow({
    required this.palette,
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final MomDashboardPalette palette;
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 19, color: palette.subtitleColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: palette.titleColor,
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: palette.accentColor,
            activeThumbColor: Colors.white,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _ActionListRow extends StatelessWidget {
  const _ActionListRow({
    required this.palette,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  final MomDashboardPalette palette;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final fg = isDestructive ? const Color(0xFFD64550) : palette.titleColor;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: isDestructive
                  ? const Color(0xFFD64550)
                  : palette.subtitleColor,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: palette.subtitleColor,
            ),
          ],
        ),
      ),
    );
  }
}

class _EditPersonalInfoSheet extends StatefulWidget {
  const _EditPersonalInfoSheet({
    required this.palette,
    required this.initialInfo,
  });

  final MomDashboardPalette palette;
  final MomPersonalInfo initialInfo;

  @override
  State<_EditPersonalInfoSheet> createState() => _EditPersonalInfoSheetState();
}

class _EditPersonalInfoSheetState extends State<_EditPersonalInfoSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialInfo.fullName);
    _phoneController =
        TextEditingController(text: widget.initialInfo.phoneNumber);
    _addressController =
        TextEditingController(text: widget.initialInfo.address ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottomInset),
      child: MomGlassCard(
        palette: palette,
        borderRadius: 28,
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Edit Personal Info',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameController,
                style: TextStyle(color: palette.titleColor),
                decoration: const InputDecoration(labelText: 'Full name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name is required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                style: TextStyle(color: palette.titleColor),
                decoration: const InputDecoration(labelText: 'Phone number'),
                validator: (v) => (v == null || v.trim().length < 7)
                    ? 'Enter a valid phone number'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _addressController,
                style: TextStyle(color: palette.titleColor),
                decoration:
                    const InputDecoration(labelText: 'Address (optional)'),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.accentColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () {
                  if (_formKey.currentState?.validate() ?? false) {
                    Navigator.of(context).pop(
                      widget.initialInfo.copyWith(
                        fullName: _nameController.text.trim(),
                        phoneNumber: _phoneController.text.trim(),
                        address: _addressController.text.trim(),
                      ),
                    );
                  }
                },
                child: const Text('Save Changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditPregnancyInfoSheet extends StatefulWidget {
  const _EditPregnancyInfoSheet({
    required this.palette,
    required this.initialInfo,
  });

  final MomDashboardPalette palette;
  final MomPregnancyInfo initialInfo;

  @override
  State<_EditPregnancyInfoSheet> createState() =>
      _EditPregnancyInfoSheetState();
}

class _EditPregnancyInfoSheetState extends State<_EditPregnancyInfoSheet> {
  late DateTime? _lmp;
  late bool _override;
  late DateTime? _dueDate;

  @override
  void initState() {
    super.initState();
    _lmp = widget.initialInfo.lmpDate;
    _dueDate = widget.initialInfo.dueDate;
    _override = widget.initialInfo.isDoctorProvidedDueDate;
  }

  Future<DateTime?> _showIosDatePicker({
    required DateTime initialDate,
    required DateTime minimumDate,
    required DateTime maximumDate,
  }) async {
    final palette = widget.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return showIosCupertinoDatePicker(
      context: context,
      initialDate: initialDate,
      minimumDate: minimumDate,
      maximumDate: maximumDate,
      surfaceColor: isDark ? const Color(0xFF1F1620) : Colors.white,
      accentColor: palette.accentColor,
      textSecondaryColor: palette.subtitleColor,
      borderColor: palette.trackColor,
    );
  }

  Future<void> _pickLmp() async {
    final now = DateTime.now();
    final picked = await _showIosDatePicker(
      initialDate: _lmp ?? now.subtract(const Duration(days: 90)),
      minimumDate: DateTime(now.year - 2, 1, 1),
      maximumDate: now,
    );
    if (picked != null) {
      setState(() {
        _lmp = picked;
      });
    }
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await _showIosDatePicker(
      initialDate: _dueDate ?? now.add(const Duration(days: 140)),
      minimumDate: DateTime(now.year - 1, 1, 1),
      maximumDate: MomPregnancyInfo.dueDateFromLmp(now),
    );
    if (picked != null) {
      setState(() {
        _dueDate = picked;
        _override = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final preview = MomPregnancyInfo(lmpDate: _lmp, dueDate: _dueDate);
    final warning = _dateWarning();
    final dateCheck = _dateCheckResult();
    final valid = warning == null && _dueDate != null;
    final week = valid ? preview.currentWeek() : null;
    final trimester = valid ? preview.trimesterLabel() : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: MomGlassCard(
        palette: palette,
        borderRadius: 28,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pregnancy Information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: palette.titleColor,
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Last Menstrual Period (LMP)',
                style: TextStyle(color: palette.titleColor, fontSize: 14),
              ),
              subtitle: Text(
                _lmp != null
                    ? '${_lmp!.day}/${_lmp!.month}/${_lmp!.year}'
                    : 'Not set',
                style: TextStyle(color: palette.subtitleColor),
              ),
              trailing: TextButton(
                onPressed: _pickLmp,
                child: Text('Select', style: TextStyle(color: palette.accentColor)),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Estimated Due Date',
                style: TextStyle(color: palette.titleColor, fontSize: 14),
              ),
              subtitle: Text(
                _dueDate != null
                    ? '${_dueDate!.day}/${_dueDate!.month}/${_dueDate!.year}'
                    : 'Not set',
                style: TextStyle(color: palette.subtitleColor),
              ),
              trailing: TextButton(
                onPressed: _pickDueDate,
                child: Text('Select', style: TextStyle(color: palette.accentColor)),
              ),
            ),
            if (week != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Calculated: Week $week${trimester != null ? ' · $trimester' : ''}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.accentColor,
                  ),
                ),
              ),
            if (dateCheck != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  dateCheck,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.3,
                    color: palette.subtitleColor,
                  ),
                ),
              ),
            if (warning != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  warning,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: palette.accentColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: palette.accentColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: !valid ? null : () => Navigator.of(context).pop(
                widget.initialInfo.copyWith(lmpDate: _lmp, dueDate: _dueDate, isDoctorProvidedDueDate: _override),
              ),
              child: const Text('Update Pregnancy Dates'),
            ),
          ],
        ),
      ),
    );
  }

  String? _dateWarning() {
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    final lmp = _lmp == null
        ? null
        : DateTime(_lmp!.year, _lmp!.month, _lmp!.day);
    final due = _dueDate == null
        ? null
        : DateTime(_dueDate!.year, _dueDate!.month, _dueDate!.day);
    if (lmp == null && due == null) {
      return 'Choose an LMP or estimated due date to continue.';
    }
    if (lmp != null && lmp.isAfter(todayOnly)) {
      return 'The LMP cannot be in the future. Please choose the first day of your last period.';
    }
    if (due == null) return 'Choose an estimated due date to continue.';
    if (lmp != null && !due.isAfter(lmp)) {
      return 'The due date must be after the LMP. Please check both dates.';
    }
    if (due.isBefore(todayOnly)) {
      return 'This due date has passed. Confirm it with your maternity care team before saving.';
    }
    if (due.isAtSameMomentAs(todayOnly)) {
      return 'The estimated due date is today. Confirm the date with your maternity care team.';
    }
    if (lmp != null) {
      final days = due.difference(lmp).inDays;
      if (days >= 287) {
        return 'This estimate is beyond 41 weeks. Please confirm it with your maternity care team.';
      }
    }
    return null;
  }

  String? _dateCheckResult() {
    if (_lmp == null || _dueDate == null) return null;
    final lmp = DateTime(_lmp!.year, _lmp!.month, _lmp!.day);
    final due = DateTime(_dueDate!.year, _dueDate!.month, _dueDate!.day);
    final days = due.difference(lmp).inDays;
    if (days == 280) return 'Date check: valid 280-day LMP estimate.';
    final delta = days - 280;
    final direction = delta < 0 ? 'earlier' : 'later';
    return 'Date check: saved EDD is ${delta.abs()} days $direction than the LMP + 280-day estimate; both saved dates are shown as entered.';
  }

}

class _AddEmergencyContactDialog extends StatefulWidget {
  const _AddEmergencyContactDialog({
    required this.palette,
    this.initialContact,
  });

  final MomDashboardPalette palette;
  final MomEmergencyContact? initialContact;

  @override
  State<_AddEmergencyContactDialog> createState() =>
      _AddEmergencyContactDialogState();
}

class _AddEmergencyContactDialogState
    extends State<_AddEmergencyContactDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _roleController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _nameController =
        TextEditingController(text: widget.initialContact?.name ?? '');
    _roleController =
        TextEditingController(text: widget.initialContact?.role ?? '');
    _phoneController =
        TextEditingController(text: widget.initialContact?.phoneNumber ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _roleController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final isEditing = widget.initialContact != null;
    return AlertDialog(
      backgroundColor: palette.scaffoldBackground,
      title: Text(
        isEditing ? 'Edit emergency contact' : 'Add emergency contact',
        style: TextStyle(
          color: palette.titleColor,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              style: TextStyle(color: palette.titleColor),
              decoration: const InputDecoration(labelText: 'Contact name'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            TextFormField(
              controller: _roleController,
              style: TextStyle(color: palette.titleColor),
              decoration:
                  const InputDecoration(labelText: 'Relation / Role'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              style: TextStyle(color: palette.titleColor),
              decoration: const InputDecoration(labelText: 'Phone number'),
              validator: (v) =>
                  (v == null || v.trim().length < 7) ? 'Invalid phone' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel', style: TextStyle(color: palette.subtitleColor)),
        ),
        TextButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop(
                MomEmergencyContact(
                  id: widget.initialContact?.id ??
                      'ec_${DateTime.now().microsecondsSinceEpoch}',
                  name: _nameController.text.trim(),
                  role: _roleController.text.trim(),
                  phoneNumber: _phoneController.text.trim(),
                  isClinic: widget.initialContact?.isClinic ?? false,
                ),
              );
            }
          },
          child: Text(
            isEditing ? 'Save' : 'Add',
            style: TextStyle(
              color: palette.accentColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _IosWheelDatePicker extends StatefulWidget {
  const _IosWheelDatePicker({
    required this.palette,
    required this.initialDate,
    required this.minimumDate,
    required this.maximumDate,
    required this.onDateChanged,
  });

  final MomDashboardPalette palette;
  final DateTime initialDate;
  final DateTime minimumDate;
  final DateTime maximumDate;
  final ValueChanged<DateTime> onDateChanged;

  @override
  State<_IosWheelDatePicker> createState() => _IosWheelDatePickerState();
}

class _IosWheelDatePickerState extends State<_IosWheelDatePicker> {
  static const List<String> _shortMonths = [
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

  final ValueNotifier<int> _selectedYear = ValueNotifier<int>(2026);
  final ValueNotifier<int> _selectedMonth = ValueNotifier<int>(1);
  final ValueNotifier<int> _selectedDay = ValueNotifier<int>(1);

  late final FixedExtentScrollController _dayController;
  late final FixedExtentScrollController _monthController;
  late final FixedExtentScrollController _yearController;

  late final int _minYear;
  late final int _maxYear;

  @override
  void initState() {
    super.initState();
    _minYear = widget.minimumDate.year;
    _maxYear = widget.maximumDate.year;

    _selectedYear.value = widget.initialDate.year.clamp(_minYear, _maxYear);
    _selectedMonth.value = widget.initialDate.month;
    _selectedDay.value = widget.initialDate.day;

    _dayController =
        FixedExtentScrollController(initialItem: _selectedDay.value - 1);
    _monthController =
        FixedExtentScrollController(initialItem: _selectedMonth.value - 1);
    _yearController = FixedExtentScrollController(
      initialItem: _selectedYear.value - _minYear,
    );
  }

  @override
  void dispose() {
    _selectedYear.dispose();
    _selectedMonth.dispose();
    _selectedDay.dispose();
    _dayController.dispose();
    _monthController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  int _daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

  void _emitDate() {
    final maxDay = _daysInMonth(_selectedYear.value, _selectedMonth.value);
    final safeDay = _selectedDay.value.clamp(1, maxDay);
    var candidate =
        DateTime(_selectedYear.value, _selectedMonth.value, safeDay);
    if (candidate.isBefore(widget.minimumDate)) {
      candidate = widget.minimumDate;
    } else if (candidate.isAfter(widget.maximumDate)) {
      candidate = widget.maximumDate;
    }
    widget.onDateChanged(candidate);
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final yearsCount = (_maxYear - _minYear) + 1;

    return Stack(
      alignment: Alignment.center,
      children: [
        // iOS-style rounded selection highlight bar.
        Container(
          height: 38,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: palette.trackColor,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        Row(
          children: [
            // Month wheel (looping, isolated).
            Expanded(
              flex: 3,
              child: ListWheelScrollView.useDelegate(
                key: const ValueKey<String>('month_wheel'),
                controller: _monthController,
                itemExtent: 38,
                perspective: 0.003,
                diameterRatio: 1.4,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: (index) {
                  _selectedMonth.value = (index % 12) + 1;
                  _emitDate();
                },
                childDelegate: ListWheelChildLoopingListDelegate(
                  children: List.generate(12, (index) {
                    return ValueListenableBuilder<int>(
                      valueListenable: _selectedMonth,
                      builder: (context, selectedMonth, _) {
                        final isSelected = index + 1 == selectedMonth;
                        return Center(
                          child: Text(
                            _shortMonths[index],
                            style: TextStyle(
                              fontSize: isSelected ? 18 : 15,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: isSelected
                                  ? palette.titleColor
                                  : palette.subtitleColor,
                            ),
                          ),
                        );
                      },
                    );
                  }),
                ),
              ),
            ),
            // Day wheel (looping 1..31, isolated).
            Expanded(
              flex: 2,
              child: ListWheelScrollView.useDelegate(
                key: const ValueKey<String>('day_wheel'),
                controller: _dayController,
                itemExtent: 38,
                perspective: 0.003,
                diameterRatio: 1.4,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: (index) {
                  _selectedDay.value = (index % 31) + 1;
                  _emitDate();
                },
                childDelegate: ListWheelChildLoopingListDelegate(
                  children: List.generate(31, (index) {
                    return ValueListenableBuilder<int>(
                      valueListenable: _selectedDay,
                      builder: (context, selectedDay, _) {
                        final isSelected = index + 1 == selectedDay;
                        return Center(
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontSize: isSelected ? 18 : 15,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: isSelected
                                  ? palette.titleColor
                                  : palette.subtitleColor,
                            ),
                          ),
                        );
                      },
                    );
                  }),
                ),
              ),
            ),
            // Year wheel (isolated).
            Expanded(
              flex: 3,
              child: ListWheelScrollView.useDelegate(
                key: const ValueKey<String>('year_wheel'),
                controller: _yearController,
                itemExtent: 38,
                perspective: 0.003,
                diameterRatio: 1.4,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: (index) {
                  _selectedYear.value = _minYear + index;
                  _emitDate();
                },
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: yearsCount,
                  builder: (context, index) {
                    final year = _minYear + index;
                    return ValueListenableBuilder<int>(
                      valueListenable: _selectedYear,
                      builder: (context, selectedYear, _) {
                        final isSelected = year == selectedYear;
                        return Center(
                          child: Text(
                            '$year',
                            style: TextStyle(
                              fontSize: isSelected ? 18 : 15,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: isSelected
                                  ? palette.titleColor
                                  : palette.subtitleColor,
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
