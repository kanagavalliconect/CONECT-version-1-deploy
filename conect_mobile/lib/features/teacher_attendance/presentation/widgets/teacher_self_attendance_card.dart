import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../providers/teacher_attendance_providers.dart';

class TeacherSelfAttendanceCard extends ConsumerStatefulWidget {
  const TeacherSelfAttendanceCard({super.key});

  @override
  ConsumerState<TeacherSelfAttendanceCard> createState() =>
      _TeacherSelfAttendanceCardState();
}

class _TeacherSelfAttendanceCardState
    extends ConsumerState<TeacherSelfAttendanceCard> {
  bool _saving = false;

  Future<void> _mark(String status) async {
    setState(() => _saving = true);
    try {
      await ref
          .read(teacherAttendanceRepositoryProvider)
          .markSelfAttendance(status);
      ref.invalidate(teacherSelfAttendanceProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(status == 'PRESENT'
                ? 'Your attendance has been recorded.'
                : 'Your absence has been recorded.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not record attendance: $error')),
        );
        ref.invalidate(teacherSelfAttendanceProvider);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _checkOut() async {
    setState(() => _saving = true);
    try {
      await ref.read(teacherAttendanceRepositoryProvider).checkoutSelfAttendance();
      ref.invalidate(teacherSelfAttendanceProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your check-out time has been recorded.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not record check-out: $error')),
        );
        ref.invalidate(teacherSelfAttendanceProvider);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _dateLabel() {
    final now = DateTime.now();
    return '${now.day}/${now.month}/${now.year}';
  }

  String? _checkInLabel(dynamic raw) {
    if (raw == null) return null;
    final value = DateTime.tryParse(raw.toString())?.toLocal();
    if (value == null) return null;
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    return 'Checked in at $hour:$minute ${value.hour >= 12 ? 'PM' : 'AM'}';
  }

  String? _checkOutLabel(dynamic raw) {
    if (raw == null) return null;
    final value = DateTime.tryParse(raw.toString())?.toLocal();
    if (value == null) return null;
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    return 'Checked out at $hour:$minute ${value.hour >= 12 ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context) {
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
            Expanded(
              child: Text('Unable to load today’s attendance: $error'),
            ),
            IconButton(
              tooltip: 'Retry',
              onPressed: () => ref.invalidate(teacherSelfAttendanceProvider),
              icon: Icon(Icons.refresh_rounded, color: t.primary),
            ),
          ],
        ),
        data: (data) {
          final record = data['record'] is Map
              ? Map<String, dynamic>.from(data['record'] as Map)
              : null;
          final status = record?['status']?.toString().toUpperCase();
          final checkIn = _checkInLabel(record?['checkIn']);
          final checkOut = _checkOutLabel(record?['checkOut']);
          final alreadyMarked = status != null && status.isNotEmpty;
          final statusColor = status == 'ABSENT'
              ? t.danger
              : status == 'LATE'
                  ? t.warning
                  : t.success;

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
                        Text('My attendance',
                            style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800)),
                        Text('Today · ${_dateLabel()}',
                            style: TextStyle(
                                color: t.textSecondary, fontSize: 12)),
                      ],
                    ),
                  ),
                  if (alreadyMarked)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        status == 'LATE' ? 'LATE' : status,
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (alreadyMarked) ...[
                Text(
                  status == 'ABSENT'
                      ? 'Your attendance is marked absent for today.'
                      : status == 'LATE'
                          ? 'Your check-in was recorded after the late cutoff.'
                          : 'Your attendance is marked present for today.',
                  style: TextStyle(color: t.textPrimary, fontSize: 13),
                ),
                if (checkIn != null) ...[
                  const SizedBox(height: 4),
                  Text(checkIn,
                      style: TextStyle(color: t.textSecondary, fontSize: 12)),
                ],
                if (checkOut != null) ...[
                  const SizedBox(height: 4),
                  Text(checkOut,
                      style: TextStyle(color: t.textSecondary, fontSize: 12)),
                ] else if (status == 'PRESENT' || status == 'LATE') ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _checkOut,
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Check out'),
                      style: FilledButton.styleFrom(
                        backgroundColor: t.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ] else ...[
                Text(
                    'Mark your attendance for today · Late after ${data['lateAfter'] ?? '09:00'}',
                    style: TextStyle(color: t.textSecondary, fontSize: 13)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _saving ? null : () => _mark('PRESENT'),
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: const Text('Present'),
                        style: FilledButton.styleFrom(
                          backgroundColor: t.primary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saving ? null : () => _mark('ABSENT'),
                        icon: Icon(Icons.cancel_outlined, color: t.danger),
                        label: Text('Absent',
                            style: TextStyle(color: t.danger)),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: t.danger.withValues(alpha: .6)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (_saving) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(),
              ],
            ],
          );
        },
      ),
    );
  }
}
