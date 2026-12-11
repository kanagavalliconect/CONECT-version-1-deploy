import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/theme_tokens.dart';

class AdminPlaceholderPage extends ConsumerWidget {
  final String title;
  const AdminPlaceholderPage({super.key, required this.title});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.construction, size: 48, color: t.textMuted),
          const SizedBox(height: 12),
          Text(title,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: t.textPrimary)),
          const SizedBox(height: 6),
          Text('Coming in next drop', style: TextStyle(color: t.textMuted)),
        ],
      ),
    );
  }
}
