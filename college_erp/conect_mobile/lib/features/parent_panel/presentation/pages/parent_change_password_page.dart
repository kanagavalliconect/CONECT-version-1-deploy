import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/presentation/providers/auth_provider.dart';

/// Parent change password page.
/// Verifies the current password before setting a new one.
/// Works repeatedly (can be used again any number of times).
class ParentChangePasswordPage extends ConsumerStatefulWidget {
  const ParentChangePasswordPage({super.key});

  @override
  ConsumerState<ParentChangePasswordPage> createState() =>
      _ParentChangePasswordPageState();
}

class _ParentChangePasswordPageState
    extends ConsumerState<ParentChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _currentFocus = FocusNode();
  final _newFocus = FocusNode();
  final _confirmFocus = FocusNode();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _busy = false;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    _currentFocus.dispose();
    _newFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _changePassword() async {
    if (!_formKey.currentState!.validate()) return;
    final newPass = _newCtrl.text.trim();
    if (newPass != _confirmCtrl.text.trim()) {
      _toast('New password and confirm password do not match', AppColors.danger);
      return;
    }
    setState(() => _busy = true);
    try {
      final ok = await ref.read(authProvider.notifier).changePassword(
        currentPassword: _currentCtrl.text.trim(),
        newPassword: newPass,
      );
      if (!mounted) return;
      if (ok) {
        _toast('Password changed successfully', AppColors.success);
        context.pop();
      } else {
        setState(() => _busy = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('Failed: $e', AppColors.danger);
    }
  }

  void _toast(String msg, Color color) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _passwordField({
    required TextEditingController controller,
    required String label,
    required bool obscure,
    required VoidCallback onToggle,
    required String? Function(String?) validator,
    TextInputAction action = TextInputAction.next,
    VoidCallback? onSubmitted,
    FocusNode? focusNode,
  }) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      obscureText: obscure,
      textInputAction: action,
      onFieldSubmitted: onSubmitted != null ? (_) => onSubmitted() : null,
      validator: validator,
      style: const TextStyle(color: AppColors.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        filled: true,
        fillColor: AppColors.surface,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.danger, width: 1.5),
        ),
        suffixIcon: IconButton(
          icon: Icon(obscure ? Icons.visibility_off : Icons.visibility,
              size: 20, color: AppColors.textMuted),
          onPressed: onToggle,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final error = ref.watch(authProvider).error;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Change Password',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        centerTitle: false,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text('Update your parent account password.',
                  style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textMuted)),
              const SizedBox(height: 24),
              _passwordField(
                controller: _currentCtrl,
                focusNode: _currentFocus,
                label: 'Current password',
                obscure: _obscureCurrent,
                onToggle: () =>
                    setState(() => _obscureCurrent = !_obscureCurrent),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Enter your current password';
                  }
                  return null;
                },
                onSubmitted: () => _newFocus.requestFocus(),
              ),
              const SizedBox(height: 16),
              _passwordField(
                controller: _newCtrl,
                focusNode: _newFocus,
                label: 'New password (min 6 characters)',
                obscure: _obscureNew,
                onToggle: () => setState(() => _obscureNew = !_obscureNew),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Enter a new password';
                  }
                  if (v.trim().length < 6) {
                    return 'Password must be at least 6 characters';
                  }
                  return null;
                },
                onSubmitted: () => _confirmFocus.requestFocus(),
              ),
              const SizedBox(height: 16),
              _passwordField(
                controller: _confirmCtrl,
                focusNode: _confirmFocus,
                label: 'Confirm new password',
                obscure: _obscureConfirm,
                onToggle: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Confirm your new password';
                  }
                  if (v.trim() != _newCtrl.text.trim()) {
                    return 'Passwords do not match';
                  }
                  return null;
                },
                onSubmitted: _changePassword,
              ),
              if (error != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.danger.withOpacity(0.30)),
                  ),
                  child: Text(error,
                      style: const TextStyle(
                          color: AppColors.danger, fontSize: 13)),
                ),
              ],
              const SizedBox(height: 30),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _busy ? null : _changePassword,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.textOnPrimary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('Change Password',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(height: 16),
              Align(
                child: TextButton(
                  onPressed: _busy ? null : () => context.pop(),
                  child: const Text('Cancel',
                      style: TextStyle(
                          color: AppColors.textMuted, fontSize: 14)),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
