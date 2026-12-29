import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_config.dart';
import '../../core/network/api_client.dart';
import 'auth_controller.dart';
import 'auth_glass_widgets.dart';
import 'auth_models.dart';
import 'auth_navigation.dart';
import 'auth_strings.dart';
import 'auth_validators.dart';

class JoinWithCodeScreen extends StatefulWidget {
  const JoinWithCodeScreen({
    super.key,
    this.controller,
    this.httpClient,
    this.initialEmail = '',
  });

  final AuthController? controller;
  final HttpJsonClient? httpClient;
  final String initialEmail;

  @override
  State<JoinWithCodeScreen> createState() => _JoinWithCodeScreenState();
}

class _JoinWithCodeScreenState extends State<JoinWithCodeScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;
  String? _errorMessage;

  AuthController get _controller => widget.controller ?? AuthController.instance;
  HttpJsonClient get _httpClient => widget.httpClient ?? DartIoHttpJsonClient();

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _nameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final isTamil = _controller.language == AuthLanguage.tamil;
    final email = _emailController.text.trim();
    final code = _codeController.text.trim();
    final name = _nameController.text.trim();
    final password = _passwordController.text;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final baseUrl = AppConfig.apiBaseUrl.endsWith('/')
          ? AppConfig.apiBaseUrl.substring(0, AppConfig.apiBaseUrl.length - 1)
          : AppConfig.apiBaseUrl;
      await _httpClient.requestJson(
        method: 'POST',
        uri: Uri.parse('$baseUrl/families/invitations/claim'),
        body: {
          'email': email,
          'invite_code': code,
          'password': password,
          'display_name': name.isEmpty ? 'Dad' : name,
        },
      );

      final destination = await _controller.login(
        email: email,
        password: password,
        selectedRole: AuthPortalRole.dad,
        rememberMe: true,
      );
      if (!mounted) return;
      final resolvedRole = _controller.currentUser?.role ?? AuthPortalRole.dad;
      await navigateToAuthDestination(
        context,
        destination: destination,
        role: resolvedRole,
        controller: _controller,
        clearStack: destination == AuthDestination.dadDashboard ||
            destination == AuthDestination.momDashboard,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = isTamil
            ? 'இப்போது இணைக்க முடியவில்லை. மீண்டும் முயற்சிக்கவும்.'
            : 'Unable to join right now. Please try again.';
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
    final palette = AuthPortalPalette.resolve(
      isDark: isDark,
      role: AuthPortalRole.dad,
    );

    return AuthGlassScaffold(
      role: AuthPortalRole.dad,
      controller: _controller,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final isTamil = _controller.language == AuthLanguage.tamil;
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
                    isTamil ? 'அழைப்புக் குறியீட்டுடன் இணைக' : 'Join with Invite Code',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: palette.titleColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isTamil
                        ? 'அம்மாவின் மின்னஞ்சல் அழைப்பில் உள்ள 6 இலக்கக் குறியீட்டை உள்ளிட்டு உங்கள் கணக்கை உருவாக்கவும்.'
                        : 'Enter the 6-digit code from Mom\'s invite email to create your account and connect instantly.',
                    style: TextStyle(
                      fontSize: 13.5,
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
                    controller: _codeController,
                    label: isTamil ? '6 இலக்க அழைப்புக் குறியீடு' : '6-Digit Invite Code',
                    hint: '123456',
                    icon: Icons.pin_outlined,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    maxLength: 6,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    validator: (value) {
                      final trimmed = (value ?? '').trim();
                      if (trimmed.length != 6) {
                        return isTamil
                            ? 'சரியான 6 இலக்கக் குறியீட்டை உள்ளிடவும்.'
                            : 'Enter the 6-digit invite code.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  AuthGlassTextField(
                    palette: palette,
                    controller: _nameController,
                    label: strings.fullNameLabel,
                    hint: strings.fullNameHint,
                    icon: Icons.person_outline_rounded,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      final trimmed = (value ?? '').trim();
                      if (trimmed.isEmpty) {
                        return isTamil
                            ? 'உங்கள் பெயரை உள்ளிடவும்.'
                            : 'Please enter your name.';
                      }
                      return null;
                    },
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
                    validator: (value) {
                      final text = value ?? '';
                      if (text.length < 8) {
                        return isTamil
                            ? 'கடவுச்சொல் குறைந்தது 8 எழுத்துகள் இருக்க வேண்டும்.'
                            : 'Password must be at least 8 characters.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  AuthGlassTextField(
                    palette: palette,
                    controller: _confirmPasswordController,
                    label: strings.confirmPasswordLabel,
                    hint: strings.confirmPasswordHint,
                    icon: Icons.lock_reset_rounded,
                    obscureText: _obscureConfirm,
                    textInputAction: TextInputAction.done,
                    onToggleObscure: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                    onFieldSubmitted: (_) => _submit(),
                    validator: (value) {
                      if ((value ?? '') != _passwordController.text) {
                        return isTamil
                            ? 'கடவுச்சொற்கள் பொருந்தவில்லை.'
                            : 'Passwords do not match.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),
                  AuthPrimaryButton(
                    palette: palette,
                    label: isTamil ? 'இணைந்து உள்நுழைக' : 'Join & Sign In',
                    isLoading: _isLoading,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: TextButton(
                      onPressed:
                          _isLoading ? null : () => Navigator.of(context).pop(),
                      child: Text(
                        isTamil ? 'உள்நுழைவுக்குத் திரும்பு' : 'Back to Sign In',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: palette.accentColor,
                        ),
                      ),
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
