
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';

class ForgotPasswordPage extends StatefulWidget {
  final String role;

  const ForgotPasswordPage({super.key, required this.role});

  @override
  State<ForgotPasswordPage> createState() =>
      _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  // Separate controllers for each field.
  final TextEditingController _email = TextEditingController();
  final TextEditingController _otp = TextEditingController();
  final TextEditingController _newPwd = TextEditingController();
  final TextEditingController _confirmPwd = TextEditingController();

  int _step = 0;

  bool _loading = false;
  bool _obscure1 = true;
  bool _obscure2 = true;

  int _resendSeconds = 0;
  Timer? _resendTimer;

  String? _resetToken;

  // ERROR HANDLING

  String _requestError(Object error) {
    if (error is DioException) {
      final data = error.response?.data;

      if (data is Map && data['message'] != null) {
        final message = data['message'];

        return message is List
            ? message.join(', ')
            : message.toString();
      }

      return DioClient.handleError(error)
          .toString()
          .replaceFirst('Exception: ', '');
    }

    return error.toString().replaceFirst('Exception: ', '');
  }

  // DISPOSE

  @override
  void dispose() {
    _email.dispose();
    _otp.dispose();
    _newPwd.dispose();
    _confirmPwd.dispose();

    _resendTimer?.cancel();

    super.dispose();
  }

  // RESEND TIMER

  void _startResendTimer() {
    _resendTimer?.cancel();

    setState(() {
      _resendSeconds = 30;
    });

    _resendTimer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        setState(() {
          if (_resendSeconds > 0) {
            _resendSeconds--;
          } else {
            timer.cancel();
          }
        });
      },
    );
  }

  // STEP 1: SEND OTP

  Future<void> _sendOtp() async {
    if (_loading) return;

    final email = _email.text.trim();

    if (email.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Please enter your email',
      );
      return;
    }

    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
        .hasMatch(email)) {
      Fluttertoast.showToast(
        msg: 'Enter a valid email address',
      );
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      await DioClient.instance.client.post(
        '/auth/forgot-password',
        data: {
          'email': email,
          'role': widget.role,
        },
      );

      if (!mounted) return;

      Fluttertoast.showToast(
        msg: 'If the email matches the selected role, an OTP has been sent.',
      );

      setState(() {
        _step = 1;
      });

      _startResendTimer();
    } catch (e) {
      Fluttertoast.showToast(
        msg: _requestError(e),
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // STEP 2: VERIFY OTP

  Future<void> _verifyOtp() async {
    if (_loading) return;

    final otp = _otp.text.trim();

    if (otp.length != 6) {
      Fluttertoast.showToast(
        msg: 'Enter the 6-digit OTP',
      );
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
    });

    try {
      final response =
          await DioClient.instance.client.post(
        '/auth/verify-otp',
        data: {
          'email': _email.text.trim(),
          'role': widget.role,
          'otp': otp,
        },
      );

      if (!mounted) return;

      final data = response.data;

      _resetToken = data is Map
          ? data['resetToken']?.toString()
          : null;

      if (_resetToken == null || _resetToken!.isEmpty) {
        Fluttertoast.showToast(
          msg: 'Invalid response from server',
        );
        return;
      }

      // Clear both fields before entering reset screen.
      _newPwd.clear();
      _confirmPwd.clear();

      setState(() {
        _step = 2;
      });

      Fluttertoast.showToast(
        msg: 'OTP verified successfully',
      );
    } catch (e) {
      Fluttertoast.showToast(
        msg: _requestError(e),
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // STEP 3: RESET PASSWORD

  Future<void> _resetPassword() async {
    if (_loading) return;

    // Read values directly from their separate controllers.
    final password = _newPwd.text;
    final confirmPassword = _confirmPwd.text;

    if (password.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Enter a new password',
      );
      return;
    }

    if (password.length < 6) {
      Fluttertoast.showToast(
        msg: 'Password must be at least 6 characters',
      );
      return;
    }

    if (confirmPassword.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Enter confirm password',
      );
      return;
    }

    if (password != confirmPassword) {
      Fluttertoast.showToast(
        msg: 'Passwords do not match',
      );
      return;
    }

    if (_resetToken == null || _resetToken!.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Session expired. Please start over.',
      );

      setState(() {
        _step = 0;
      });

      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
    });

    try {
      await DioClient.instance.client.post(
        '/auth/reset-password',
        data: {
          'resetToken': _resetToken,
          'newPassword': password,
        },
      );

      if (!mounted) return;

      Fluttertoast.showToast(
        msg: 'Password reset successful!',
      );

      context.pop();
    } catch (e) {
      Fluttertoast.showToast(
        msg: _requestError(e),
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // RESEND OTP

  Future<void> _resend() async {
    if (_resendSeconds > 0 || _loading) return;

    _otp.clear();

    await _sendOtp();
  }

  // BUTTON HANDLER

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

  // PASSWORD VISIBILITY

  Widget _visibilityButton({
    required bool obscure,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: obscure ? 'Show password' : 'Hide password',
      onPressed: onPressed,
      icon: Icon(
        obscure
            ? Icons.visibility_off
            : Icons.visibility,
        color: AppColors.textMuted,
      ),
    );
  }

  // NEW PASSWORD FIELD

  Widget _newPasswordField() {
    return TextFormField(
      key: const ValueKey('new_password_field'),

      // Dedicated controller.
      controller: _newPwd,

      // No FocusNode. Let Flutter manage focus.
      obscureText: _obscure1,

      enabled: !_loading,
      readOnly: false,
      autofocus: false,

      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.next,

      autocorrect: false,
      enableSuggestions: false,

      textCapitalization: TextCapitalization.none,

      style: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 16,
      ),

      cursorColor: AppColors.primary,

      decoration: InputDecoration(
        labelText: 'New password',
        hintText: 'New password',
        prefixIcon: const Icon(
          Icons.lock_outline,
        ),
        suffixIcon: _visibilityButton(
          obscure: _obscure1,
          onPressed: () {
            setState(() {
              _obscure1 = !_obscure1;
            });
          },
        ),
      ),
    );
  }

  // CONFIRM PASSWORD FIELD

  Widget _confirmPasswordField() {
    return TextFormField(
      key: const ValueKey('confirm_password_field'),

      // Separate controller from New Password.
      controller: _confirmPwd,

      obscureText: _obscure2,

      enabled: !_loading,
      readOnly: false,
      autofocus: false,

      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.done,

      autocorrect: false,
      enableSuggestions: false,

      textCapitalization: TextCapitalization.none,

      style: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 16,
      ),

      cursorColor: AppColors.primary,

      decoration: InputDecoration(
        labelText: 'Confirm new password',
        hintText: 'Confirm new password',
        prefixIcon: const Icon(
          Icons.lock_outline,
        ),
        suffixIcon: _visibilityButton(
          obscure: _obscure2,
          onPressed: () {
            setState(() {
              _obscure2 = !_obscure2;
            });
          },
        ),
      ),

      onFieldSubmitted: (_) => _next(),
    );
  }

  // PASSWORD STRENGTH

  Widget _passwordStrength() {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _newPwd,
      builder: (context, value, _) {
        final length = value.text.length;
        final valid = length >= 6;

        return Row(
          children: [
            Icon(
              valid
                  ? Icons.check_circle
                  : Icons.info_outline,
              size: 16,
              color: valid
                  ? Colors.green
                  : AppColors.textMuted,
            ),
            const SizedBox(width: 8),
            Text(
              valid
                  ? 'Password meets minimum length'
                  : 'At least 6 characters ($length/6)',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        );
      },
    );
  }

  // STEP INDICATOR

  Widget _stepIndicator() {
    return Row(
      children: List.generate(3, (index) {
        final active = index == _step;
        final done = index < _step;

        return Expanded(
          child: Container(
            margin: EdgeInsets.only(
              right: index < 2 ? 6 : 0,
            ),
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

  // BUILD

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,

      appBar: AppBar(
        title: Text(
          'Reset Password',
          style: TextStyle(
            color: AppColors.textOnPrimary,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        iconTheme: IconThemeData(
          color: AppColors.textOnPrimary,
        ),
        surfaceTintColor: Colors.transparent,
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior:
              ScrollViewKeyboardDismissBehavior.manual,
          padding: const EdgeInsets.all(24),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _stepIndicator(),

              const SizedBox(height: 32),

              Text(
                const [
                  'Enter your email',
                  'Enter OTP',
                  'Set new password',
                ][_step],
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                [
                  'We will send you a 6-digit OTP',
                  'Enter the code we sent to\n${_email.text}',
                  'Create a new password with at least 6 characters.',
                ][_step],
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),

              const SizedBox(height: 32),

              // STEP 0: EMAIL

              if (_step == 0)
                TextFormField(
                  controller: _email,
                  enabled: !_loading,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    hintText: 'Email address',
                    prefixIcon: Icon(
                      Icons.mail_outline,
                    ),
                  ),
                  onFieldSubmitted: (_) => _next(),
                )

              // STEP 1: OTP

              else if (_step == 1)
                TextFormField(
                  controller: _otp,
                  enabled: !_loading,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,

                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],

                  maxLength: 6,
                  textAlign: TextAlign.center,

                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 10,
                    color: AppColors.textPrimary,
                  ),

                  decoration: const InputDecoration(
                    counterText: '',
                    hintText: '------',
                  ),

                  onChanged: (value) {
                    if (value.length == 6 && !_loading) {
                      _verifyOtp();
                    }
                  },

                  onFieldSubmitted: (_) => _next(),
                )

              // STEP 2: PASSWORDS

              else ...[
                _newPasswordField(),

                const SizedBox(height: 12),

                _passwordStrength(),

                const SizedBox(height: 20),

                _confirmPasswordField(),
              ],

              const SizedBox(height: 28),

              // MAIN BUTTON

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
                          [
                            'Send OTP',
                            'Verify OTP',
                            'Reset Password',
                          ][_step],
                        ),
                ),
              ),

              // RESEND OTP

              if (_step == 1) ...[
                const SizedBox(height: 18),

                Center(
                  child: TextButton(
                    onPressed:
                        (_loading || _resendSeconds > 0)
                            ? null
                            : _resend,

                    child: Text(
                      _resendSeconds > 0
                          ? 'Resend in ${_resendSeconds}s'
                          : 'Resend OTP',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],

              // BACK BUTTON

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
                              _newPwd.clear();
                              _confirmPwd.clear();
                            });
                          } else {
                            context.pop();
                          }
                        },

                  child: Text(
                    _step == 0
                        ? 'Back to login'
                        : 'Back',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
