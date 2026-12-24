import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/app_logger.dart';
import '../../core/widgets/app_dot_loader.dart';
import '../../providers/profile_provider.dart';
import '../../services/api_client.dart';

/// Full-screen 2-step Password Reset flow:
/// 1. Enter email and tap `Send Reset OTP` (`POST /auth/users/reset_password/`).
/// 2. Enter OTP (within `expires_in_seconds`) + `new_password` + confirmation,
///    submit (`POST /password-reset/confirm/`), and return to [LoginScreen].
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({
    super.key,
    this.initialEmail = '',
  });

  final String initialEmail;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

enum _ResetStep { enterEmail, confirmReset }

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _emailFormKey = GlobalKey<FormState>();
  final _confirmFormKey = GlobalKey<FormState>();

  late final TextEditingController _emailCtrl;
  final _otpCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _reNewPasswordCtrl = TextEditingController();

  _ResetStep _step = _ResetStep.enterEmail;
  bool _isSendingOtp = false;
  bool _isSubmitting = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  String? _targetEmail;
  String? _otpServerMessage;
  String? _errorMessage;

  Timer? _otpTimer;
  int? _otpSecondsLeft;
  DateTime? _otpExpiresAt;
  bool _otpExpired = false;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail.trim());
  }

  @override
  void dispose() {
    _otpTimer?.cancel();
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _newPasswordCtrl.dispose();
    _reNewPasswordCtrl.dispose();
    super.dispose();
  }

  void _stopOtpTimer() {
    _otpTimer?.cancel();
    _otpTimer = null;
    _otpSecondsLeft = null;
    _otpExpiresAt = null;
  }

  void _startOtpTimer(int seconds) {
    _otpTimer?.cancel();
    if (seconds <= 0) {
      _handleOtpExpired();
      return;
    }
    _otpExpiresAt = DateTime.now().add(Duration(seconds: seconds));
    _otpSecondsLeft = seconds;
    _otpExpired = false;
    _otpTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final current = _otpSecondsLeft;
      final expiresAt = _otpExpiresAt;
      if (current == null || expiresAt == null) {
        timer.cancel();
        return;
      }
      final nextTick = current - 1;
      final wallRemaining = expiresAt.difference(DateTime.now()).inSeconds;
      final remaining = nextTick < wallRemaining ? nextTick : wallRemaining;
      if (remaining <= 0) {
        timer.cancel();
        setState(_handleOtpExpired);
      } else {
        setState(() => _otpSecondsLeft = remaining);
      }
    });
  }

  void _handleOtpExpired() {
    _stopOtpTimer();
    _otpExpired = true;
    _otpCtrl.clear();
    _errorMessage = 'OTP expired. Please tap Resend OTP.';
  }

  String _formatCountdown(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final mins = (safe ~/ 60).toString().padLeft(2, '0');
    final secs = (safe % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _sendResetOtp({bool isResend = false}) async {
    final email = isResend
        ? (_targetEmail ?? _emailCtrl.text.trim())
        : _emailCtrl.text.trim();

    if (!isResend) {
      final valid = _emailFormKey.currentState?.validate() ?? false;
      if (!valid) return;
    }
    if (email.isEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isSendingOtp = true;
      _errorMessage = null;
    });

    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await context
          .read<ProfileProvider>()
          .sendPasswordResetOtp(email: email);
      if (!mounted) return;
      final targetEmail =
          (result.email != null && result.email!.isNotEmpty)
              ? result.email!
              : email;
      final message = result.message;
      final otpSeconds = result.expiresInSeconds ?? 600;
      AppLogger.i(
        'ResetPasswordScreen: OTP sent to $targetEmail (resend=$isResend, expiresIn=$otpSeconds)',
      );
      setState(() {
        _targetEmail = targetEmail;
        _otpServerMessage = message;
        _step = _ResetStep.confirmReset;
        _otpExpired = false;
        _startOtpTimer(otpSeconds);
        if (!isResend) {
          _otpCtrl.clear();
          _newPasswordCtrl.clear();
          _reNewPasswordCtrl.clear();
        }
      });
      final snackText = (message != null && message.isNotEmpty)
          ? message
          : 'OTP sent to $targetEmail';
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(snackText),
            backgroundColor: AppColors.accentGreenDark,
          ),
        );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e, st) {
      AppLogger.e('ResetPasswordScreen: send OTP error', e, st);
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to send OTP: $e');
    } finally {
      if (mounted) {
        setState(() => _isSendingOtp = false);
      }
    }
  }

  Future<void> _submitResetConfirm() async {
    if (_otpExpired ||
        (_otpExpiresAt != null && !DateTime.now().isBefore(_otpExpiresAt!))) {
      setState(_handleOtpExpired);
      return;
    }
    final valid = _confirmFormKey.currentState?.validate() ?? false;
    if (!valid) return;

    final email = _targetEmail ?? _emailCtrl.text.trim();
    final otp = _otpCtrl.text.trim();

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final message = await context
          .read<ProfileProvider>()
          .confirmPasswordResetOtp(
            email: email,
            otp: otp,
            newPassword: _newPasswordCtrl.text,
          );
      _stopOtpTimer();
      if (!mounted) return;
      AppLogger.i('ResetPasswordScreen: password reset complete for $email');
      final successText = (message != null && message.isNotEmpty)
          ? message
          : 'Password reset successful. Please sign in.';
      navigator.pop<String>(email);
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(successText),
            backgroundColor: AppColors.accentGreenDark,
          ),
        );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e, st) {
      AppLogger.e('ResetPasswordScreen: confirm reset error', e, st);
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to reset password: $e');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bodyCard = switch (_step) {
      _ResetStep.enterEmail => _buildEmailStep(),
      _ResetStep.confirmReset => _buildConfirmResetStep(),
    };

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

  Widget _buildEmailStep() {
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
              'Reset Password',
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
              'Enter your registered email address to receive a verification OTP.',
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
              if (!_isSendingOtp) _sendResetOtp();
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
              onPressed: _isSendingOtp ? null : () => _sendResetOtp(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isSendingOtp
                  ? const AppDotLoader.button()
                  : const Text(
                      'Send Reset OTP',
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
              onPressed:
                  _isSendingOtp ? null : () => Navigator.of(context).pop(),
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

  Widget _buildConfirmResetStep() {
    final email = _targetEmail ?? _emailCtrl.text.trim();
    final description =
        (_otpServerMessage != null && _otpServerMessage!.isNotEmpty)
            ? _otpServerMessage!
            : 'We have sent an OTP to your email. Enter the OTP and your new password below.';
    final busy = _isSubmitting || _isSendingOtp;

    return Form(
      key: _confirmFormKey,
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
              'Set New Password',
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
                    email,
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
                            _stopOtpTimer();
                            _otpExpired = false;
                            _step = _ResetStep.enterEmail;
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
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                const Text(
                  'OTP Code',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (_otpSecondsLeft != null)
                  Text(
                    'Expires in ${_formatCountdown(_otpSecondsLeft!)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _otpCtrl,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            maxLength: 8,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: _inputDecoration(
              hint: 'Enter 6-digit OTP',
              icon: Icons.pin_outlined,
            ).copyWith(counterText: ''),
            validator: (v) {
              final value = v?.trim() ?? '';
              if (value.isEmpty) return 'OTP is required';
              if (value.length < 4) return 'Enter a valid 6-digit OTP';
              return null;
            },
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
              if (!busy) _submitResetConfirm();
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
            height: 48,
            child: ElevatedButton(
              onPressed: busy ? null : _submitResetConfirm,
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
                      'Submit',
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
              onPressed: busy ? null : () => _sendResetOtp(isResend: true),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isSendingOtp
                  ? const AppDotLoader.button(color: AppColors.primary)
                  : const Text(
                      'Resend OTP',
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
