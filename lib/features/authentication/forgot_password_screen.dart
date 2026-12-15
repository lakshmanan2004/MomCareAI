import 'package:material_ui/material_ui.dart';

import 'auth_controller.dart';
import 'auth_glass_widgets.dart';
import 'auth_models.dart';
import 'auth_strings.dart';
import 'auth_validators.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    required this.role,
    this.controller,
    this.initialEmail = '',
  });

  final AuthPortalRole role;
  final AuthController? controller;
  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;

  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  AuthController get _controller => widget.controller ?? AuthController.instance;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthStrings strings) async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      await _controller.sendPasswordResetEmail(
        email: _emailController.text.trim(),
      );
      if (!mounted) return;
      setState(() => _successMessage = strings.resetSentSuccess);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to send reset email. Please try again.';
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
                    strings.forgotTitle,
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: palette.titleColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.forgotSubtitle,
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
                  if (_successMessage != null) ...[
                    const SizedBox(height: 16),
                    AuthFeedbackBanner(
                      palette: palette,
                      message: _successMessage!,
                      isSuccess: true,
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
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(strings),
                    validator: (v) => AuthValidators.validateEmail(v, strings),
                  ),
                  const SizedBox(height: 20),
                  AuthPrimaryButton(
                    palette: palette,
                    label: strings.sendResetButton,
                    isLoading: _isLoading,
                    onPressed: () => _submit(strings),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: Text(
                        strings.backToLogin,
                        style: TextStyle(
                          fontSize: 14,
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
