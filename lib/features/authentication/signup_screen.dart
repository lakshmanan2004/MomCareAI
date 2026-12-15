import 'package:material_ui/material_ui.dart';

import 'auth_controller.dart';
import 'auth_glass_widgets.dart';
import 'auth_models.dart';
import 'auth_navigation.dart';
import 'auth_strings.dart';
import 'auth_validators.dart';
import 'login_screen.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({
    super.key,
    required this.role,
    this.controller,
  });

  final AuthPortalRole role;
  final AuthController? controller;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _acceptedTerms = false;
  bool _isLoading = false;
  String? _errorMessage;

  AuthController get _controller => widget.controller ?? AuthController.instance;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthStrings strings) async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (!_acceptedTerms) {
      setState(() => _errorMessage = strings.termsRequiredError);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final destination = await _controller.signUp(
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        selectedRole: widget.role,
      );
      if (!mounted) return;
      await navigateToAuthDestination(
        context,
        destination: destination,
        role: widget.role,
        controller: _controller,
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to create your account. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showTermsDialog(AuthPortalPalette palette, AuthStrings strings) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: palette.backgroundGradient.first,
        title: Text(
          strings.termsAndPrivacy,
          style: TextStyle(
            color: palette.titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'MomCare AI protects your personal and pregnancy records with Firebase Authentication and strict role-based backend access controls. This app provides educational guidance and does not replace professional medical care.',
          style: TextStyle(color: palette.subtitleColor, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Close',
              style: TextStyle(color: palette.accentColor),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AuthPortalPalette.resolve(isDark: isDark, role: widget.role);

    return AuthGlassScaffold(
      role: widget.role,
      controller: _controller,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final strings = AuthStrings.fromLanguage(_controller.language);
          return AuthGlassCard(
            palette: palette,
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    strings.signUpTitle,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                      color: palette.titleColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.signUpSubtitle,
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
                  const SizedBox(height: 18),
                  AuthGlassTextField(
                    palette: palette,
                    controller: _nameController,
                    label: strings.fullNameLabel,
                    hint: strings.fullNameHint,
                    icon: Icons.person_outline_rounded,
                    textInputAction: TextInputAction.next,
                    validator: (v) => AuthValidators.validateFullName(v, strings),
                  ),
                  const SizedBox(height: 14),
                  AuthGlassTextField(
                    palette: palette,
                    controller: _emailController,
                    label: strings.emailLabel,
                    hint: strings.emailHint,
                    icon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    validator: (v) => AuthValidators.validateEmail(v, strings),
                  ),
                  const SizedBox(height: 14),
                  AuthGlassTextField(
                    palette: palette,
                    controller: _passwordController,
                    label: strings.passwordLabel,
                    hint: strings.passwordHint,
                    icon: Icons.lock_outline_rounded,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.next,
                    onToggleObscure: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    validator: (v) =>
                        AuthValidators.validateStrongPassword(v, strings),
                  ),
                  const SizedBox(height: 14),
                  AuthGlassTextField(
                    palette: palette,
                    controller: _confirmPasswordController,
                    label: strings.confirmPasswordLabel,
                    hint: strings.confirmPasswordHint,
                    icon: Icons.verified_user_outlined,
                    obscureText: _obscureConfirm,
                    textInputAction: TextInputAction.done,
                    onToggleObscure: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                    onFieldSubmitted: (_) => _submit(strings),
                    validator: (v) => AuthValidators.validateConfirmPassword(
                      v,
                      _passwordController.text,
                      strings,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: _acceptedTerms,
                          activeColor: palette.accentColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                          onChanged: (v) => setState(() {
                            _acceptedTerms = v ?? false;
                            if (_acceptedTerms &&
                                _errorMessage == strings.termsRequiredError) {
                              _errorMessage = null;
                            }
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              strings.acceptTermsPrefix,
                              style: TextStyle(
                                fontSize: 13,
                                color: palette.subtitleColor,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => _showTermsDialog(palette, strings),
                              child: Text(
                                strings.termsAndPrivacy,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: palette.accentColor,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  AuthPrimaryButton(
                    palette: palette,
                    label: strings.createAccountButton,
                    isLoading: _isLoading,
                    onPressed: () => _submit(strings),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          strings.haveAccountPrompt,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: palette.subtitleColor,
                          ),
                        ),
                        TextButton(
                          onPressed: _isLoading
                              ? null
                              : () {
                                  Navigator.of(context).pushReplacement(
                                    MaterialPageRoute<void>(
                                      builder: (_) => LoginScreen(
                                        role: widget.role,
                                        controller: _controller,
                                      ),
                                    ),
                                  );
                                },
                          child: Text(
                            strings.goToLogin,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: palette.accentColor,
                            ),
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
      ),
    );
  }
}
