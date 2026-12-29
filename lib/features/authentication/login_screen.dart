import 'package:material_ui/material_ui.dart';

import 'auth_controller.dart';
import 'auth_glass_widgets.dart';
import 'auth_models.dart';
import 'auth_navigation.dart';
import 'auth_strings.dart';
import 'auth_validators.dart';
import 'forgot_password_screen.dart';
import 'join_with_code_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.role,
    this.controller,
  });

  final AuthPortalRole role;
  final AuthController? controller;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _isLoading = false;
  String? _errorMessage;

  AuthController get _controller => widget.controller ?? AuthController.instance;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final destination = await _controller.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        selectedRole: widget.role,
        rememberMe: _rememberMe,
      );
      if (!mounted) return;
      final resolvedRole = _controller.currentUser?.role ?? widget.role;
      await navigateToAuthDestination(
        context,
        destination: destination,
        role: resolvedRole,
        controller: _controller,
        clearStack: destination == AuthDestination.momDashboard ||
            destination == AuthDestination.dadDashboard,
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to sign in right now. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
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
                    strings.loginTitle,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                      color: palette.titleColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.loginSubtitle,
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
                  const SizedBox(height: 20),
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
                  const SizedBox(height: 16),
                  AuthGlassTextField(
                    palette: palette,
                    controller: _passwordController,
                    label: strings.passwordLabel,
                    hint: strings.passwordHint,
                    icon: Icons.lock_outline_rounded,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    onToggleObscure: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    onFieldSubmitted: (_) => _submit(),
                    validator: (v) =>
                        AuthValidators.validateLoginPassword(v, strings),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 24,
                              height: 24,
                              child: Checkbox(
                                value: _rememberMe,
                                activeColor: palette.accentColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                onChanged: (value) =>
                                    setState(() => _rememberMe = value ?? false),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () =>
                                  setState(() => _rememberMe = !_rememberMe),
                              child: Text(
                                strings.rememberMe,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: palette.subtitleColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        TextButton(
                          onPressed: _isLoading
                              ? null
                              : () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => ForgotPasswordScreen(
                                        role: widget.role,
                                        controller: _controller,
                                        initialEmail:
                                            _emailController.text.trim(),
                                      ),
                                    ),
                                  );
                                },
                          child: Text(
                            strings.forgotPasswordLink,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: palette.accentColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  AuthPrimaryButton(
                    palette: palette,
                    label: strings.loginButton,
                    isLoading: _isLoading,
                    onPressed: _submit,
                  ),
                  if (widget.role == AuthPortalRole.dad) ...[
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton.icon(
                        onPressed: _isLoading
                            ? null
                            : () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => JoinWithCodeScreen(
                                      controller: _controller,
                                      initialEmail:
                                          _emailController.text.trim(),
                                    ),
                                  ),
                                );
                              },
                        icon: Icon(
                          Icons.pin_outlined,
                          size: 18,
                          color: palette.accentColor,
                        ),
                        label: Text(
                          _controller.language == AuthLanguage.tamil
                              ? 'அழைப்புக் குறியீடு உள்ளதா? இணைக'
                              : 'Have an invite code? Join Mom',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: palette.accentColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          strings.noAccountPrompt,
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
                                      builder: (_) => SignUpScreen(
                                        role: widget.role,
                                        controller: _controller,
                                      ),
                                    ),
                                  );
                                },
                          child: Text(
                            strings.goToSignUp,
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
