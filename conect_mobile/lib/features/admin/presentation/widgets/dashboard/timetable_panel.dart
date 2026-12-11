import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../../../../shared/widgets/admin/admin_ui.dart';
import '../../providers/charts_provider.dart';

class TimetablePanel extends ConsumerWidget {
  const TimetablePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(operationsPanelProvider);
    return async.when(
      loading: () => const Padding(
          padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
      error: (e, _) => Padding(
          padding: const EdgeInsets.all(16),
          child: Text('$e', style: TextStyle(color: t.danger))),
      data: (ops) => Container(
        padding: const EdgeInsets.all(AdminSpacing.lg),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(AdminRadius.card),
          border: Border.all(color: t.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.schedule_rounded, color: t.primary, size: 18),
            const SizedBox(width: 8),
            Text('Today\'s Schedule', style: AdminText.bodyStrong(t)),
            const Spacer(),
            if (ops.unassignedPeriods > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: t.warning.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6)),
                child: Text('${ops.unassignedPeriods} unassigned',
                    style: TextStyle(
                        fontSize: 10,
                        color: t.warning,
                        fontWeight: FontWeight.w800)),
              ),
          ]),
          const SizedBox(height: 10),
          if (ops.timetable.isEmpty)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('No periods scheduled for today',
                    style: AdminText.caption(t)))
          else
            ...ops.timetable.take(8).map((row) => InkWell(
                  onTap: () => context.push('/admin/timetable'),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: row.inProgress
                          ? t.primary.withOpacity(0.08)
                          : t.surfaceAlt,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: row.inProgress
                              ? t.primary.withOpacity(0.4)
                              : t.border),
                    ),
                    child: Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: t.primary.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6)),
                        child: Text('P${row.period}',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: t.primary)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text('${row.subject} · ${row.classLabel}',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: t.textPrimary)),
                            Text(
                                '${row.startTime}–${row.endTime} · ${row.teacherName ?? "Unassigned"}',
                                style: TextStyle(
                                    fontSize: 10, color: t.textMuted)),
                          ])),
                      if (row.inProgress)
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                                color: t.success,
                                borderRadius: BorderRadius.circular(4)),
                            child: const Text('LIVE',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w800))),
                    ]),
                  ),
                )),
          if (ops.classesWithoutTeacher.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Classes without teacher',
                style: AdminText.caption(t).copyWith(color: t.danger)),
            const SizedBox(height: 4),
            Text(ops.classesWithoutTeacher.map((c) => c['label']).join(', '),
                style: AdminText.caption(t)),
          ],
        ]),
      ),
    );
  }
}
