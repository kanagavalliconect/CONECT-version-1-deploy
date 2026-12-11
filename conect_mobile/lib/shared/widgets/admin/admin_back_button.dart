import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/theme_tokens.dart';

class AdminBackButton extends ConsumerWidget {
  final VoidCallback? onPressed;
  final String? fallbackRoute;

  const AdminBackButton({super.key, this.onPressed, this.fallbackRoute});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return IconButton(
      tooltip: 'Back',
      onPressed: onPressed ??
          () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(fallbackRoute ?? '/admin/home');
            }
          },
      icon: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: t.surface.withOpacity(0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.arrow_back_rounded,
          size: 18,
          color: Colors.white,
        ),
      ),
    );
  }
}
