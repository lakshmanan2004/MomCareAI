import '../../authentication/private_profile_photo.dart';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../core/data/backend_models.dart';
import '../../../core/data/family_context_store.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../../authentication/auth_controller.dart';
import '../../portal_selection/portal_selection_screen.dart';
import '../home/dad_dashboard_palette.dart';
import '../home/widgets/dad_glass_card.dart';
import 'dad_family_sharing_screen.dart';
import 'dad_photo_picker.dart';
import 'dad_profile_models.dart';
import 'dad_settings_screen.dart';

/// Complete Dad Profile dashboard for the Dad Portal's Profile tab (Phase 4).
class DadProfileView extends StatefulWidget {
  const DadProfileView({
    super.key,
    this.photoPicker = const AndroidGalleryPhotoPicker(),
    this.initialState,
    this.onStateChanged,
    this.familyContextStore,
  });

  final DadPhotoPicker photoPicker;
  final DadProfileState? initialState;
  final ValueChanged<DadProfileState>? onStateChanged;
  final FamilyContextStore? familyContextStore;

  @override
  State<DadProfileView> createState() => _DadProfileViewState();
}

class _DadProfileViewState extends State<DadProfileView> {
  late DadProfileState _state;

  bool get _useBackendStore =>
      widget.familyContextStore != null ||
      AuthController.instance.isAuthenticated;

  FamilyContextStore get _familyStore =>
      widget.familyContextStore ?? FamilyContextStore.shared;

  @override
  void initState() {
    super.initState();
    if (_useBackendStore) {
      _state = widget.initialState ?? DadProfileState.empty();
      _familyStore.addListener(_onFamilyStoreChanged);
      if (!_familyStore.hasLoaded && !_familyStore.isLoading) {
        _familyStore.loadAll();
      } else {
        _syncFromStore();
      }
    } else {
      _state = widget.initialState ?? DadProfileState.initialSample();
    }
  }

  @override
  void dispose() {
    if (_useBackendStore) {
      _familyStore.removeListener(_onFamilyStoreChanged);
    }
    super.dispose();
  }

  void _onFamilyStoreChanged() {
    if (!mounted || !_useBackendStore) return;
    _syncFromStore();
  }

  void _syncFromStore() {
    final user = _familyStore.userProfile;
    if (user == null) {
      setState(() => _state = DadProfileState.empty());
      return;
    }
    final mapped = DadProfileState.fromBackend(
      user: user,
      family: _familyStore.family,
      pregnancy: _familyStore.pregnancyProfile,
      sharing: _familyStore.sharingPermissions,
      isPregnancyShared: _familyStore.isPregnancySharedWithDad,
    );
    setState(() => _state = mapped);
    widget.onStateChanged?.call(mapped);
  }

  void _updateProfileState(DadProfileState next) {
    setState(() {
      _state = next;
    });
    widget.onStateChanged?.call(next);
  }

  Future<void> _pickPhoto() async {
    final path = await widget.photoPicker.pickImageFromGallery();
    if (!mounted || path == null || path.isEmpty) return;
    _updateProfileState(_state.copyWith(photoPath: path));
  }

  void _removePhoto() {
    _updateProfileState(_state.copyWith(clearPhoto: true));
  }

  void _openPhotoOptions(DadDashboardPalette palette) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: DadGlassCard(
            palette: palette,
            borderRadius: 26,
            padding: const EdgeInsets.all(16),
            child: Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: Icon(
                      Icons.photo_library_rounded,
                      color: palette.accentColor,
                    ),
                    title: Text(
                      _state.photoPath == null
                          ? 'Choose from Gallery'
                          : 'Change Photo',
                      style: TextStyle(
                        color: palette.titleColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _pickPhoto();
                    },
                  ),
                  if (_state.photoPath != null)
                    ListTile(
                      leading: const Icon(
                        Icons.delete_outline_rounded,
                        color: Color(0xFFD64550),
                      ),
                      title: const Text(
                        'Remove Photo',
                        style: TextStyle(
                          color: Color(0xFFD64550),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _removePhoto();
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openEditProfileSheet(DadDashboardPalette palette) async {
    final updated = await showModalBottomSheet<DadProfileState>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          _EditDadProfileSheet(palette: palette, initialState: _state),
    );
    if (updated != null && mounted) {
      if (_useBackendStore) {
        try {
          await _familyStore.updateUserProfile(
            UserProfileUpdateRequest(
              displayName: updated.displayName.trim(),
              phoneNumber: updated.phone.trim(),
              city: updated.city.trim(),
            ),
          );
          if (!mounted) return;
          _syncFromStore();
        } on BackendApiException catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.message)));
        }
      } else {
        _updateProfileState(updated);
      }
    }
  }

  void _openFamilySharing() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => DadFamilySharingScreen(
          initialState: _state,
          onStateChanged: (next) {
            if (mounted) {
              _updateProfileState(next);
            }
          },
        ),
      ),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => DadSettingsScreen(
          initialState: _state,
          onStateChanged: (next) {
            if (mounted) {
              _updateProfileState(next);
            }
          },
          onSignOut: _signOut,
        ),
      ),
    );
  }

  Future<void> _signOut() async {
    await AuthController.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const PortalSelectionScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = DadDashboardPalette.fromBrightness(isDark);
    final isTamil = AppLocalizations.of(context).isTamil;
    final completionPercent = (_state.completionProgress * 100).round();

    if (_useBackendStore && _familyStore.isLoading && !_familyStore.hasLoaded) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: CircularProgressIndicator(color: palette.accentColor),
        ),
      );
    }

    if (_useBackendStore && _familyStore.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: DadGlassCard(
            palette: palette,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _familyStore.errorMessage!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.titleColor, fontSize: 14.5),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => _familyStore.loadAll(forceRefresh: true),
                  child: Text(
                    'Try Again',
                    style: TextStyle(color: palette.accentColor),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Row.
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isTamil ? 'அப்பா சுயவிவரம்' : 'Dad Profile',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        color: palette.titleColor,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: isTamil ? 'அமைப்புகள்' : 'Settings',
                    onPressed: _openSettings,
                    icon: Icon(
                      Icons.settings_outlined,
                      color: palette.titleColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // 1. Profile Overview Card.
              DadGlassCard(
                palette: palette,
                borderRadius: 28,
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        GestureDetector(
                          onTap: AuthController.instance.isAuthenticated ? null : () => _openPhotoOptions(palette),
                          child: Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: palette.badgeFill,
                              border: Border.all(
                                color: palette.glassBorder,
                                width: 2,
                              ),
                            ),
                            child: ClipOval(
                              child: AuthController.instance.isAuthenticated
                                  ? PrivateProfilePhoto(hasPhoto: _familyStore.userProfile?.hasProfilePhoto == true,
                                      fallback: Icon(Icons.person_rounded, size: 42, color: palette.accentColor))
                                  : _state.photoPath != null
                                  ? Image.file(
                                      File(_state.photoPath!),
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => Icon(
                                        Icons.person_rounded,
                                        size: 42,
                                        color: palette.accentColor,
                                      ),
                                    )
                                  : Icon(
                                      Icons.person_rounded,
                                      size: 42,
                                      color: palette.accentColor,
                                    ),
                            ),
                          ),
                        ),
                        if (!AuthController.instance.isAuthenticated) Positioned(
                          right: -2,
                          bottom: -2,
                          child: Material(
                            color: palette.accentColor,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: AuthController.instance.isAuthenticated ? null : () => _openPhotoOptions(palette),
                              child: const SizedBox(
                                width: 28,
                                height: 28,
                                child: Icon(
                                  Icons.camera_alt_rounded,
                                  size: 14,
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
                      _state.displayName,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _state.email,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: palette.subtitleColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.accentColor,
                        side: BorderSide(
                          color: palette.accentColor.withValues(alpha: 0.45),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => _openEditProfileSheet(palette),
                      icon: const Icon(Icons.edit_rounded, size: 16),
                      label: Text(isTamil ? 'சுயவிவரத்தைத் திருத்து' : 'Edit Profile'),
                    ),
                    const SizedBox(height: 16),
                    // Profile Completion Indicator.
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isTamil ? 'சுயவிவர நிறைவு' : 'Profile Completion',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.subtitleColor,
                          ),
                        ),
                        Text(
                          '$completionPercent%',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: palette.accentColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _state.completionProgress,
                        minHeight: 6,
                        backgroundColor: palette.trackColor,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          palette.accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // 2. Personal Information Card.
              DadGlassCard(
                palette: palette,
                borderRadius: 24,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isTamil ? 'தனிப்பட்ட தகவல்' : 'Personal Information',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: palette.titleColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _InfoRow(
                      palette: palette,
                      icon: Icons.phone_outlined,
                      label: isTamil ? 'தொலைபேசி' : 'Phone',
                      value: _state.phone,
                    ),
                    const SizedBox(height: 8),
                    _InfoRow(
                      palette: palette,
                      icon: Icons.location_on_outlined,
                      label: isTamil ? 'நகரம்' : 'City',
                      value: _state.city,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // 3. Family Connection Status Card.
              DadGlassCard(
                palette: palette,
                borderRadius: 24,
                padding: const EdgeInsets.all(18),
                onTap: _openFamilySharing,
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.badgeFill,
                      ),
                      child: Icon(
                        Icons.people_alt_rounded,
                        size: 20,
                        color: palette.accentColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isTamil ? 'குடும்ப இணைப்பு' : 'Family Connection',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                          Text(
                            switch (_state.connectionStatus) {
                              DadConnectionStatus.connected =>
                                isTamil
                                    ? '${_state.partnerName} உடன் இணைக்கப்பட்டுள்ளது'
                                    : 'Connected with ${_state.partnerName}',
                              DadConnectionStatus.pending =>
                                isTamil
                                    ? 'அழைப்பு ஏற்புக்காகக் காத்திருக்கிறது'
                                    : 'Invitation pending acceptance',
                              DadConnectionStatus.empty =>
                                isTamil
                                    ? 'இன்னும் இணைக்கப்படவில்லை'
                                    : 'Not connected yet · Tap to invite',
                            },
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.subtitleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: palette.subtitleColor,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // 4. Pregnancy Journey Overview Card.
              DadGlassCard(
                palette: palette,
                borderRadius: 24,
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.badgeFill,
                      ),
                      child: Icon(
                        Icons.calendar_month_rounded,
                        size: 20,
                        color: palette.accentColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isTamil
                                ? 'கர்ப்பக் கால பயண சுருக்கம்'
                                : 'Pregnancy Journey Overview',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: palette.titleColor,
                            ),
                          ),
                          Text(
                            isTamil
                                ? 'வாரம் ${_state.pregnancyWeek} · ${_state.expectedDueDateLabel}'
                                : 'Week ${_state.pregnancyWeek} · ${_state.expectedDueDateLabel}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.subtitleColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // 5. Account Management & Settings Shortcuts.
              DadGlassCard(
                palette: palette,
                borderRadius: 24,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    _ProfileShortcutRow(
                      palette: palette,
                      icon: Icons.people_outline_rounded,
                      label: isTamil
                          ? 'குடும்பப் பகிர்வு & அனுமதிகள்'
                          : 'Family Sharing & Permissions',
                      onTap: _openFamilySharing,
                    ),
                    Divider(
                      height: 1,
                      thickness: 0.7,
                      color: palette.trackColor,
                    ),
                    _ProfileShortcutRow(
                      palette: palette,
                      icon: Icons.settings_outlined,
                      label: isTamil ? 'அமைப்புகள்' : 'Settings',
                      onTap: _openSettings,
                    ),
                    Divider(
                      height: 1,
                      thickness: 0.7,
                      color: palette.trackColor,
                    ),
                    _ProfileShortcutRow(
                      palette: palette,
                      icon: Icons.swap_horiz_rounded,
                      label: AppLocalizations.of(context).isTamil
                          ? 'போர்ட்டலை மாற்று'
                          : 'Switch Portal',
                      onTap: () async {
                        if (!_useBackendStore) {
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute<void>(
                              builder: (context) =>
                                  const PortalSelectionScreen(),
                            ),
                            (route) => false,
                          );
                          return;
                        }
                        final isTamil = AppLocalizations.of(context).isTamil;
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: palette.scaffoldBackground,
                            title: Text(
                              isTamil
                                  ? 'போர்ட்டலை மாற்றவா?'
                                  : 'Switch Portal?',
                              style: TextStyle(
                                color: palette.titleColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            content: Text(
                              isTamil
                                  ? 'வேறொரு போர்ட்டலுக்கு மாற உங்கள் தற்போதைய கணக்கிலிருந்து வெளியேற வேண்டும்.'
                                  : 'To switch portals, you will be signed out of your current Dad account.',
                              style: TextStyle(
                                color: palette.subtitleColor,
                                height: 1.4,
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: Text(
                                  isTamil ? 'ரத்து' : 'Cancel',
                                  style: TextStyle(
                                    color: palette.subtitleColor,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: Text(
                                  isTamil
                                      ? 'வெளியேறி மாற்று'
                                      : 'Sign out & Switch',
                                  style: TextStyle(
                                    color: palette.accentColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await _signOut();
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.palette,
    required this.icon,
    required this.label,
    required this.value,
  });

  final DadDashboardPalette palette;
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: palette.subtitleColor),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(fontSize: 13.5, color: palette.subtitleColor),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: palette.titleColor,
          ),
        ),
      ],
    );
  }
}

class _ProfileShortcutRow extends StatelessWidget {
  const _ProfileShortcutRow({
    required this.palette,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final DadDashboardPalette palette;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 19, color: palette.accentColor),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: palette.titleColor,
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

class _EditDadProfileSheet extends StatefulWidget {
  const _EditDadProfileSheet({
    required this.palette,
    required this.initialState,
  });

  final DadDashboardPalette palette;
  final DadProfileState initialState;

  @override
  State<_EditDadProfileSheet> createState() => _EditDadProfileSheetState();
}

class _EditDadProfileSheetState extends State<_EditDadProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _cityController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.initialState.displayName,
    );
    _emailController = TextEditingController(text: widget.initialState.email);
    _phoneController = TextEditingController(text: widget.initialState.phone);
    _cityController = TextEditingController(text: widget.initialState.city);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottomInset),
      child: DadGlassCard(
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
                'Edit Dad Profile',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: palette.titleColor,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                style: TextStyle(color: palette.titleColor),
                decoration: const InputDecoration(labelText: 'Display name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                style: TextStyle(color: palette.titleColor),
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                style: TextStyle(color: palette.titleColor),
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
              TextFormField(
                controller: _cityController,
                style: TextStyle(color: palette.titleColor),
                decoration: const InputDecoration(labelText: 'City'),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.accentColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  if (_formKey.currentState?.validate() ?? false) {
                    Navigator.of(context).pop(
                      widget.initialState.copyWith(
                        displayName: _nameController.text.trim(),
                        email: _emailController.text.trim(),
                        phone: _phoneController.text.trim(),
                        city: _cityController.text.trim(),
                      ),
                    );
                  }
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
