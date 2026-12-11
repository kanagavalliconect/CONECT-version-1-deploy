import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/theme_tokens.dart';
import 'admin_buttons.dart';
import 'admin_tokens.dart';

Future<bool> showAdminConfirmDialog(
    {required BuildContext context,
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    bool destructive = false,
    IconData? icon}) async {
  final t = ProviderScope.containerOf(context).read(themeTokensProvider);
  return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                  backgroundColor: t.surface,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AdminRadius.card),
                      side: BorderSide(color: t.border)),
                  title: Text(title, style: AdminText.sectionTitle(t)),
                  content: Text(message,
                      style: AdminText.caption(t).copyWith(fontSize: 14)),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(cancelLabel,
                            style: TextStyle(color: t.textMuted))),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: FilledButton.styleFrom(
                            backgroundColor: destructive ? t.danger : t.primary,
                            foregroundColor: t.textOnPrimary,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 14)),
                        child: Text(confirmLabel))
                  ])) ??
      false;
}

class AdminSnack {
  AdminSnack._();
  static void success(BuildContext c, String m) =>
      ScaffoldMessenger.of(c).showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: ProviderScope.containerOf(c)
              .read(themeTokensProvider)
              .textPrimary,
          content: Text(m,
              style: TextStyle(
                  color: ProviderScope.containerOf(c)
                      .read(themeTokensProvider)
                      .surface))));
  static void error(BuildContext c, String m) =>
      ScaffoldMessenger.of(c).showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor:
              ProviderScope.containerOf(c).read(themeTokensProvider).danger,
          content: Text(m, style: const TextStyle(color: Colors.white))));
}
