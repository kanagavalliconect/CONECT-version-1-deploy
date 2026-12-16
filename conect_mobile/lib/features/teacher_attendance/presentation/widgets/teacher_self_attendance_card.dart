import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../providers/teacher_attendance_providers.dart';

class TeacherSelfAttendanceCard extends ConsumerWidget {
  const TeacherSelfAttendanceCard({super.key});

  String _dateLabel(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (date == null) return 'Today';
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final attendance = ref.watch(teacherSelfAttendanceProvider);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .035),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: attendance.when(
        loading: () => const SizedBox(
          height: 78,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (error, _) => Row(
          children: [
            Expanded(child: Text('Unable to load attendance: $error')),
            IconButton(
              tooltip: 'Retry',
              onPressed: () => ref.invalidate(teacherSelfAttendanceProvider),
              icon: Icon(Icons.refresh_rounded, color: t.primary),
            ),
          ],
        ),
        data: (data) {
          final records = (data['records'] as List? ?? [])
              .whereType<Map>()
              .map((record) => Map<String, dynamic>.from(record))
              .toList();
          String sessionStatus(String session) {
            for (final item in records) {
              if (item['session']?.toString().toUpperCase() == session) {
                return item['status']?.toString().toUpperCase() ?? 'PENDING';
              }
            }
            return 'PENDING';
          }

          final record = data['record'] is Map
              ? Map<String, dynamic>.from(data['record'] as Map)
              : null;
          final summary = data['attendanceSummary'] is Map
              ? Map<String, dynamic>.from(data['attendanceSummary'] as Map)
              : <String, dynamic>{};
          final status = record?['status']?.toString().toUpperCase();
          final statusColor = switch (status) {
            'ABSENT' => t.danger,
            'LATE' => t.warning,
            'LEAVE' => t.textSecondary,
            'PRESENT' => t.success,
            _ => t.textSecondary,
          };
          final percent =
              ((summary['percentage'] as num?)?.toDouble() ?? 0).clamp(0, 100);
          final total = (summary['totalWorkingDays'] as num?)?.toInt() ?? 0;
          final present = (summary['presentDays'] as num?)?.toInt() ?? 0;
          final late = (summary['lateDays'] as num?)?.toInt() ?? 0;
          final absent = (summary['absentDays'] as num?)?.toInt() ?? 0;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: t.primary.withValues(alpha: .08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.fact_check_outlined, color: t.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My attendance',
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Today · ${_dateLabel(data['date'])}',
                          style:
                              TextStyle(color: t.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      status == null || status.isEmpty ? 'PENDING' : status,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh attendance',
                    visualDensity: VisualDensity.compact,
                    onPressed: () =>
                        ref.invalidate(teacherSelfAttendanceProvider),
                    icon: Icon(Icons.refresh_rounded, color: t.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _sessionStatus(t, 'Morning', sessionStatus('MORNING')),
                  _sessionStatus(t, 'Evening', sessionStatus('EVENING')),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'The school administrator records each session separately.',
                style: TextStyle(color: t.textPrimary, fontSize: 13),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Attendance percentage',
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${percent.toStringAsFixed(0)}%',
                    style: TextStyle(
                      color: t.primary,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : percent / 100,
                  minHeight: 8,
                  backgroundColor: t.primary.withValues(alpha: .1),
                  valueColor: AlwaysStoppedAnimation<Color>(t.primary),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$present present · $late late · $absent absent · $total marked sessions',
                style: TextStyle(color: t.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 8),
              Text(
                'Only school administration can change attendance.',
                style: TextStyle(color: t.textSecondary, fontSize: 12),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sessionStatus(ThemeTokens t, String label, String status) {
    final color = switch (status) {
      'ABSENT' => t.danger,
      'LATE' => t.warning,
      'LEAVE' => t.textSecondary,
      'PRESENT' => t.success,
      _ => t.textSecondary,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withValues(alpha: .24)),
      ),
      child: Text(
        '$label · ${status.replaceAll('_', ' ')}',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
