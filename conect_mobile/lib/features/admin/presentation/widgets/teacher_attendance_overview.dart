import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../providers/attendance_provider.dart';

class TeacherAttendanceOverview extends ConsumerWidget {
  const TeacherAttendanceOverview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final today = DateTime.now();
    final async = ref.watch(teacherRecordsProvider(
      TeacherAttendanceFilter(date: today),
    ));

    return async.when(
      loading: () => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: t.border),
        ),
        child: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: t.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text('Could not load teacher attendance: $error',
                  style: TextStyle(color: t.danger)),
            ),
            IconButton(
              tooltip: 'Retry',
              onPressed: () => ref.invalidate(teacherRecordsProvider(
                TeacherAttendanceFilter(date: today),
              )),
              icon: Icon(Icons.refresh_rounded, color: t.primary),
            ),
          ],
        ),
      ),
      data: (data) {
        final stats = data['stats'] is Map
            ? Map<String, dynamic>.from(data['stats'] as Map)
            : <String, dynamic>{};
        final items = (data['items'] as List? ?? [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        final limitedItems = items.take(6).toList();

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: t.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Today · ${_dateLabel(today)}',
                        style: TextStyle(
                            color: t.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
                  TextButton.icon(
                    onPressed: () => context.push('/admin/attendance/teachers'),
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text('View all & filter'),
                    style: TextButton.styleFrom(foregroundColor: t.primary),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  _countTile(t, 'Present', _count(stats, 'present'), t.success),
                  _countTile(t, 'Absent', _count(stats, 'absent'), t.danger),
                  _countTile(t, 'Late', _count(stats, 'late'), t.warning),
                  _countTile(
                      t, 'Unmarked', _count(stats, 'unmarked'), t.textSecondary),
                ],
              ),
              const SizedBox(height: 8),
              if (limitedItems.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Center(
                    child: Text('No active teachers found for this school.',
                        style: TextStyle(color: t.textSecondary)),
                  ),
                )
              else
                ...limitedItems.map((item) => _teacherLine(t, item)),
              if (items.length > limitedItems.length)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () =>
                        context.push('/admin/attendance/teachers'),
                    child: Text('See all ${items.length} teachers'),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  static int _count(Map<String, dynamic> stats, String key) =>
      (stats[key] as num?)?.toInt() ?? 0;

  static String _dateLabel(DateTime date) =>
      '${date.day}/${date.month}/${date.year}';

  Widget _countTile(ThemeTokens t, String label, int count, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Column(
          children: [
            Text('$count',
                style: TextStyle(
                    color: color, fontSize: 17, fontWeight: FontWeight.w900)),
            const SizedBox(height: 2),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.textSecondary, fontSize: 9.5)),
          ],
        ),
      ),
    );
  }

  Widget _teacherLine(ThemeTokens t, Map<String, dynamic> item) {
    final teacher = item['teacher'] is Map
        ? Map<String, dynamic>.from(item['teacher'] as Map)
        : <String, dynamic>{};
    final name = teacher['name']?.toString() ?? 'Teacher';
    final status = item['status']?.toString() ?? 'UNMARKED';
    final color = switch (status) {
      'PRESENT' => t.success,
      'ABSENT' => t.danger,
      'LATE' => t.warning,
      _ => t.textSecondary,
    };
    final checkIn = DateTime.tryParse(item['checkIn']?.toString() ?? '')?.toLocal();
    final checkOut = DateTime.tryParse(item['checkOut']?.toString() ?? '')?.toLocal();
    String clockLabel(DateTime value) =>
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
    final checkInLabel = checkIn == null ? 'In —' : 'In ${clockLabel(checkIn)}';
    final checkOutLabel = checkOut != null
        ? 'Out ${clockLabel(checkOut)}'
        : (status == 'PRESENT' || status == 'LATE')
            ? 'Out pending'
            : 'Out —';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: color.withValues(alpha: .1),
            foregroundColor: color,
            child: Text(
              name.trim().isEmpty ? 'T' : name.trim()[0].toUpperCase(),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700)),
                Text(
                  '${teacher['department'] ?? 'Unassigned'}  ·  $checkInLabel  ·  $checkOutLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.textSecondary, fontSize: 10.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: color.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(status,
                style: TextStyle(
                    color: color, fontSize: 9.5, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
