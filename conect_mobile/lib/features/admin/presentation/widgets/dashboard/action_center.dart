import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../data/models/dashboard_v3_models.dart';

class ActionCenter extends ConsumerWidget {
  final AlertCounts alerts;
  const ActionCenter({super.key, required this.alerts});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final cardBorder = Color.lerp(t.border, t.surface, 0.45) ?? t.border;
    final items = <_AlertItem>[];
    if (alerts.pendingReports > 0) {
      items.add(_AlertItem(
        title: '${alerts.pendingReports} feed reports pending',
        subtitle: 'Review reported posts',
        tone: t.warning,
        onTap: () => context.push('/admin/moderation'),
      ));
    }
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      children: items
          .map((a) => _Tile(t: t, item: a, cardBorder: cardBorder))
          .toList(),
    );
  }
}

class _AlertItem {
  final String title, subtitle;
  final Color tone;
  final VoidCallback onTap;
  _AlertItem({
    required this.title,
    required this.subtitle,
    required this.tone,
    required this.onTap,
  });
}

class _Tile extends StatelessWidget {
  final ThemeTokens t;
  final _AlertItem item;
  final Color cardBorder;
  const _Tile({required this.t, required this.item, required this.cardBorder});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: item.tone.withOpacity(0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(
              width: 6,
              height: 36,
              decoration: BoxDecoration(
                color: item.tone,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: t.textPrimary)),
                  Text(item.subtitle,
                      style: TextStyle(fontSize: 11, color: t.textMuted)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: t.textMuted, size: 18),
          ]),
        ),
      ),
    );
  }
}
