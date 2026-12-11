import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/theme_tokens.dart';
import 'admin_states.dart';
import 'admin_tokens.dart';

typedef AdminCellBuilder<T> = Widget Function(BuildContext context, T row);

class AdminColumn<T> {
  final String label;
  final AdminCellBuilder<T> cell;
  final int flex;
  final Alignment alignment;

  const AdminColumn({
    required this.label,
    required this.cell,
    this.flex = 1,
    this.alignment = Alignment.centerLeft,
  });
}

class AdminRowAction<T> {
  final String label;
  final IconData icon;
  final void Function(T row) onTap;
  final bool destructive;

  const AdminRowAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.destructive = false,
  });
}

class AdminCellText extends ConsumerWidget {
  final String text;
  AdminCellText(this.text, {super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return Text(
      text.isEmpty ? '-' : text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AdminText.body(t),
    );
  }
}

class AdminPersonCell extends ConsumerWidget {
  final String name;
  final String? subtitle;
  final String? photoUrl;

  const AdminPersonCell({
    super.key,
    required this.name,
    this.subtitle,
    this.photoUrl,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: t.primary.withOpacity(0.12),
          backgroundImage: hasPhoto ? NetworkImage(photoUrl!) : null,
          child: hasPhoto
              ? null
              : Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: TextStyle(
                      color: t.primary,
                      fontWeight: FontWeight.w600,
                      fontSize: 14),
                ),
        ),
        const SizedBox(width: AdminSpacing.md),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AdminText.bodyStrong(t)),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AdminText.caption(t).copyWith(fontSize: 12)),
            ],
          ),
        ),
      ],
    );
  }
}

class AdminDataTable<T> extends ConsumerWidget {
  final List<AdminColumn<T>> columns;
  final List<T> rows;
  final List<AdminRowAction<T>> actions;
  final void Function(T row)? onRowTap;

  final bool loading;
  final int page;
  final int pageSize;
  final int? totalCount;
  final ValueChanged<int>? onPageChanged;

  final String emptyTitle;
  final String emptySubtitle;
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;

  const AdminDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.actions = const [],
    this.onRowTap,
    this.loading = false,
    this.page = 0,
    this.pageSize = 10,
    this.totalCount,
    this.onPageChanged,
    this.emptyTitle = 'No records found',
    this.emptySubtitle = 'Try changing your filters.',
    this.emptyActionLabel,
    this.onEmptyAction,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AdminRadius.card),
        border: Border.all(color: t.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(builder: (context, c) {
        final mobile = c.maxWidth < AdminBreakpoints.mobile;
        if (loading) return const AdminSkeletonList();
        if (rows.isEmpty) {
          return AdminEmptyState(
            title: emptyTitle,
            subtitle: emptySubtitle,
            actionLabel: emptyActionLabel,
            onAction: onEmptyAction,
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (mobile) _mobile(context, t) else _desktop(context, t),
            if (onPageChanged != null || totalCount != null) _footer(t),
          ],
        );
      }),
    );
  }

  Widget _desktop(BuildContext context, ThemeTokens t) {
    return Column(
      children: [
        Container(
          height: AdminSizes.tableHeaderHeight,
          color: t.surfaceAlt,
          padding: const EdgeInsets.symmetric(horizontal: AdminSpacing.lg),
          child: Row(
            children: [
              for (final col in columns)
                Expanded(
                  flex: col.flex,
                  child: Align(
                    alignment: col.alignment,
                    child: Text(col.label, style: AdminText.tableHeader(t)),
                  ),
                ),
              if (actions.isNotEmpty) const SizedBox(width: 48),
            ],
          ),
        ),
        for (final r in rows)
          InkWell(
            onTap: onRowTap == null ? null : () => onRowTap!(r),
            child: Container(
              height: AdminSizes.tableRowHeight,
              padding: const EdgeInsets.symmetric(horizontal: AdminSpacing.lg),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: t.border)),
              ),
              child: Row(
                children: [
                  for (final col in columns)
                    Expanded(
                      flex: col.flex,
                      child: Padding(
                        padding: const EdgeInsets.only(right: AdminSpacing.md),
                        child: Align(
                          alignment: col.alignment,
                          child: col.cell(context, r),
                        ),
                      ),
                    ),
                  if (actions.isNotEmpty)
                    SizedBox(
                      width: 48,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _menu(context, t, r),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _mobile(BuildContext context, ThemeTokens t) {
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++)
          Container(
            decoration: BoxDecoration(
              border: i == 0 ? null : Border(top: BorderSide(color: t.border)),
            ),
            child: InkWell(
              onTap: onRowTap == null ? null : () => onRowTap!(rows[i]),
              child: Padding(
                padding: const EdgeInsets.all(AdminSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: columns.first.cell(context, rows[i])),
                        if (actions.isNotEmpty) _menu(context, t, rows[i]),
                      ],
                    ),
                    const SizedBox(height: AdminSpacing.md),
                    for (final col in columns.skip(1))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 100,
                              child: Text(
                                col.label,
                                style:
                                    AdminText.caption(t).copyWith(fontSize: 12),
                              ),
                            ),
                            Expanded(child: col.cell(context, rows[i])),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _menu(BuildContext context, ThemeTokens t, T row) {
    if (actions.isEmpty) return const SizedBox(width: 40);
    return PopupMenuButton<int>(
      icon: Icon(Icons.more_vert, size: AdminSizes.icon, color: t.textMuted),
      color: t.surface,
      onSelected: (i) => actions[i].onTap(row),
      itemBuilder: (_) => [
        for (var i = 0; i < actions.length; i++)
          PopupMenuItem<int>(
            value: i,
            child: Row(
              children: [
                Icon(
                  actions[i].icon,
                  size: 18,
                  color: actions[i].destructive ? t.danger : t.textPrimary,
                ),
                const SizedBox(width: AdminSpacing.md),
                Text(
                  actions[i].label,
                  style: TextStyle(
                    fontSize: 14,
                    color: actions[i].destructive ? t.danger : t.textPrimary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _footer(ThemeTokens t) {
    final total = totalCount ?? rows.length;
    final start = total == 0 ? 0 : page * pageSize + 1;
    final end = math.min(start + rows.length - 1, total);
    final pages = math.max(1, (total / pageSize).ceil());

    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AdminSpacing.lg, vertical: AdminSpacing.sm),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // ✅ Proper middle dot · (UTF-8) instead of Â·
          Text('Showing $start–$end of $total', style: AdminText.caption(t)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: page > 0 && onPageChanged != null
                    ? () => onPageChanged!(page - 1)
                    : null,
              ),
              // ✅ Proper middle dot · instead of Â·
              Text('Page ${page + 1} of $pages · $total total',
                  style: AdminText.caption(t)),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: page + 1 < pages && onPageChanged != null
                    ? () => onPageChanged!(page + 1)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
