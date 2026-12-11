import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/theme_tokens.dart';
import 'admin_tokens.dart';

class AdminStatusBadge extends ConsumerWidget {
  final String label;
  final AdminTone tone;
  final bool showDot;
  const AdminStatusBadge(
      {super.key,
      required this.label,
      this.tone = AdminTone.neutral,
      this.showDot = true});

  factory AdminStatusBadge.fromStatus(String status, {Key? key}) {
    final s = status.trim().toLowerCase();
    AdminTone tone;
    if (const {
      'active',
      'paid',
      'approved',
      'present',
      'published',
      'completed',
      'verified',
      'resolved'
    }.contains(s)) {
      tone = AdminTone.success;
    } else if (const {
      'pending',
      'late',
      'scheduled',
      'partial',
      'draft',
      'in_review',
      'in review',
      'upcoming'
    }.contains(s)) {
      tone = AdminTone.warning;
    } else if (const {
      'rejected',
      'absent',
      'overdue',
      'failed',
      'blocked',
      'reported',
      'expired'
    }.contains(s)) {
      tone = AdminTone.danger;
    } else if (const {
      'transferred',
      'graduated',
      'on_leave',
      'leave',
      'on leave'
    }.contains(s)) {
      tone = AdminTone.info;
    } else {
      tone = AdminTone.neutral;
    }
    final pretty = status.isEmpty
        ? '-'
        : status[0].toUpperCase() +
            status.substring(1).replaceAll('_', ' ').toLowerCase();
    return AdminStatusBadge(key: key, label: pretty, tone: tone);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final c = tone.color(t);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: tone.tint(t),
          borderRadius: BorderRadius.circular(AdminRadius.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (showDot) ...[
          Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 6)
        ],
        Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AdminText.badge.copyWith(color: c))),
      ]),
    );
  }
}
