import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/auth_provider.dart';
import 'gsi_button_stub.dart' if (dart.library.html) 'gsi_button_web.dart';

/// "Continue with Google".
///
/// Web: renders the official Google Identity Services button via
/// `GoogleSignInPlugin.renderButton()` and reads the ID token directly from the
/// platform user stream (the deprecated `signIn()` can't return an idToken).
/// Android/iOS: uses the standard `signIn()` flow.
///
/// On success the user enters the public panel (`/public/home`).
class GoogleSignInButton extends ConsumerStatefulWidget {
  const GoogleSignInButton({super.key});

  @override
  ConsumerState<GoogleSignInButton> createState() =>
      _GoogleSignInButtonState();
}

class _GoogleSignInButtonState extends ConsumerState<GoogleSignInButton> {
  StreamSubscription? _sub;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb && AppConfig.isGoogleConfigured) {
      initGsiWeb(AppConfig.googleClientId);
      _sub = listenGsiWeb(_onWebIdToken);
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _onWebIdToken(String idToken) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final ok = await ref
          .read(authProvider.notifier)
          .googleLoginWithToken(idToken);
      if (!mounted) return;
      if (ok) {
        context.go('/public/home');
      } else {
        _toast(_clean(ref.read(authProvider).error));
      }
    } catch (e) {
      _toast('Google sign-in failed. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runNative() async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await ref.read(authProvider.notifier).googleLogin();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      context.go('/public/home');
    } else {
      _toast(_clean(ref.read(authProvider).error));
    }
  }

  String _clean(String? e) =>
      (e ?? 'Google sign-in failed')
          .replaceFirst('Exception: ', '')
          .replaceFirst('DioException: ', '');

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
      ));
  }

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.isGoogleConfigured) {
      return SizedBox(
        height: 50,
        child: OutlinedButton.icon(
          onPressed: null,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.textMuted,
            side: const BorderSide(color: AppColors.border),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.g_mobiledata_rounded,
              size: 22, color: AppColors.textMuted),
          label: const Text(
            'Google sign-in not configured',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    // Web: official GSI-rendered button (yields a reliable idToken).
    if (kIsWeb) {
      return buildGsiWebButton(_busy);
    }

    // Android/iOS: custom button.
    return SizedBox(
      height: 50,
      child: OutlinedButton.icon(
        onPressed: _busy ? null : _runNative,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AppColors.primary),
              )
            : Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Icon(Icons.g_mobiledata_rounded,
                    size: 22, color: AppColors.primary),
              ),
        label: const Text(
          'Continue with Google',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}