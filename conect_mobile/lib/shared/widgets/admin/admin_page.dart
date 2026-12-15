import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/theme_tokens.dart';
import 'admin_buttons.dart';
import 'admin_tokens.dart';

class AdminCrumb {
  final String label;
  final String? route;
  const AdminCrumb(this.label, {this.route});
}

class AdminAction {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  const AdminAction({required this.label, this.icon, this.onPressed});
}

class AdminPageHeader extends ConsumerWidget {
  final String title;
  final String? subtitle;
  final List<AdminCrumb> breadcrumbs;
  final bool includeHome;
  final AdminAction? primaryAction;
  final List<AdminAction> secondaryActions;
  const AdminPageHeader(
      {super.key,
      required this.title,
      this.subtitle,
      this.breadcrumbs = const [],
      this.includeHome = true,
      this.primaryAction,
      this.secondaryActions = const []});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final crumbs = <AdminCrumb>[
      if (includeHome && breadcrumbs.isNotEmpty)
        const AdminCrumb('Dashboard', route: '/admin/home'),
      ...breadcrumbs
    ];
    final actions = <Widget>[
      for (final a in secondaryActions)
        AdminButton(
            label: a.label,
            icon: a.icon,
            onPressed: a.onPressed,
            variant: AdminButtonVariant.secondary),
      if (primaryAction != null)
        AdminButton(
            label: primaryAction!.label,
            icon: primaryAction!.icon ?? Icons.add,
            onPressed: primaryAction!.onPressed),
    ];
    return LayoutBuilder(builder: (context, c) {
      final mobile = c.maxWidth < AdminBreakpoints.mobile;
      final titleBlock =
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (crumbs.length > 1) ...[
          _Crumbs(crumbs: crumbs),
          const SizedBox(height: AdminSpacing.sm)
        ],
        Text(title, style: AdminText.pageTitle(t, compact: mobile)),
        if (subtitle != null) ...[
          const SizedBox(height: AdminSpacing.xs),
          Text(subtitle!, style: AdminText.caption(t).copyWith(fontSize: 14))
        ],
      ]);
      if (actions.isEmpty) return titleBlock;
      if (mobile)
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          titleBlock,
          const SizedBox(height: AdminSpacing.lg),
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(height: AdminSpacing.sm),
            SizedBox(width: double.infinity, child: actions[i])
          ]
        ]);
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: titleBlock),
        const SizedBox(width: AdminSpacing.lg),
        Wrap(
            spacing: AdminSpacing.md,
            runSpacing: AdminSpacing.sm,
            children: actions)
      ]);
    });
  }
}

class _Crumbs extends ConsumerWidget {
  final List<AdminCrumb> crumbs;
  const _Crumbs({required this.crumbs});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final children = <Widget>[];
    for (var i = 0; i < crumbs.length; i++) {
      final crumb = crumbs[i];
      final isLast = i == crumbs.length - 1;
      final clickable = crumb.route != null && !isLast;
      children.add(InkWell(
          onTap: clickable ? () => context.go(crumb.route!) : null,
          child: Text(crumb.label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: isLast ? FontWeight.w500 : FontWeight.w400,
                  color: isLast ? t.textPrimary : t.textMuted))));
      if (!isLast)
        children.add(Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Icon(Icons.chevron_right, size: 16, color: t.textMuted)));
    }
    return Wrap(
        crossAxisAlignment: WrapCrossAlignment.center, children: children);
  }
}

class AdminPage extends ConsumerWidget {
  final Widget? header;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final bool showScrollbar;

  const AdminPage({
    super.key,
    this.header,
    required this.children,
    this.onRefresh,
    this.showScrollbar = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pad = AdminLayout.pagePadding(
      MediaQuery.sizeOf(context).width,
    );

    final blocks = <Widget>[
      if (header != null) header!,
      for (final c in children) ...[
        const SizedBox(height: AdminSpacing.xxl),
        c,
      ],
    ];

    final scroll = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        pad,
        AdminSpacing.xxl,
        pad,
        AdminSpacing.xxxl,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AdminSizes.maxContentWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: blocks,
          ),
        ),
      ),
    );

    final scrollable = showScrollbar
        ? Scrollbar(thumbVisibility: true, child: scroll)
        : scroll;

    final content = Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: onRefresh == null
          ? scrollable
          : RefreshIndicator(
              onRefresh: onRefresh!,
              child: scrollable,
            ),
    );

    return content;
  }
}
