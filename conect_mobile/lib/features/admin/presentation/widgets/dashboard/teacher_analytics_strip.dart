import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../data/models/dashboard_v3_models.dart';

class TeacherAnalyticsStrip extends ConsumerWidget {
  final TeachersSummary summary;
  const TeacherAnalyticsStrip({super.key, required this.summary});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final cardBorder = Color.lerp(t.border, t.surface, 0.45) ?? t.border;
    final stats = [
      ('Absent', '${summary.absent}', t.danger),
      ('On Leave', '${summary.onLeave}', t.warning),
      ('Class Teachers', '${summary.classTeachers}', t.secondary),
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.school_outlined, color: t.primary, size: 18),
            const SizedBox(width: 8),
            Text('Teacher Attendance',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: t.textPrimary)),
            const Spacer(),
            TextButton(
              onPressed: () => context.push('/admin/teachers'),
              child: Text('View all',
                  style: TextStyle(fontSize: 11, color: t.primary)),
            ),
          ]),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: stats.map((s) {
                return Container(
                  width: 100,
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: s.$3.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.$2,
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: s.$3)),
                      Text(s.$1,
                          style: TextStyle(
                              fontSize: 10.5,
                              color: t.textMuted,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
