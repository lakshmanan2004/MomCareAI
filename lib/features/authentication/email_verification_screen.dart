import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../portal_selection/portal_selection_screen.dart';
import 'auth_controller.dart';
import 'auth_glass_widgets.dart';
import 'auth_models.dart';
import 'auth_navigation.dart';
import 'auth_strings.dart';
import 'signup_screen.dart';

class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({
    super.key,
    required this.role,
    this.controller,
  });

  final AuthPortalRole role;
  final AuthController? controller;

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen>
    with WidgetsBindingObserver {
  static const int _cooldownDurationSeconds = 60;

  bool _isSending = false;
  bool _isRefreshing = false;
  bool _isSigningOut = false;
  int _resendCooldownSeconds = 0;
  String? _errorMessage;
  String? _successMessage;
  Timer? _cooldownTimer;

  AuthController get _controller => widget.controller ?? AuthController.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cooldownTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    final isVerified = _controller.currentUser?.emailVerified ?? false;
    if (isVerified || _isRefreshing || _isSending || _isSigningOut) return;
    _refreshStatus(silentOnPending: true);
  }

  void _startCooldown([int seconds = _cooldownDurationSeconds]) {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldownSeconds = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _resendCooldownSeconds = 0);
      } else {
        setState(() => _resendCooldownSeconds -= 1);
      }
    });
  }

  Future<void> _resendEmail() async {
    if (_isSending || _isRefreshing || _resendCooldownSeconds > 0) return;
    setState(() {
      _isSending = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final result = await _controller.sendVerificationEmail();
      if (!mounted) return;
      if (result.emailVerified) {
        await _refreshStatus(silentOnPending: true);
        return;
      }
      setState(() {
        _successMessage = result.message;
      });
      _startCooldown();
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
      if (e.code == 'TOO_MANY_ATTEMPTS') {
        _startCooldown();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Unable to send verification email right now. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _refreshStatus({bool silentOnPending = false}) async {
    if (_isRefreshing || _isSending || _isSigningOut) return;
    setState(() {
      _isRefreshing = true;
      _errorMessage = null;
      if (!silentOnPending) {
        _successMessage = null;
      }
    });

    try {
      final user = await _controller.refreshVerificationStatus();
      if (!mounted) return;
      final strings = AuthStrings.fromLanguage(_controller.language);
      if (user.emailVerified) {
        _cooldownTimer?.cancel();
        setState(() {
          _resendCooldownSeconds = 0;
          _errorMessage = null;
          _successMessage = null;
        });
      } else if (!silentOnPending) {
        setState(() => _errorMessage = strings.verificationPendingHint);
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not verify status. Please check your connection.';
      });
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Future<void> _continue() async {
    final user = _controller.currentUser;
    final strings = AuthStrings.fromLanguage(_controller.language);
    if (user == null || !user.emailVerified) {
      setState(() => _errorMessage = strings.verificationPendingHint);
      return;
    }

    final destination = _controller.resolveNextDestination(
      user,
      fallbackRole: widget.role,
    );
    final role = user.role ?? widget.role;
    await navigateToAuthDestination(
      context,
      destination: destination,
      role: role,
      controller: _controller,
      clearStack: destination == AuthDestination.momDashboard ||
          destination == AuthDestination.dadDashboard,
    );
  }

  Future<void> _changeEmailAddress() async {
    if (_isSigningOut) return;
    setState(() => _isSigningOut = true);
    await _controller.logout();
    if (!mounted) return;
    await Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => SignUpScreen(
          role: widget.role,
          controller: _controller,
        ),
      ),
      (route) => false,
    );
  }

  Future<void> _signOutToPortalSelection() async {
    if (_isSigningOut) return;
    setState(() => _isSigningOut = true);
    await _controller.logout();
    if (!mounted) return;
    await Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => PortalSelectionScreen(authController: _controller),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = AuthPortalPalette.resolve(isDark: isDark, role: widget.role);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final strings = AuthStrings.fromLanguage(_controller.language);
        final user = _controller.currentUser;
        final isVerified = user?.emailVerified ?? false;
        final email = user?.email ?? '';

        return AuthGlassScaffold(
          role: widget.role,
          controller: _controller,
          showBackButton: false,
          onBackPressed: isVerified ? null : _signOutToPortalSelection,
          onRefresh: isVerified ? null : () => _refreshStatus(),
          child: AuthGlassCard(
            palette: palette,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              child: isVerified
                  ? _buildVerifiedContent(
                      palette: palette,
                      strings: strings,
                      email: email,
                    )
                  : _buildPendingContent(
                      palette: palette,
                      strings: strings,
                      email: email,
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPendingContent({
    required AuthPortalPalette palette,
    required AuthStrings strings,
    required String email,
  }) {
    final resendDisabled =
        _isSending || _isRefreshing || _isSigningOut || _resendCooldownSeconds > 0;

    return Column(
      key: const ValueKey<String>('pending-verification'),
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.badgeFill,
          ),
          child: Icon(
            Icons.mark_email_unread_rounded,
            size: 34,
            color: palette.accentColor,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          strings.verifyTitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: palette.titleColor,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          strings.verifySubtitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.45,
            color: palette.subtitleColor,
          ),
        ),
        if (email.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: palette.badgeFill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              email,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: palette.accentColor,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          strings.verifyInstructions,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: palette.subtitleColor,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 14,
              color: palette.subtitleColor.withValues(alpha: 0.8),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                strings.verifySpamHint,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: palette.subtitleColor.withValues(alpha: 0.85),
                ),
              ),
            ),
          ],
        ),
        if (_isRefreshing) ...[
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: palette.accentColor,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                strings.verifyCheckingStatus,
                style: TextStyle(
                  fontSize: 12.5,
                  color: palette.subtitleColor,
                ),
              ),
            ],
          ),
        ] else ...[
          const SizedBox(height: 10),
          Text(
            strings.verifyPullHint,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: palette.subtitleColor.withValues(alpha: 0.7),
            ),
          ),
        ],
        if (_errorMessage != null) ...[
          const SizedBox(height: 14),
          AuthFeedbackBanner(
            palette: palette,
            message: _errorMessage!,
          ),
        ],
        if (_successMessage != null) ...[
          const SizedBox(height: 14),
          AuthFeedbackBanner(
            palette: palette,
            message: _successMessage!,
            isSuccess: true,
          ),
        ],
        const SizedBox(height: 18),
        TextButton(
          onPressed: resendDisabled ? null : _resendEmail,
          child: _isSending
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: palette.accentColor,
                  ),
                )
              : Text(
                  _resendCooldownSeconds > 0
                      ? strings.resendCooldownLabel(_resendCooldownSeconds)
                      : strings.resendEmailAction,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: resendDisabled
                        ? palette.subtitleColor.withValues(alpha: 0.65)
                        : palette.accentColor,
                  ),
                ),
        ),
        TextButton(
          onPressed: _isSigningOut ? null : _changeEmailAddress,
          child: Text(
            strings.changeEmailAction,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: palette.subtitleColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVerifiedContent({
    required AuthPortalPalette palette,
    required AuthStrings strings,
    required String email,
  }) {
    return Column(
      key: const ValueKey<String>('verified-state'),
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.successColor.withValues(alpha: 0.14),
          ),
          child: Icon(
            Icons.mark_email_read_rounded,
            size: 34,
            color: palette.successColor,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          strings.verifiedTitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: palette.titleColor,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          strings.verifiedSubtitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.45,
            color: palette.subtitleColor,
          ),
        ),
        if (email.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: palette.successColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              email,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: palette.successColor,
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        AuthPrimaryButton(
          palette: palette,
          label: strings.continueButton,
          onPressed: _continue,
        ),
      ],
    );
  }
}
