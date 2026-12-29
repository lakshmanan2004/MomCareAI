import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_controller.dart';
import 'auth_models.dart';
import 'auth_strings.dart';

class AuthPortalPalette {
  const AuthPortalPalette({
    required this.isDark,
    required this.role,
    required this.backgroundGradient,
    required this.glassFill,
    required this.glassBorder,
    required this.inputFill,
    required this.titleColor,
    required this.subtitleColor,
    required this.accentColor,
    required this.accentSecondary,
    required this.badgeFill,
    required this.errorColor,
    required this.successColor,
  });

  final bool isDark;
  final AuthPortalRole role;
  final List<Color> backgroundGradient;
  final Color glassFill;
  final Color glassBorder;
  final Color inputFill;
  final Color titleColor;
  final Color subtitleColor;
  final Color accentColor;
  final Color accentSecondary;
  final Color badgeFill;
  final Color errorColor;
  final Color successColor;

  factory AuthPortalPalette.resolve({
    required bool isDark,
    required AuthPortalRole role,
  }) {
    final isMom = role == AuthPortalRole.mom;
    if (isDark) {
      return AuthPortalPalette(
        isDark: true,
        role: role,
        backgroundGradient: isMom
            ? const [Color(0xFF1A1016), Color(0xFF121218), Color(0xFF1D121A)]
            : const [Color(0xFF0E1622), Color(0xFF10141C), Color(0xFF121C2C)],
        glassFill: const Color(0xFF1E1F26).withValues(alpha: 0.72),
        glassBorder: Colors.white.withValues(alpha: 0.14),
        inputFill: Colors.white.withValues(alpha: 0.06),
        titleColor: const Color(0xFFF7F4F7),
        subtitleColor: const Color(0xFFBDB6C0),
        accentColor: isMom ? const Color(0xFFFF7AA8) : const Color(0xFF6BA6FF),
        accentSecondary:
            isMom ? const Color(0xFFFFA3C2) : const Color(0xFF9AC5FF),
        badgeFill: isMom
            ? const Color(0xFFFF7AA8).withValues(alpha: 0.16)
            : const Color(0xFF6BA6FF).withValues(alpha: 0.16),
        errorColor: const Color(0xFFFF6B7A),
        successColor: const Color(0xFF5CE0A0),
      );
    }

    return AuthPortalPalette(
      isDark: false,
      role: role,
      backgroundGradient: isMom
          ? const [Color(0xFFFFF3F7), Color(0xFFFDF8FB), Color(0xFFFFEBF2)]
          : const [Color(0xFFF2F7FF), Color(0xFFF9FBFF), Color(0xFFE7F1FF)],
      glassFill: Colors.white.withValues(alpha: 0.78),
      glassBorder: Colors.white.withValues(alpha: 0.85),
      inputFill: Colors.white.withValues(alpha: 0.70),
      titleColor: isMom ? const Color(0xFF311B27) : const Color(0xFF1A2D46),
      subtitleColor: isMom ? const Color(0xFF7B5E6D) : const Color(0xFF566E8C),
      accentColor: isMom ? const Color(0xFFD95D8A) : const Color(0xFF3E7BFA),
      accentSecondary:
          isMom ? const Color(0xFFEC84AA) : const Color(0xFF689DFC),
      badgeFill: isMom
          ? const Color(0xFFD95D8A).withValues(alpha: 0.12)
          : const Color(0xFF3E7BFA).withValues(alpha: 0.12),
      errorColor: const Color(0xFFC9344B),
      successColor: const Color(0xFF1B8A5A),
    );
  }
}

class AuthGlassScaffold extends StatelessWidget {
  const AuthGlassScaffold({
    super.key,
    required this.role,
    required this.controller,
    required this.child,
    this.showBackButton = true,
    this.onBackPressed,
    this.onRefresh,
  });

  final AuthPortalRole role;
  final AuthController controller;
  final Widget child;
  final bool showBackButton;
  final VoidCallback? onBackPressed;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AuthPortalPalette.resolve(isDark: isDark, role: role);

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final strings = AuthStrings.fromLanguage(controller.language);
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
            child: Stack(
              children: [
                Positioned(
                  top: -90,
                  right: -60,
                  child: Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.accentColor.withValues(alpha: 0.16),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -100,
                  left: -70,
                  child: Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.accentSecondary.withValues(alpha: 0.14),
                    ),
                  ),
                ),
                SafeArea(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            if (onBackPressed != null ||
                                (showBackButton && Navigator.of(context).canPop()))
                              _GlassIconButton(
                                palette: palette,
                                icon: Icons.arrow_back_ios_new_rounded,
                                onTap: onBackPressed ??
                                    () => Navigator.of(context).maybePop(),
                              )
                            else
                              const SizedBox(width: 40),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.badgeFill,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    strings.portalTag(role),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: palette.accentColor,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _LanguagePillToggle(
                              palette: palette,
                              language: controller.language,
                              onChanged: controller.setLanguage,
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final scrollView = SingleChildScrollView(
                              physics: onRefresh != null
                                  ? const AlwaysScrollableScrollPhysics()
                                  : null,
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight - 36,
                                ),
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 460,
                                    ),
                                    child: child,
                                  ),
                                ),
                              ),
                            );
                            if (onRefresh == null) {
                              return scrollView;
                            }
                            return RefreshIndicator(
                              color: palette.accentColor,
                              onRefresh: onRefresh!,
                              child: scrollView,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class AuthGlassCard extends StatelessWidget {
  const AuthGlassCard({
    super.key,
    required this.palette,
    required this.child,
    this.padding = const EdgeInsets.all(24),
  });

  final AuthPortalPalette palette;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: palette.glassFill,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: palette.glassBorder, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: palette.isDark ? 0.28 : 0.06,
                ),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class AuthGlassTextField extends StatefulWidget {
  const AuthGlassTextField({
    super.key,
    required this.palette,
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    this.onToggleObscure,
    this.onFieldSubmitted,
    this.inputFormatters,
    this.maxLength,
  });

  final AuthPortalPalette palette;
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final VoidCallback? onToggleObscure;
  final ValueChanged<String>? onFieldSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;

  @override
  State<AuthGlassTextField> createState() => _AuthGlassTextFieldState();
}

class _AuthGlassTextFieldState extends State<AuthGlassTextField> {
  final FocusNode _focusNode = FocusNode();
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (mounted) {
        setState(() => _isFocused = _focusNode.hasFocus);
      }
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: palette.titleColor,
          ),
        ),
        const SizedBox(height: 6),
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: _isFocused
                ? [
                    BoxShadow(
                      color: palette.accentColor.withValues(alpha: 0.16),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: TextFormField(
            focusNode: _focusNode,
            controller: widget.controller,
            validator: widget.validator,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            obscureText: widget.obscureText,
            onFieldSubmitted: widget.onFieldSubmitted,
            inputFormatters: widget.inputFormatters,
            maxLength: widget.maxLength,
            style: TextStyle(
              fontSize: 15,
              color: palette.titleColor,
            ),
            decoration: InputDecoration(
              counterText: widget.maxLength != null ? '' : null,
              hintText: widget.hint,
              hintStyle: TextStyle(
                color: palette.subtitleColor.withValues(alpha: 0.7),
              ),
              filled: true,
              fillColor: palette.inputFill,
              prefixIcon: Icon(
                widget.icon,
                size: 20,
                color: _isFocused ? palette.accentColor : palette.subtitleColor,
              ),
              suffixIcon: widget.onToggleObscure != null
                  ? IconButton(
                      onPressed: widget.onToggleObscure,
                      icon: Icon(
                        widget.obscureText
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                        color: palette.subtitleColor,
                      ),
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: palette.glassBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: palette.glassBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: palette.accentColor, width: 1.5),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: palette.errorColor),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: palette.errorColor, width: 1.5),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.palette,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  final AuthPortalPalette palette;
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: isLoading ? null : onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: palette.accentColor,
            foregroundColor: Colors.white,
            disabledBackgroundColor: palette.accentColor.withValues(alpha: 0.45),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ),
    );
  }
}

class AuthFeedbackBanner extends StatelessWidget {
  const AuthFeedbackBanner({
    super.key,
    required this.palette,
    required this.message,
    this.isSuccess = false,
  });

  final AuthPortalPalette palette;
  final String message;
  final bool isSuccess;

  @override
  Widget build(BuildContext context) {
    final tone = isSuccess ? palette.successColor : palette.errorColor;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tone.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isSuccess
                ? Icons.check_circle_outline_rounded
                : Icons.error_outline_rounded,
            size: 18,
            color: tone,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                color: tone,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.palette,
    required this.icon,
    required this.onTap,
  });

  final AuthPortalPalette palette;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.glassFill,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.glassBorder),
          ),
          child: Icon(icon, size: 18, color: palette.titleColor),
        ),
      ),
    );
  }
}

class _LanguagePillToggle extends StatelessWidget {
  const _LanguagePillToggle({
    required this.palette,
    required this.language,
    required this.onChanged,
  });

  final AuthPortalPalette palette;
  final AuthLanguage language;
  final ValueChanged<AuthLanguage> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.glassFill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.glassBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LangOption(
            label: 'EN',
            selected: language == AuthLanguage.english,
            palette: palette,
            onTap: () => onChanged(AuthLanguage.english),
          ),
          _LangOption(
            label: 'தமிழ்',
            selected: language == AuthLanguage.tamil,
            palette: palette,
            onTap: () => onChanged(AuthLanguage.tamil),
          ),
        ],
      ),
    );
  }
}

class _LangOption extends StatelessWidget {
  const _LangOption({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AuthPortalPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? palette.accentColor : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: palette.accentColor.withValues(alpha: 0.34),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : palette.subtitleColor,
          ),
        ),
      ),
    );
  }
}
