import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/app_logger.dart';
import '../../core/widgets/app_dot_loader.dart';
import '../../providers/profile_provider.dart';
import '../../services/api_client.dart';

/// Full-screen User Registration flow backed by the v2 registration APIs:
/// 1. `GET /register/email-status/?email=...` (#9) + `POST /register/send-otp/` (#7)
///    with `expires_in_seconds` countdown (default 600s).
/// 2. `POST /register/verify-otp/` (#8) with `complete_within_seconds`
///    countdown (default 1800s).
/// 3. `POST /register/complete/` (#10) with `contact_email`, `company_name`,
///    `first_name`, `last_name`, `phone`, `industry`, and `password`,
///    then returns to [LoginScreen] to sign in.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _formKey = GlobalKey<FormState>();
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _companyNameCtrl = TextEditingController();
  final _industryCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  bool _isSendingOtp = false;
  bool _isVerifyingOtp = false;
  bool _otpSent = false;
  bool _otpExpired = false;
  bool _isEmailVerified = false;
  String? _verifiedEmail;

  Timer? _otpTimer;
  int? _otpSecondsLeft;
  DateTime? _otpExpiresAt;

  Timer? _verificationTimer;
  int? _verificationSecondsLeft;
  DateTime? _verificationExpiresAt;

  String? _otpError;
  String? _otpMessage;
  String? _errorMessage;

  @override
  void dispose() {
    _otpTimer?.cancel();
    _verificationTimer?.cancel();
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _companyNameCtrl.dispose();
    _industryCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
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
    _otpSent = false;
    _otpExpired = true;
    _otpCtrl.clear();
    _otpMessage = null;
    _otpError = 'OTP expired. Please resend OTP.';
  }

  void _stopVerificationTimer() {
    _verificationTimer?.cancel();
    _verificationTimer = null;
    _verificationSecondsLeft = null;
    _verificationExpiresAt = null;
  }

  void _startVerificationTimer(int seconds) {
    _verificationTimer?.cancel();
    if (seconds <= 0) {
      _handleVerificationExpired();
      return;
    }
    _verificationExpiresAt = DateTime.now().add(Duration(seconds: seconds));
    _verificationSecondsLeft = seconds;
    _verificationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final current = _verificationSecondsLeft;
      final expiresAt = _verificationExpiresAt;
      if (current == null || expiresAt == null) {
        timer.cancel();
        return;
      }
      final nextTick = current - 1;
      final wallRemaining = expiresAt.difference(DateTime.now()).inSeconds;
      final remaining = nextTick < wallRemaining ? nextTick : wallRemaining;
      if (remaining <= 0) {
        timer.cancel();
        setState(_handleVerificationExpired);
      } else {
        setState(() => _verificationSecondsLeft = remaining);
      }
    });
  }

  void _handleVerificationExpired() {
    _stopVerificationTimer();
    _isEmailVerified = false;
    _verifiedEmail = null;
    _otpSent = false;
    _otpExpired = true;
    _otpCtrl.clear();
    _otpMessage = null;
    _otpError =
        'OTP verification window expired. Please resend OTP to verify your email.';
    _errorMessage = null;
  }

  void _stopAllTimers() {
    _stopOtpTimer();
    _stopVerificationTimer();
  }

  String _formatCountdown(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final mins = (safe ~/ 60).toString().padLeft(2, '0');
    final secs = (safe % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _sendOtp() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !_emailRegex.hasMatch(email)) {
      setState(() {
        _otpError = 'Enter a valid email address first';
      });
      return;
    }

    final isResend = _otpSent || _otpExpired;
    FocusScope.of(context).unfocus();
    setState(() {
      _isSendingOtp = true;
      _otpError = null;
      _otpMessage = null;
      _errorMessage = null;
    });

    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<ProfileProvider>();
    try {
      // Check registration email status (#9) before initial OTP send,
      // but never block #7 send-otp if #9 fails or times out.
      if (!isResend) {
        try {
          final status = await provider
              .fetchRegistrationEmailStatus(email: email)
              .timeout(const Duration(seconds: 4));
          if (!mounted) return;
          if (status.alreadyRegistered) {
            setState(() {
              _otpError = (status.message != null && status.message!.isNotEmpty)
                  ? status.message!
                  : 'This email is already registered. Please sign in.';
            });
            return;
          }
          if (status.verifiedReadyToRegister) {
            final verifiedEmail =
                (status.email != null && status.email!.isNotEmpty)
                    ? status.email!
                    : email;
            final msg = (status.message != null && status.message!.isNotEmpty)
                ? status.message!
                : 'Email verified. You can complete registration.';
            setState(() {
              _stopOtpTimer();
              _isEmailVerified = true;
              _otpExpired = false;
              _verifiedEmail = verifiedEmail;
              _otpMessage = msg;
              _startVerificationTimer(1800);
            });
            messenger
              ..clearSnackBars()
              ..showSnackBar(
                SnackBar(
                  content: Text(msg),
                  backgroundColor: AppColors.accentGreenDark,
                ),
              );
            return;
          }
        } catch (e) {
          AppLogger.w(
            'RegisterScreen: email-status check skipped ($e); continuing to send-otp',
          );
        }
      }

      // Send OTP (#7).
      final sendResult = await provider.sendRegistrationOtp(email: email);
      if (!mounted) return;
      final snackText =
          (sendResult.message != null && sendResult.message!.isNotEmpty)
              ? sendResult.message!
              : 'OTP sent to your email.';
      final otpSeconds = sendResult.expiresInSeconds ?? 600;
      setState(() {
        _stopVerificationTimer();
        _otpSent = true;
        _otpExpired = false;
        _isEmailVerified = false;
        _verifiedEmail = null;
        _otpCtrl.clear();
        _otpMessage = snackText;
        _startOtpTimer(otpSeconds);
      });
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
      setState(() => _otpError = e.message);
    } catch (e, st) {
      AppLogger.e('RegisterScreen: send OTP error', e, st);
      if (!mounted) return;
      setState(() => _otpError = 'Failed to send OTP: $e');
    } finally {
      if (mounted) {
        setState(() => _isSendingOtp = false);
      }
    }
  }

  Future<void> _verifyOtp() async {
    final email = _emailCtrl.text.trim();
    final otp = _otpCtrl.text.trim();
    if (email.isEmpty || !_emailRegex.hasMatch(email)) {
      setState(() => _otpError = 'Enter a valid email address first');
      return;
    }
    if (_otpExpiresAt != null && !DateTime.now().isBefore(_otpExpiresAt!)) {
      setState(_handleOtpExpired);
      return;
    }
    if (otp.length < 4) {
      setState(() => _otpError = 'Enter a valid OTP code');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isVerifyingOtp = true;
      _otpError = null;
      _errorMessage = null;
    });

    final messenger = ScaffoldMessenger.of(context);
    try {
      // Verify OTP (#8).
      final result = await context
          .read<ProfileProvider>()
          .verifyRegistrationOtp(email: email, otp: otp);
      if (!mounted) return;
      if (result.emailVerifiedForRegistration == false) {
        setState(() {
          _isEmailVerified = false;
          _verifiedEmail = null;
          _stopVerificationTimer();
          _otpError = result.message?.isNotEmpty == true
              ? result.message
              : 'Email verification failed. Please resend OTP.';
        });
        return;
      }
      final verifiedEmail =
          (result.email != null && result.email!.isNotEmpty)
              ? result.email!
              : email;
      final windowSeconds = result.completeWithinSeconds ??
          (result.emailVerifiedForRegistration == true ? 1800 : 1800);
      final snackText =
          (result.message != null && result.message!.isNotEmpty)
              ? result.message!
              : 'Email verified. You can complete registration.';
      setState(() {
        _stopOtpTimer();
        _isEmailVerified = true;
        _otpExpired = false;
        _verifiedEmail = verifiedEmail;
        _otpMessage = snackText;
        _startVerificationTimer(windowSeconds);
      });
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
      setState(() => _otpError = e.message);
    } catch (e, st) {
      AppLogger.e('RegisterScreen: verify OTP error', e, st);
      if (!mounted) return;
      setState(() => _otpError = 'Failed to verify OTP: $e');
    } finally {
      if (mounted) {
        setState(() => _isVerifyingOtp = false);
      }
    }
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) return;

    final registeredEmail = _emailCtrl.text.trim();
    if (_verificationExpiresAt != null &&
        !DateTime.now().isBefore(_verificationExpiresAt!)) {
      setState(_handleVerificationExpired);
      return;
    }
    if (!_isEmailVerified ||
        _verifiedEmail == null ||
        _verifiedEmail!.toLowerCase() != registeredEmail.toLowerCase()) {
      setState(() {
        _errorMessage =
            'Please verify your email with OTP before creating an account.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      // Complete registration (#10).
      final response = await context
          .read<ProfileProvider>()
          .completeRegistration(
            contactEmail: registeredEmail,
            companyName: _companyNameCtrl.text.trim(),
            firstName: _firstNameCtrl.text.trim(),
            lastName: _lastNameCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
            industry: _industryCtrl.text.trim(),
            password: _passwordCtrl.text,
          );
      _stopAllTimers();
      if (!mounted) return;
      final serverMessage = response['message']?.toString().trim();
      final snackMessage =
          (serverMessage != null && serverMessage.isNotEmpty)
              ? serverMessage
              : 'Account created successfully. Please sign in.';
      navigator.pop<String>(registeredEmail);
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(snackMessage),
            backgroundColor: AppColors.accentGreenDark,
          ),
        );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e, st) {
      AppLogger.e('RegisterScreen: unexpected error', e, st);
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to create account: $e');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _isSubmitting || _isSendingOtp || _isVerifyingOtp;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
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
          'Create Account',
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
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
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
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Register',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Enter your details, verify your email with OTP, then complete company & account setup',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'First Name',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _firstNameCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: _inputDecoration(
                          hint: 'Enter first name',
                          icon: Icons.person_outline_rounded,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'First name is required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Last Name',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _lastNameCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: _inputDecoration(
                          hint: 'Enter last name',
                          icon: Icons.person_outline_rounded,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Last name is required'
                            : null,
                      ),
                      const SizedBox(height: 12),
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
                        textInputAction: TextInputAction.next,
                        onChanged: (value) {
                          final trimmed = value.trim();
                          final emailChanged =
                              _verifiedEmail != null && _verifiedEmail != trimmed;
                          if (_otpError != null ||
                              _otpSent ||
                              _otpExpired ||
                              _isEmailVerified ||
                              emailChanged) {
                            setState(() {
                              _stopAllTimers();
                              _otpError = null;
                              _otpMessage = null;
                              _otpSent = false;
                              _otpExpired = false;
                              _isEmailVerified = false;
                              _verifiedEmail = null;
                            });
                          }
                        },
                        decoration: _inputDecoration(
                          hint: 'Enter your email',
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
                      const SizedBox(height: 10),
                      if (_isEmailVerified)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.successBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.verified_rounded,
                                size: 16,
                                color: AppColors.successText,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _otpMessage ??
                                          'Email verified. You can complete registration.',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.successText,
                                      ),
                                    ),
                                    if (_verificationSecondsLeft != null) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        'Complete registration within ${_formatCountdown(_verificationSecondsLeft!)}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.successText,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: OutlinedButton.icon(
                            onPressed: busy ? null : _sendOtp,
                            icon: _isSendingOtp
                                ? const AppDotLoader.button(
                                    color: AppColors.primary,
                                    dotSize: 5,
                                    spacing: 3,
                                  )
                                : const Icon(
                                    Icons.mark_email_read_outlined,
                                    size: 17,
                                  ),
                            label: Text(
                              (_otpSent || _otpExpired)
                                  ? 'Resend OTP'
                                  : 'Send OTP',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: const BorderSide(color: AppColors.primary),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        if (_otpSent) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                const Text(
                                  'Enter OTP',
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
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _otpCtrl,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.done,
                                  maxLength: 8,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  onFieldSubmitted: (_) {
                                    if (!busy) _verifyOtp();
                                  },
                                  onChanged: (_) {
                                    if (_otpError != null) {
                                      setState(() => _otpError = null);
                                    }
                                  },
                                  decoration: _inputDecoration(
                                    hint: 'Enter 6-digit OTP',
                                    icon: Icons.pin_outlined,
                                  ).copyWith(counterText: ''),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                height: 48,
                                child: ElevatedButton(
                                  onPressed: busy ? null : _verifyOtp,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.accentGreenDark,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: _isVerifyingOtp
                                      ? const AppDotLoader.button()
                                      : const Text(
                                          'Verify OTP',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                      if (_otpError != null && _otpError!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          _otpError!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.danger,
                          ),
                        ),
                      ],
                      if (_isEmailVerified) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Company Name',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _companyNameCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: _inputDecoration(
                            hint: 'Enter company name',
                            icon: Icons.business_outlined,
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Company name is required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Industry',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _industryCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: _inputDecoration(
                            hint: 'Enter industry (e.g. Freight)',
                            icon: Icons.category_outlined,
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Industry is required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Mobile Number',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          decoration: _inputDecoration(
                            hint: 'Enter phone number',
                            icon: Icons.phone_outlined,
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Phone number is required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Password',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _passwordCtrl,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) {
                            if (!busy) _submit();
                          },
                          decoration: _inputDecoration(
                            hint: 'Create a password',
                            icon: Icons.lock_outline_rounded,
                            suffix: IconButton(
                              tooltip: _obscurePassword
                                  ? 'Show password'
                                  : 'Hide password',
                              onPressed: () {
                                setState(
                                  () => _obscurePassword = !_obscurePassword,
                                );
                              },
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                          validator: (v) => (v == null || v.isEmpty)
                              ? 'Password is required'
                              : null,
                        ),
                        if (_errorMessage != null &&
                            _errorMessage!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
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
                                    _errorMessage!,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.danger,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            onPressed: busy ? null : _submit,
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
                                    'Create Account',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton(
                          onPressed:
                              busy ? null : () => Navigator.of(context).pop(),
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
                ),
              ),
            ),
          ),
        ),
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
      hintStyle: const TextStyle(fontSize: 13.5, color: AppColors.textMuted),
      prefixIcon: Icon(icon, size: 20, color: AppColors.textMuted),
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    );
  }
}
