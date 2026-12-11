import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _newPwd = TextEditingController();
  final _confirmPwd = TextEditingController();

  int _step = 0; // 0 = email, 1 = OTP, 2 = reset
  bool _loading = false;
  bool _obscure1 = true;
  bool _obscure2 = true;

  // OTP resend countdown
  int _resendSeconds = 0;
  Timer? _resendTimer;

  // Reset token returned by verify-otp
  String? _resetToken;

  @override
  void dispose() {
    _email.dispose();
    _otp.dispose();
    _newPwd.dispose();
    _confirmPwd.dispose();
    _resendTimer?.cancel();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────
  // Resend timer
  // ─────────────────────────────────────────────────────────────
  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() {
        if (_resendSeconds > 0) {
          _resendSeconds--;
        } else {
          t.cancel();
        }
      });
    });
  }

  // ─────────────────────────────────────────────────────────────
  // STEP 0 → send OTP
  // ─────────────────────────────────────────────────────────────
  Future<void> _sendOtp() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      Fluttertoast.showToast(msg: 'Please enter your email');
      return;
    }
    if (!RegExp(r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,4}$').hasMatch(email)) {
      Fluttertoast.showToast(msg: 'Enter a valid email address');
      return;
    }

    setState(() => _loading = true);
    try {
      await DioClient.instance.client.post(
        '/auth/forgot-password',
        data: {'email': email},
      );
      Fluttertoast.showToast(msg: 'OTP sent to $email');
      _startResendTimer();
      setState(() => _step = 1);
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to send OTP. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ─────────────────────────────────────────────────────────────
  // STEP 1 → verify OTP
  // ─────────────────────────────────────────────────────────────
  Future<void> _verifyOtp() async {
    final otp = _otp.text.trim();
    if (otp.length != 6) {
      Fluttertoast.showToast(msg: 'Enter the 6-digit OTP');
      return;
    }

    setState(() => _loading = true);
    try {
      final res = await DioClient.instance.client.post(
        '/auth/verify-otp',
        data: {'email': _email.text.trim(), 'otp': otp},
      );
      _resetToken = res.data['resetToken'] as String?;
      if (_resetToken == null || _resetToken!.isEmpty) {
        Fluttertoast.showToast(msg: 'Invalid response from server');
        return;
      }
      Fluttertoast.showToast(msg: 'OTP verified ✓');
      setState(() => _step = 2);
    } catch (e) {
      Fluttertoast.showToast(msg: 'Invalid or expired OTP');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ─────────────────────────────────────────────────────────────
  // STEP 2 → reset password
  // ─────────────────────────────────────────────────────────────
  Future<void> _resetPassword() async {
    if (_newPwd.text.isEmpty) {
      Fluttertoast.showToast(msg: 'Enter a new password');
      return;
    }
    if (_newPwd.text.length < 6) {
      Fluttertoast.showToast(msg: 'Password must be at least 6 characters');
      return;
    }
    if (_newPwd.text != _confirmPwd.text) {
      Fluttertoast.showToast(msg: 'Passwords do not match');
      return;
    }
    if (_resetToken == null) {
      Fluttertoast.showToast(msg: 'Session expired. Please start over.');
      setState(() => _step = 0);
      return;
    }

    setState(() => _loading = true);
    try {
      await DioClient.instance.client.post(
        '/auth/reset-password',
        data: {'resetToken': _resetToken, 'newPassword': _newPwd.text},
      );
      Fluttertoast.showToast(msg: 'Password reset successful ✓');
      if (mounted) context.pop();
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to reset password. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ─────────────────────────────────────────────────────────────
  // Resend
  // ─────────────────────────────────────────────────────────────
  Future<void> _resend() async {
    if (_resendSeconds > 0) return;
    await _sendOtp();
    // _sendOtp already sets _step = 1, but guard against pop
    if (mounted && _step != 1) setState(() => _step = 1);
  }

  // ─────────────────────────────────────────────────────────────
  // Next button dispatcher
  // ─────────────────────────────────────────────────────────────
  void _next() {
    if (_loading) return;
    switch (_step) {
      case 0:
        _sendOtp();
        break;
      case 1:
        _verifyOtp();
        break;
      case 2:
        _resetPassword();
        break;
    }
  }

  // ─────────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,title: const Text('Reset Password'),),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Step indicator
              _stepIndicator(),
              const SizedBox(height: 20),

              // Headline
              Text(
                const ['Enter your email', 'Enter OTP', 'Set new password'][_step],
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                [
                  'We will send you a 6-digit OTP',
                  'Enter the code we sent to\n${_email.text}',
                  'Choose a strong password',
                ][_step],
                style: const TextStyle(color: AppColors.textMuted, fontSize: 14, height: 1.4),
              ),
              const SizedBox(height: 32),

              // Input field per step
              if (_step == 0)
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  enabled: !_loading,
                  decoration: const InputDecoration(
                    hintText: 'Email address',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                  onSubmitted: (_) => _next(),
                )
              else if (_step == 1)
                TextField(
                  controller: _otp,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  maxLength: 6,
                  enabled: !_loading,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 10,
                  ),
                  decoration: const InputDecoration(
                    counterText: '',
                    hintText: '------',
                  ),
                  onChanged: (v) {
                    if (v.length == 6 && !_loading) _verifyOtp();
                  },
                )
              else ...[
                TextField(
                  controller: _newPwd,
                  obscureText: _obscure1,
                  enabled: !_loading,
                  decoration: InputDecoration(
                    hintText: 'New password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(_obscure1 ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscure1 = !_obscure1),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _confirmPwd,
                  obscureText: _obscure2,
                  enabled: !_loading,
                  decoration: InputDecoration(
                    hintText: 'Confirm new password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(_obscure2 ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscure2 = !_obscure2),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Primary button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _loading ? null : _next,
                  child: _loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          ['Send OTP', 'Verify OTP', 'Reset Password'][_step],
                        ),
                ),
              ),

              // Resend row (step 1 only)
              if (_step == 1) ...[
                const SizedBox(height: 18),
                Center(
                  child: TextButton(
                    onPressed: (_loading || _resendSeconds > 0) ? null : _resend,
                    child: Text(
                      _resendSeconds > 0
                          ? 'Resend in ${_resendSeconds}s'
                          : 'Resend OTP',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],

              // Back link
              const SizedBox(height: 24),
              Center(
                child: TextButton(
                  onPressed: _loading
                      ? null
                      : () {
                          if (_step > 0) {
                            setState(() {
                              _step--;
                              _otp.clear();
                            });
                          } else {
                            context.pop();
                          }
                        },
                  child: Text(_step == 0 ? 'Back to login' : 'Back'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // Step indicator
  // ─────────────────────────────────────────────────────────────
  Widget _stepIndicator() {
    return Row(
      children: List.generate(3, (i) {
        final active = i == _step;
        final done = i < _step;
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
            height: 4,
            decoration: BoxDecoration(
              color: active
                  ? AppColors.primary
                  : done
                      ? AppColors.primary.withOpacity(0.5)
                      : AppColors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        );
      }),
    );
  }
}