import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/theme_tokens.dart';
import 'admin_tokens.dart';

enum AdminButtonVariant { primary, secondary, danger }

class AdminButton extends ConsumerWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final AdminButtonVariant variant;
  final bool loading;
  final bool expand;

  AdminButton(
      {super.key,
      required this.label,
      this.icon,
      this.onPressed,
      this.variant = AdminButtonVariant.primary,
      this.loading = false,
      this.expand = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final isSecondary = variant == AdminButtonVariant.secondary;
    final bg = variant == AdminButtonVariant.danger ? t.danger : t.primary;
    final fg = isSecondary
        ? t.textPrimary
        : (variant == AdminButtonVariant.danger
            ? Colors.white
            : t.textOnPrimary);
    final child = loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg))
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
                if (icon != null) ...[
                  Icon(icon, size: 18),
                  const SizedBox(width: AdminSpacing.sm)
                ],
                Flexible(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AdminText.button)),
              ]);
    final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AdminRadius.control));
    final size = Size(expand ? double.infinity : 0, AdminSizes.buttonHeight);
    const padding = EdgeInsets.symmetric(horizontal: AdminSpacing.xl);
    final action = loading ? null : onPressed;
    if (isSecondary) {
      return OutlinedButton(
          onPressed: action,
          style: OutlinedButton.styleFrom(
              foregroundColor: fg,
              minimumSize: size,
              padding: padding,
              shape: shape,
              side: BorderSide(color: t.border)),
          child: child);
    }
    return FilledButton(
        onPressed: action,
        style: FilledButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            minimumSize: size,
            padding: padding,
            shape: shape,
            elevation: 0),
        child: child);
  }
}
