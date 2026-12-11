import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/theme_tokens.dart';
import 'admin_buttons.dart';
import 'admin_card.dart';
import 'admin_status_badge.dart';
import 'admin_tokens.dart';

class AdminInfoItem {
  final IconData icon;
  final String label;
  final String value;
  const AdminInfoItem(this.icon, this.label, this.value);
}

class AdminProfileHeader extends ConsumerWidget {
  final String name;
  final String identifier;
  final String? photoUrl;
  final String statusLabel;
  final AdminTone statusTone;
  final List<AdminInfoItem> info;
  final VoidCallback? onEdit;
  final List<Widget> extraActions;
  const AdminProfileHeader(
      {super.key,
      required this.name,
      required this.identifier,
      this.photoUrl,
      required this.statusLabel,
      this.statusTone = AdminTone.success,
      this.info = const [],
      this.onEdit,
      this.extraActions = const []});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;
    return AdminCard(child: LayoutBuilder(builder: (context, c) {
      final mobile = c.maxWidth < AdminBreakpoints.mobile;
      final avatar = CircleAvatar(
          radius: mobile ? 32 : 40,
          backgroundColor: t.primary.withOpacity(0.12),
          backgroundImage: hasPhoto ? NetworkImage(photoUrl!) : null,
          child: hasPhoto
              ? null
              : Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: TextStyle(
                      color: t.primary,
                      fontSize: mobile ? 24 : 30,
                      fontWeight: FontWeight.w600)));
      final identity =
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AdminText.pageTitle(t, compact: true)),
        const SizedBox(height: AdminSpacing.xs),
        Text(identifier, style: AdminText.caption(t)),
        const SizedBox(height: AdminSpacing.sm),
        AdminStatusBadge(label: statusLabel, tone: statusTone)
      ]);
      final actions = <Widget>[
        ...extraActions,
        if (onEdit != null)
          AdminButton(
              label: 'Edit',
              icon: Icons.edit_outlined,
              variant: AdminButtonVariant.secondary,
              onPressed: onEdit,
              expand: mobile)
      ];
      final infoGrid = info.isEmpty
          ? null
          : Wrap(
              spacing: AdminSpacing.xxl,
              runSpacing: AdminSpacing.md,
              children: [
                  for (final i in info)
                    SizedBox(
                        width: mobile ? c.maxWidth : 220,
                        child: Row(children: [
                          Icon(i.icon,
                              size: AdminSizes.icon, color: t.textMuted),
                          const SizedBox(width: AdminSpacing.md),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(i.label,
                                    style: AdminText.caption(t)
                                        .copyWith(fontSize: 12)),
                                Text(i.value.isEmpty ? '-' : i.value,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AdminText.bodyStrong(t))
                              ]))
                        ]))
                ]);
      if (mobile)
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            avatar,
            const SizedBox(width: AdminSpacing.lg),
            Expanded(child: identity)
          ]),
          if (infoGrid != null) ...[
            const SizedBox(height: AdminSpacing.lg),
            Divider(height: 1, color: t.border),
            const SizedBox(height: AdminSpacing.lg),
            infoGrid
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: AdminSpacing.lg),
            for (final a in actions) ...[
              a,
              const SizedBox(height: AdminSpacing.sm)
            ]
          ]
        ]);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          avatar,
          const SizedBox(width: AdminSpacing.xl),
          Expanded(child: identity),
          if (actions.isNotEmpty)
            Wrap(spacing: AdminSpacing.md, children: actions)
        ]),
        if (infoGrid != null) ...[
          const SizedBox(height: AdminSpacing.xl),
          Divider(height: 1, color: t.border),
          const SizedBox(height: AdminSpacing.xl),
          infoGrid
        ]
      ]);
    }));
  }
}
