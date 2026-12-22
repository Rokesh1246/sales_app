import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/app_logger.dart';
import '../../core/widgets/app_dot_loader.dart';
import '../../providers/profile_provider.dart';
import '../../services/api_client.dart';

/// Full-screen Password Reset flow backed by:
/// - `POST /auth/users/reset_password/` with `{"email": "..."}`
/// - `POST /verify-email-otp/` with `{"email": "...", "otp": "..."}`
/// - `POST /auth/users/reset_password_confirm/` with `{"uid", "token", "new_password", "re_new_password"}`
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({
    super.key,
    this.initialEmail = '',
  });

  final String initialEmail;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _emailFormKey = GlobalKey<FormState>();
  final _otpFormKey = GlobalKey<FormState>();
  final _confirmFormKey = GlobalKey<FormState>();

  late final TextEditingController _emailCtrl;
  final _otpCtrl = TextEditingController();
  final _uidCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _reNewPasswordCtrl = TextEditingController();

  bool _isSubmitting = false;
  bool _isResending = false;
  bool _isSendingOtp = false;
  bool _isVerifying = false;
  bool _isConfirming = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _emailSent = false;
  bool _otpVerified = false;
  bool _showConfirmForm = false;
  bool _passwordResetDone = false;

  String? _sentEmail;
  String? _serverMessage;
  String? _verifiedMessage;
  String? _confirmMessage;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail.trim());
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _uidCtrl.dispose();
    _tokenCtrl.dispose();
    _newPasswordCtrl.dispose();
    _reNewPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendResetRequest({bool isResend = false}) async {
    final targetEmail = isResend
        ? (_sentEmail ?? _emailCtrl.text.trim())
        : _emailCtrl.text.trim();

    if (!isResend) {
      final valid = _emailFormKey.currentState?.validate() ?? false;
      if (!valid) return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      if (isResend) {
        _isResending = true;
      } else {
        _isSubmitting = true;
      }
      _errorMessage = null;
    });

    try {
      final message = await context
          .read<ProfileProvider>()
          .requestPasswordReset(email: targetEmail);
      if (!mounted) return;
      AppLogger.i(
        'ResetPasswordScreen: reset email sent to $targetEmail (resend=$isResend)',
      );
      setState(() {
        _emailSent = true;
        _otpVerified = false;
        _showConfirmForm = false;
        _passwordResetDone = false;
        _sentEmail = targetEmail;
        _serverMessage = message;
        if (!isResend) {
          _otpCtrl.clear();
        }
      });
      if (isResend) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Reset email resent to $targetEmail'),
            backgroundColor: AppColors.accentGreenDark,
          ),
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e, st) {
      AppLogger.e('ResetPasswordScreen: unexpected reset error', e, st);
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to send reset request: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _isResending = false;
        });
      }
    }
  }

  Future<void> _sendEmailOtp() async {
    final targetEmail = _sentEmail ?? _emailCtrl.text.trim();
    if (targetEmail.isEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isSendingOtp = true;
      _errorMessage = null;
    });

    try {
      final message =
          await context.read<ProfileProvider>().sendEmailOtp(email: targetEmail);
      if (!mounted) return;
      AppLogger.i('ResetPasswordScreen: email OTP sent to $targetEmail');
      final text = (message != null && message.isNotEmpty)
          ? message
          : 'OTP sent successfully';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: AppColors.accentGreenDark,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e, st) {
      AppLogger.e('ResetPasswordScreen: unexpected send OTP error', e, st);
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to send OTP: $e');
    } finally {
      if (mounted) {
        setState(() => _isSendingOtp = false);
      }
    }
  }

  Future<void> _verifyOtp() async {
    final valid = _otpFormKey.currentState?.validate() ?? false;
    if (!valid) return;

    final targetEmail = _sentEmail ?? _emailCtrl.text.trim();
    final otp = _otpCtrl.text.trim();

    FocusScope.of(context).unfocus();
    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    try {
      final message = await context
          .read<ProfileProvider>()
          .verifyEmailOtp(email: targetEmail, otp: otp);
      if (!mounted) return;
      AppLogger.i(
        'ResetPasswordScreen: OTP verified successfully for $targetEmail',
      );
      setState(() {
        _otpVerified = true;
        _verifiedMessage = message;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e, st) {
      AppLogger.e('ResetPasswordScreen: unexpected verify OTP error', e, st);
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to verify OTP: $e');
    } finally {
      if (mounted) {
        setState(() => _isVerifying = false);
      }
    }
  }

  Future<void> _confirmReset() async {
    final valid = _confirmFormKey.currentState?.validate() ?? false;
    if (!valid) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isConfirming = true;
      _errorMessage = null;
    });

    try {
      final message = await context.read<ProfileProvider>().confirmPasswordReset(
            uid: _uidCtrl.text,
            token: _tokenCtrl.text,
            newPassword: _newPasswordCtrl.text,
            reNewPassword: _reNewPasswordCtrl.text,
          );
      if (!mounted) return;
      AppLogger.i('ResetPasswordScreen: password reset confirmed');
      setState(() {
        _passwordResetDone = true;
        _showConfirmForm = false;
        _confirmMessage = message;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e, st) {
      AppLogger.e('ResetPasswordScreen: unexpected confirm reset error', e, st);
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to confirm password reset: $e');
    } finally {
      if (mounted) {
        setState(() => _isConfirming = false);
      }
    }
  }

  void _openConfirmForm() {
    setState(() {
      _showConfirmForm = true;
      _errorMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget bodyCard;
    if (_passwordResetDone) {
      bodyCard = _buildResetCompleteView();
    } else if (_showConfirmForm) {
      bodyCard = _buildConfirmResetForm();
    } else if (_otpVerified) {
      bodyCard = _buildVerifiedSuccessView();
    } else if (_emailSent) {
      bodyCard = _buildVerifyOtpView();
    } else {
      bodyCard = _buildRequestForm();
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: AppColors.textPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Reset Password',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(20),
                child: bodyCard,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRequestForm() {
    return Form(
      key: _emailFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.lock_reset_rounded,
                size: 30,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Center(
            child: Text(
              'Reset Password Request',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Center(
            child: Text(
              'Enter your registered email address. We will send an OTP to verify your account.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Email',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) {
              if (!_isSubmitting) _sendResetRequest();
            },
            decoration: _inputDecoration(
              hint: 'Enter your registered email',
              icon: Icons.email_outlined,
            ),
            validator: (v) {
              final value = v?.trim() ?? '';
              if (value.isEmpty) return 'Email is required';
              if (!_emailRegex.hasMatch(value)) {
                return 'Enter a valid email address';
              }
              return null;
            },
          ),
          if (_errorMessage != null && _errorMessage!.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildErrorBox(_errorMessage!),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : () => _sendResetRequest(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isSubmitting
                  ? const AppDotLoader.button()
                  : const Text(
                      'Send Reset Request',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: TextButton(
              onPressed: _isSubmitting ? null : _openConfirmForm,
              child: const Text(
                'Have Reset UID & Token? Set New Password',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
          Center(
            child: TextButton(
              onPressed:
                  _isSubmitting ? null : () => Navigator.of(context).pop(),
              child: const Text(
                'Back to Login',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerifyOtpView() {
    final sentEmail = _sentEmail ?? _emailCtrl.text.trim();
    final description = (_serverMessage != null && _serverMessage!.isNotEmpty)
        ? _serverMessage!
        : 'We have sent an OTP to your email. Enter the code below to verify.';
    final busy = _isVerifying || _isResending || _isSendingOtp;

    return Form(
      key: _otpFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.mark_email_read_rounded,
                size: 32,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Center(
            child: Text(
              'Verify Your Email',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.alternate_email_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    sentEmail,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () {
                          setState(() {
                            _emailSent = false;
                            _errorMessage = null;
                          });
                        },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Change',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'OTP Code',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _otpCtrl,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onFieldSubmitted: (_) {
              if (!busy) _verifyOtp();
            },
            decoration: _inputDecoration(
              hint: 'Enter 6-digit OTP',
              icon: Icons.pin_outlined,
            ).copyWith(counterText: ''),
            validator: (v) {
              final value = v?.trim() ?? '';
              if (value.isEmpty) return 'OTP is required';
              if (value.length != 6) return 'Enter a valid 6-digit OTP';
              return null;
            },
          ),
          if (_errorMessage != null && _errorMessage!.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildErrorBox(_errorMessage!),
          ],
          const SizedBox(height: 20),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: busy ? null : _verifyOtp,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isVerifying
                  ? const AppDotLoader.button()
                  : const Text(
                      'Verify OTP',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 46,
            child: OutlinedButton(
              onPressed: busy ? null : _sendEmailOtp,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isSendingOtp
                  ? const AppDotLoader.button(color: AppColors.primary)
                  : const Text(
                      'Send Email OTP',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 46,
            child: OutlinedButton(
              onPressed: busy ? null : () => _sendResetRequest(isResend: true),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isResending
                  ? const AppDotLoader.button(color: AppColors.primary)
                  : const Text(
                      'Resend Reset Email',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              onPressed: busy ? null : _openConfirmForm,
              child: const Text(
                'Have Reset UID & Token? Set New Password',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
          Center(
            child: TextButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(),
              child: const Text(
                'Back to Login',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmResetForm() {
    return Form(
      key: _confirmFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.password_rounded,
                size: 30,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Center(
            child: Text(
              'Set New Password',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Center(
            child: Text(
              'Enter the UID and token from your reset email along with your new password.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'UID',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _uidCtrl,
            textInputAction: TextInputAction.next,
            decoration: _inputDecoration(
              hint: 'Enter reset UID',
              icon: Icons.badge_outlined,
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'UID is required' : null,
          ),
          const SizedBox(height: 12),
          const Text(
            'Token',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _tokenCtrl,
            textInputAction: TextInputAction.next,
            decoration: _inputDecoration(
              hint: 'Enter reset token',
              icon: Icons.vpn_key_outlined,
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Token is required' : null,
          ),
          const SizedBox(height: 12),
          const Text(
            'New Password',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _newPasswordCtrl,
            obscureText: _obscureNew,
            textInputAction: TextInputAction.next,
            decoration: _inputDecoration(
              hint: 'Enter new password',
              icon: Icons.lock_outline_rounded,
              suffix: IconButton(
                tooltip: _obscureNew ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => _obscureNew = !_obscureNew),
                icon: Icon(
                  _obscureNew
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            validator: (v) => (v == null || v.isEmpty)
                ? 'New password is required'
                : null,
          ),
          const SizedBox(height: 12),
          const Text(
            'Confirm New Password',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _reNewPasswordCtrl,
            obscureText: _obscureConfirm,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) {
              if (!_isConfirming) _confirmReset();
            },
            decoration: _inputDecoration(
              hint: 'Re-enter new password',
              icon: Icons.lock_outline_rounded,
              suffix: IconButton(
                tooltip: _obscureConfirm ? 'Show password' : 'Hide password',
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) {
                return 'Please confirm your new password';
              }
              if (v != _newPasswordCtrl.text) {
                return 'Passwords do not match';
              }
              return null;
            },
          ),
          if (_errorMessage != null && _errorMessage!.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildErrorBox(_errorMessage!),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _isConfirming ? null : _confirmReset,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isConfirming
                  ? const AppDotLoader.button()
                  : const Text(
                      'Confirm Password Reset',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: TextButton(
              onPressed: _isConfirming
                  ? null
                  : () {
                      setState(() {
                        _showConfirmForm = false;
                        _errorMessage = null;
                      });
                    },
              child: const Text(
                'Back',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerifiedSuccessView() {
    final verifiedEmail = _sentEmail ?? _emailCtrl.text.trim();
    final description =
        (_verifiedMessage != null && _verifiedMessage!.isNotEmpty)
            ? _verifiedMessage!
            : 'Your email $verifiedEmail has been verified successfully.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: AppColors.successBg,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.verified_rounded,
              size: 32,
              color: AppColors.successText,
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Center(
          child: Text(
            'Email Verified',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          description,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            height: 1.45,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 46,
          child: OutlinedButton(
            onPressed: _openConfirmForm,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Set New Password',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 48,
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Back to Login',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResetCompleteView() {
    final description =
        (_confirmMessage != null && _confirmMessage!.isNotEmpty)
            ? _confirmMessage!
            : 'Your password has been reset successfully. You can now sign in with your new password.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: AppColors.successBg,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              size: 32,
              color: AppColors.successText,
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Center(
          child: Text(
            'Password Reset Complete',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          description,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            height: 1.45,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 48,
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Back to Login',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        fontSize: 13.5,
        color: AppColors.textMuted,
      ),
      prefixIcon: Icon(
        icon,
        size: 20,
        color: AppColors.textMuted,
      ),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 13,
      ),
    );
  }

  Widget _buildErrorBox(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.danger.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppColors.danger,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
