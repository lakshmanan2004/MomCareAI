import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_controller.dart';
import 'auth_glass_widgets.dart';
import 'auth_models.dart';
import 'auth_strings.dart';
import 'pregnancy_setup_step2_screen.dart';
import 'pregnancy_setup_step4_screen.dart';

class SelectedProfilePhoto {
  const SelectedProfilePhoto({
    required this.bytes,
    required this.fileName,
  });

  final Uint8List bytes;
  final String fileName;
}

class PregnancyStep3Draft {
  const PregnancyStep3Draft({this.photo});

  final SelectedProfilePhoto? photo;
}

class PregnancySetupStep3Result {
  const PregnancySetupStep3Result({
    required this.draft,
    this.editTarget,
  });

  final PregnancyStep3Draft draft;
  final PregnancySetupEditTarget? editTarget;
}

class PhotoPickException implements Exception {
  const PhotoPickException(this.code);

  final String code;
}

/// Device image picker abstraction for Step 3 profile photo selection.
abstract class ProfilePhotoPicker {
  Future<SelectedProfilePhoto?> pickFromGallery();
}

class DeviceProfilePhotoPicker implements ProfilePhotoPicker {
  DeviceProfilePhotoPicker({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  static const Set<String> _allowedExtensions = {'jpg', 'jpeg', 'png'};

  @override
  Future<SelectedProfilePhoto?> pickFromGallery() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null) return null;

      final name = picked.name.trim();
      final dotIndex = name.lastIndexOf('.');
      if (dotIndex != -1 && dotIndex < name.length - 1) {
        final ext = name.substring(dotIndex + 1).toLowerCase();
        if (!_allowedExtensions.contains(ext)) {
          throw const PhotoPickException('INVALID_FORMAT');
        }
      }

      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        throw const PhotoPickException('INVALID_IMAGE');
      }

      return SelectedProfilePhoto(
        bytes: bytes,
        fileName: name.isEmpty ? 'profile_photo.jpg' : name,
      );
    } on PhotoPickException {
      rethrow;
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('denied') || code.contains('permission')) {
        throw const PhotoPickException('PERMISSION_DENIED');
      }
      throw const PhotoPickException('PICK_FAILED');
    } catch (_) {
      throw const PhotoPickException('PICK_FAILED');
    }
  }
}

/// Step 3 of Pregnancy Information Setup: Profile Photo (UI-only, local state).
class PregnancySetupStep3Screen extends StatefulWidget {
  const PregnancySetupStep3Screen({
    super.key,
    this.controller,
    this.photoPicker,
    this.step1Data,
    this.step2Data,
    this.initialDraft,
  });

  final AuthController? controller;
  final ProfilePhotoPicker? photoPicker;
  final PregnancyStep1Summary? step1Data;
  final PregnancyStep2Draft? step2Data;
  final PregnancyStep3Draft? initialDraft;

  @override
  State<PregnancySetupStep3Screen> createState() =>
      _PregnancySetupStep3ScreenState();
}

class _PregnancySetupStep3ScreenState extends State<PregnancySetupStep3Screen> {
  SelectedProfilePhoto? _selectedPhoto;
  bool _isPicking = false;
  String? _errorMessage;
  String? _step4NoticeMessage;

  AuthController get _controller => widget.controller ?? AuthController.instance;
  late final ProfilePhotoPicker _photoPicker;

  @override
  void initState() {
    super.initState();
    _photoPicker = widget.photoPicker ?? DeviceProfilePhotoPicker();
    _selectedPhoto = widget.initialDraft?.photo;
  }

  Future<void> _pickPhoto(AuthStrings strings) async {
    if (_isPicking) return;
    setState(() {
      _isPicking = true;
      _errorMessage = null;
      _step4NoticeMessage = null;
    });

    try {
      final photo = await _photoPicker.pickFromGallery();
      if (!mounted) return;
      if (photo != null) {
        setState(() {
          _selectedPhoto = photo;
        });
      }
    } on PhotoPickException catch (e) {
      if (!mounted) return;
      final message = switch (e.code) {
        'INVALID_FORMAT' => strings.invalidPhotoFormatError,
        'PERMISSION_DENIED' => strings.photoPermissionError,
        _ => strings.photoPickFailedError,
      };
      setState(() => _errorMessage = message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = strings.photoPickFailedError);
    } finally {
      if (mounted) {
        setState(() => _isPicking = false);
      }
    }
  }

  void _removePhoto() {
    setState(() {
      _selectedPhoto = null;
      _errorMessage = null;
      _step4NoticeMessage = null;
    });
  }

  void _handleBack() {
    Navigator.of(context).pop(
      PregnancySetupStep3Result(
        draft: PregnancyStep3Draft(photo: _selectedPhoto),
      ),
    );
  }

  Future<void> _handleContinue(AuthStrings strings) async {
    if (widget.step1Data != null && widget.step2Data != null) {
      final step3Draft = PregnancyStep3Draft(photo: _selectedPhoto);
      final editTarget = await Navigator.of(context).push<PregnancySetupEditTarget>(
        MaterialPageRoute<PregnancySetupEditTarget>(
          builder: (_) => PregnancySetupStep4Screen(
            controller: _controller,
            step1Data: widget.step1Data!,
            step2Data: widget.step2Data!,
            step3Data: step3Draft,
          ),
        ),
      );
      if (editTarget != null &&
          editTarget != PregnancySetupEditTarget.step3 &&
          mounted) {
        Navigator.of(context).pop(
          PregnancySetupStep3Result(
            draft: step3Draft,
            editTarget: editTarget,
          ),
        );
      }
      return;
    }

    setState(() {
      _errorMessage = null;
      _step4NoticeMessage = strings.step3TempSavedMessage;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(strings.step3TempSavedMessage),
          duration: const Duration(seconds: 3),
        ),
      );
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
          final hasPhoto = _selectedPhoto != null;

          return AuthGlassCard(
            palette: palette,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Progress Header
                Text(
                  strings.pregnancyStep3Label,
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
                  strings.pregnancyStep3Title,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: palette.titleColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  strings.pregnancyStep3Subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: palette.subtitleColor,
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 16),
                  AuthFeedbackBanner(
                    palette: palette,
                    message: _errorMessage!,
                  ),
                ],
                if (_step4NoticeMessage != null) ...[
                  const SizedBox(height: 16),
                  AuthFeedbackBanner(
                    palette: palette,
                    message: _step4NoticeMessage!,
                    isSuccess: true,
                  ),
                ],
                const SizedBox(height: 26),

                // Circular Profile Photo Preview / Placeholder
                Center(
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _isPicking ? null : () => _pickPhoto(strings),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: 156,
                          height: 156,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: palette.badgeFill,
                            border: Border.all(
                              color: hasPhoto
                                  ? palette.accentColor
                                  : palette.glassBorder,
                              width: hasPhoto ? 2.5 : 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: palette.accentColor.withValues(
                                  alpha: hasPhoto ? 0.22 : 0.10,
                                ),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            child: hasPhoto
                                ? ClipOval(
                                    key: ValueKey(_selectedPhoto!.fileName),
                                    child: Image.memory(
                                      _selectedPhoto!.bytes,
                                      width: 156,
                                      height: 156,
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                : Column(
                                    key: const ValueKey('placeholder'),
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.camera_alt_rounded,
                                        size: 38,
                                        color: palette.accentColor,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        strings.addPhotoLabel,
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
                      ),
                      const SizedBox(height: 12),
                      Text(
                        strings.photoOptionalHint,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.subtitleColor,
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (!hasPhoto)
                        SizedBox(
                          width: 200,
                          child: OutlinedButton.icon(
                            onPressed:
                                _isPicking ? null : () => _pickPhoto(strings),
                            icon: Icon(
                              Icons.photo_library_outlined,
                              size: 18,
                              color: palette.accentColor,
                            ),
                            label: Text(
                              strings.choosePhotoButton,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: palette.accentColor,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: palette.accentColor),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        )
                      else
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            OutlinedButton.icon(
                              onPressed:
                                  _isPicking ? null : () => _pickPhoto(strings),
                              icon: Icon(
                                Icons.swap_horiz_rounded,
                                size: 18,
                                color: palette.accentColor,
                              ),
                              label: Text(
                                strings.changePhotoButton,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: palette.accentColor,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: palette.accentColor),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _isPicking ? null : _removePhoto,
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: palette.errorColor,
                              ),
                              label: Text(
                                strings.removePhotoButton,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: palette.errorColor,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                  color:
                                      palette.errorColor.withValues(alpha: 0.6),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // Bottom Navigation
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
