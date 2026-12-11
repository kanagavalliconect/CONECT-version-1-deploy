import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/theme_tokens.dart';
import 'admin_card.dart';
import 'admin_tokens.dart';

enum AdminTrendDirection { up, down, flat }

class AdminTrend {
  final String label;
  final AdminTrendDirection direction;
  final bool invert;
  const AdminTrend(this.label,
      {this.direction = AdminTrendDirection.flat, this.invert = false});
}

class AdminStatCard extends ConsumerWidget {
  final String title;
  final String value;
  final IconData icon;
  final String? supportingText;
  final AdminTrend? trend;
  final AdminTone tone;
  final VoidCallback? onTap;
  AdminStatCard(
      {super.key,
      required this.title,
      required this.value,
      required this.icon,
      this.supportingText,
      this.trend,
      this.tone = AdminTone.primary,
      this.onTap});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final c = tone.color(t);
    return SizedBox(
        height: AdminSizes.statCardHeight,
        child: AdminCard(
            padding: const EdgeInsets.all(AdminSpacing.lg),
            onTap: onTap,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                        color: tone.tint(t),
                        borderRadius:
                            BorderRadius.circular(AdminRadius.control)),
                    child: Icon(icon, size: AdminSizes.icon, color: c)),
                const SizedBox(width: AdminSpacing.md),
                Expanded(
                    child: Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            AdminText.label(t).copyWith(color: t.textMuted))),
                if (trend != null) _TrendChip(trend: trend!),
              ]),
              const Spacer(),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value, style: AdminText.metric(t))),
              const SizedBox(height: AdminSpacing.xs),
              Text(supportingText ?? ' ',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AdminText.caption(t).copyWith(fontSize: 12)),
            ])));
  }
}

class _TrendChip extends ConsumerWidget {
  final AdminTrend trend;
  const _TrendChip({required this.trend});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    AdminTone tone;
    IconData? icon;
    switch (trend.direction) {
      case AdminTrendDirection.up:
        tone = trend.invert ? AdminTone.danger : AdminTone.success;
        icon = Icons.arrow_upward;
        break;
      case AdminTrendDirection.down:
        tone = trend.invert ? AdminTone.success : AdminTone.danger;
        icon = Icons.arrow_downward;
        break;
      case AdminTrendDirection.flat:
        tone = AdminTone.neutral;
        icon = null;
        break;
    }
    final c = tone.color(t);
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: tone.tint(t),
            borderRadius: BorderRadius.circular(AdminRadius.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) Icon(icon, size: 12, color: c),
          if (icon != null) const SizedBox(width: 2),
          Text(trend.label, style: AdminText.badge.copyWith(color: c)),
        ]));
  }
}

class AdminStatGrid extends StatelessWidget {
  final List<Widget> children;
  final int desktopColumns;
  final int tabletColumns;
  final int mobileColumns;
  const AdminStatGrid(
      {super.key,
      required this.children,
      this.desktopColumns = 4,
      this.tabletColumns = 2,
      this.mobileColumns = 1});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final cols = AdminLayout.columns(MediaQuery.sizeOf(context).width,
                desktop: desktopColumns,
                tablet: tabletColumns,
                mobile: mobileColumns)
            .clamp(1, children.isEmpty ? 1 : children.length);
        const gap = AdminSpacing.lg;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final ch in children) SizedBox(width: w, child: ch)
        ]);
      });
}
