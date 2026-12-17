import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../staff/data/models/staff_model.dart';
import '../providers/teacher_workspace_provider.dart';

/// The signed-in teacher's own staff attendance history + summary.
class TeacherMyAttendancePage extends ConsumerStatefulWidget {
  const TeacherMyAttendancePage({super.key});

  @override
  ConsumerState<TeacherMyAttendancePage> createState() =>
      _TeacherMyAttendancePageState();
}

class _TeacherMyAttendancePageState
    extends ConsumerState<TeacherMyAttendancePage> {
  late Future<List<StaffAttendanceModel>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<StaffAttendanceModel>> _load() async {
    final staffId = ref.read(authProvider).user?.staffId;
    if (staffId == null || staffId.isEmpty) return [];
    return ref.read(teacherWorkspaceProvider).loadAttendance(staffId);
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('My Attendance',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: FutureBuilder<List<StaffAttendanceModel>>(
          future: _future,
          builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }
          if (snapshot.hasError) {
            return _empty('Could not load attendance', '${snapshot.error}');
          }
          final records = snapshot.data ?? [];
          if (records.isEmpty) {
            return _empty('No attendance yet',
                'Your attendance records will appear here.');
          }
          final sorted = [...records]
            ..sort((a, b) => b.date.compareTo(a.date));
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                18, 16, 18, 16 + MediaQuery.of(context).padding.bottom,
              ),
              children: [
                _summary(sorted),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Icon(Icons.history_rounded,
                        size: 19, color: AppColors.primary),
                    const SizedBox(width: 8),
                    const Text('History',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary)),
                  ],
                ),
                const SizedBox(height: 12),
                ...sorted.map(_row),
              ],
            ),
          );
        },
      ),
    ),
  );
  }

  Widget _summary(List<StaffAttendanceModel> records) {
    final total = records.length;
    final present =
        records.where((r) => r.status == 'PRESENT').length;
    final absent = records.where((r) => r.status == 'ABSENT').length;
    final late = records.where((r) => r.status == 'LATE').length;
    final leave = records.where((r) => r.status == 'LEAVE').length;
    final percent = total > 0 ? (present / total * 100) : 0.0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text('Attendance Rate',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${percent.toStringAsFixed(0)}%',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (percent / 100).clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: Colors.white.withOpacity(0.25),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _stat('Total', '$total', Colors.white),
              _stat('Present', '$present', Colors.white),
              _stat('Absent', '$absent', Colors.white),
              _stat('Late', '$late', Colors.white),
              _stat('Leave', '$leave', Colors.white),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(label,
              style: TextStyle(
                  color: color.withOpacity(0.85),
                  fontSize: 11,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _row(StaffAttendanceModel r) {
    final color = _colorFor(r.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_iconFor(r.status), color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_prettyDate(r.date),
                    style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 3),
                Text(
                  _timeSummary(r),
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(r.status,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: color)),
          ),
        ],
      ),
    );
  }

  String _timeSummary(StaffAttendanceModel r) {
    if (r.checkIn == null && r.checkOut == null) {
      return 'No time recorded';
    }
    final inTxt = r.checkIn != null ? 'In ${r.checkIn}' : 'In —';
    final outTxt = r.checkOut != null ? 'Out ${r.checkOut}' : 'Out —';
    return '$inTxt  ·  $outTxt';
  }

  Color _colorFor(String status) {
    switch (status) {
      case 'PRESENT':
        return AppColors.success;
      case 'ABSENT':
        return AppColors.danger;
      case 'LATE':
        return AppColors.warning;
      case 'LEAVE':
        return AppColors.accent;
      default:
        return AppColors.textMuted;
    }
  }

  IconData _iconFor(String status) {
    switch (status) {
      case 'PRESENT':
        return Icons.check_circle_rounded;
      case 'ABSENT':
        return Icons.cancel_rounded;
      case 'LATE':
        return Icons.schedule_rounded;
      case 'LEAVE':
        return Icons.beach_access_rounded;
      default:
        return Icons.circle;
    }
  }

  String _prettyDate(String iso) {
    try {
      final d = DateTime.tryParse(iso);
      if (d == null) return iso;
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      return '${d.day} ${months[d.month - 1]} ${d.year}';
    } catch (_) {
      return iso;
    }
  }

  Widget _empty(String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.fact_check_rounded,
                size: 48, color: AppColors.textMuted),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 6),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }
}