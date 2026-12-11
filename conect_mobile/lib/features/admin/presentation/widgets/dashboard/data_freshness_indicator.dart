import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/theme/theme_tokens.dart';

class DataFreshnessIndicator extends ConsumerWidget {
  final DateTime? generatedAt;
  final VoidCallback onRefresh;
  const DataFreshnessIndicator(
      {super.key, required this.generatedAt, required this.onRefresh});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final label = generatedAt == null
        ? 'Never'
        : '${generatedAt!.hour.toString().padLeft(2, '0')}:${generatedAt!.minute.toString().padLeft(2, '0')}:${generatedAt!.second.toString().padLeft(2, '0')}';
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: t.success, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Text('Updated $label',
          style: TextStyle(fontSize: 10, color: t.textMuted)),
      const SizedBox(width: 8),
      InkWell(
          onTap: onRefresh,
          child: Icon(Icons.refresh, size: 14, color: t.primary)),
    ]);
  }
}
