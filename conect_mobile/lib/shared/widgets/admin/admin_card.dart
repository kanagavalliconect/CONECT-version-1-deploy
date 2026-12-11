import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/theme_tokens.dart';
import 'admin_tokens.dart';

class AdminCard extends ConsumerWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  const AdminCard(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(AdminSpacing.xl),
      this.onTap});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return Material(
      color: t.surface,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AdminRadius.card),
          side: BorderSide(color: t.border)),
      clipBehavior: Clip.antiAlias,
      child:
          InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

class AdminSectionCard extends ConsumerWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;
  const AdminSectionCard(
      {super.key,
      required this.title,
      required this.child,
      this.subtitle,
      this.trailing,
      this.padding = const EdgeInsets.all(AdminSpacing.xl)});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return AdminCard(
        padding: padding,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AdminText.sectionTitle(t)),
                      if (subtitle != null) ...[
                        const SizedBox(height: AdminSpacing.xs),
                        Text(subtitle!, style: AdminText.caption(t))
                      ],
                    ])),
                if (trailing != null) trailing!,
              ]),
              const SizedBox(height: AdminSpacing.lg),
              child,
            ]));
  }
}
