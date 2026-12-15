import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../portal_selection/portal_selection_screen.dart';
import 'auth_controller.dart';
import 'auth_glass_widgets.dart';
import 'auth_models.dart';
import 'auth_navigation.dart';
import 'auth_strings.dart';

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

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  bool _isSending = false;
  bool _isRefreshing = false;
  String? _errorMessage;
  String? _successMessage;
  String? _devVerificationLink;
  bool _linkCopied = false;

  AuthController get _controller => widget.controller ?? AuthController.instance;

  Future<void> _resendEmail() async {
    setState(() {
      _isSending = true;
      _errorMessage = null;
      _successMessage = null;
      _devVerificationLink = null;
      _linkCopied = false;
    });

    try {
      final result = await _controller.sendVerificationEmail();
      if (!mounted) return;
      if (result.emailVerified) {
        await _refreshStatus();
        return;
      }
      final devLink = !kReleaseMode &&
              result.deliveryMethod == 'dev_link' &&
              result.verificationLink != null &&
              result.verificationLink!.trim().isNotEmpty
          ? result.verificationLink!.trim()
          : null;
      setState(() {
        _successMessage = result.message;
        _devVerificationLink = devLink;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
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

  Future<void> _refreshStatus() async {
    setState(() {
      _isRefreshing = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final user = await _controller.refreshVerificationStatus();
      if (!mounted) return;
      final strings = AuthStrings.fromLanguage(_controller.language);
      if (user.emailVerified) {
        setState(() {
          _successMessage = strings.verificationConfirmed;
          _devVerificationLink = null;
          _linkCopied = false;
        });
      } else {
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

  Future<void> _copyDevLink() async {
    final link = _devVerificationLink;
    if (link == null || link.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    setState(() => _linkCopied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Verification link copied to clipboard.'),
        duration: Duration(seconds: 2),
      ),
    );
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

  Future<void> _signOut() async {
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

    return AuthGlassScaffold(
      role: widget.role,
      controller: _controller,
      showBackButton: false,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final strings = AuthStrings.fromLanguage(_controller.language);
          final user = _controller.currentUser;
          final isVerified = user?.emailVerified ?? false;
          final email = user?.email ?? '';

          return AuthGlassCard(
            palette: palette,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isVerified
                        ? palette.successColor.withValues(alpha: 0.14)
                        : palette.badgeFill,
                  ),
                  child: Icon(
                    isVerified
                        ? Icons.mark_email_read_rounded
                        : Icons.mark_email_unread_rounded,
                    size: 32,
                    color:
                        isVerified ? palette.successColor : palette.accentColor,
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
                    color: palette.subtitleColor,
                  ),
                ),
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 12),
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
                if (!kReleaseMode && _devVerificationLink != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.inputFill,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: palette.accentColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.link_rounded,
                              size: 18,
                              color: palette.accentColor,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Development Verification Link',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.titleColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          _devVerificationLink!,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: palette.subtitleColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            onPressed: _copyDevLink,
                            icon: Icon(
                              _linkCopied
                                  ? Icons.check_rounded
                                  : Icons.copy_rounded,
                              size: 16,
                              color: palette.accentColor,
                            ),
                            label: Text(
                              _linkCopied ? 'Copied' : 'Copy Link',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: palette.accentColor,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: palette.accentColor.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                AuthPrimaryButton(
                  palette: palette,
                  label: strings.refreshStatus,
                  isLoading: _isRefreshing,
                  onPressed: _isSending ? null : _refreshStatus,
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed:
                          (_isSending || _isRefreshing) ? null : _resendEmail,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: palette.accentColor),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _isSending
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: palette.accentColor,
                              ),
                            )
                          : Text(
                              strings.resendVerification,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: palette.accentColor,
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: isVerified ? _continue : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.accentColor,
                        disabledBackgroundColor:
                            palette.subtitleColor.withValues(alpha: 0.2),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        strings.continueButton,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _signOut,
                  child: Text(
                    strings.signOutButton,
                    style: TextStyle(color: palette.subtitleColor),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
