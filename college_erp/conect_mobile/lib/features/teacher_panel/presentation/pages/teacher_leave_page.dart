import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../staff/data/models/staff_model.dart';
import '../providers/teacher_workspace_provider.dart';

/// The signed-in teacher's leave requests + an apply-leave flow.
class TeacherLeavePage extends ConsumerStatefulWidget {
  const TeacherLeavePage({super.key});

  @override
  ConsumerState<TeacherLeavePage> createState() => _TeacherLeavePageState();
}

class _TeacherLeavePageState extends ConsumerState<TeacherLeavePage> {
  late Future<List<StaffLeaveModel>> _future;

  static const _leaveTypes = <String, String>{
    'CASUAL': 'Casual Leave',
    'SICK': 'Sick Leave',
    'EARNED': 'Earned Leave',
    'MEDICAL': 'Medical Leave',
    'MATERNITY': 'Maternity Leave',
    'PATERNITY': 'Paternity Leave',
    'OTHER': 'Other',
  };

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<StaffLeaveModel>> _load() async {
    final staffId = ref.read(authProvider).user?.staffId;
    if (staffId == null || staffId.isEmpty) return [];
    return ref.read(teacherWorkspaceProvider).loadLeaves(staffId);
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _applyLeave({
    required String leaveType,
    required DateTime start,
    required DateTime end,
    required int days,
    String? reason,
  }) async {
    final staffId = ref.read(authProvider).user?.staffId;
    if (staffId == null) return;
    try {
      await ref.read(teacherWorkspaceProvider).applyLeave(
            staffId: staffId,
            leaveType: leaveType,
            startDate: _fmtDate(start),
            endDate: _fmtDate(end),
            days: days,
            reason: reason,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Leave request submitted')),
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not apply leave: $e')),
      );
    }
  }

  Future<void> _openApply() async {
    final result = await showDialog<_LeaveResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _LeaveFormDialog(leaveTypes: _leaveTypes),
    );
    if (result != null) {
      await _applyLeave(
        leaveType: result.leaveType,
        start: result.start,
        end: result.end,
        days: result.days,
        reason: result.reason,
      );
    }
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
        title: const Text('Leave',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      floatingActionButton: SafeArea(
        top: false,
        bottom: true,
        child: FloatingActionButton.extended(
          onPressed: _openApply,
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnPrimary,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Apply Leave',
              style: TextStyle(fontWeight: FontWeight.w800)),
        ),
      ),
      body: SafeArea(
        child: FutureBuilder<List<StaffLeaveModel>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }
          if (snapshot.hasError) {
            return _empty('Could not load leaves', '${snapshot.error}');
          }
          final leaves = snapshot.data ?? [];
          if (leaves.isEmpty) {
            return _empty('No leave requests',
                'Tap "Apply Leave" to request time off.');
          }
          final sorted = [...leaves]
            ..sort((a, b) => b.startDate.compareTo(a.startDate));
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                18, 16, 18, 16 + MediaQuery.of(context).padding.bottom,
              ),
              children: sorted.map(_card).toList(),
            ),
          );
        },
      ),
      ),
    );
  }

  Widget _card(StaffLeaveModel leave) {
    final color = _colorFor(leave.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(_leaveLabel(leave.leaveType),
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(leave.status,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: color)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.event_rounded,
                  size: 15, color: AppColors.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                    '${_prettyDate(leave.startDate)}  →  ${_prettyDate(leave.endDate)}',
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.numbers_rounded,
                  size: 15, color: AppColors.textMuted),
              const SizedBox(width: 6),
              Text('${leave.days} day${leave.days == 1 ? '' : 's'}',
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted)),
            ],
          ),
          if (leave.reason != null && leave.reason!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(leave.reason!,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary)),
            ),
          ],
        ],
      ),
    );
  }

  String _leaveLabel(String type) => _leaveTypes[type] ?? type;

  Color _colorFor(String status) {
    switch (status) {
      case 'APPROVED':
        return AppColors.success;
      case 'REJECTED':
        return AppColors.danger;
      case 'PENDING':
      default:
        return AppColors.warning;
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

  String _fmtDate(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  Widget _empty(String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.event_busy_rounded,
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

class _LeaveResult {
  final String leaveType;
  final DateTime start;
  final DateTime end;
  final int days;
  final String? reason;

  const _LeaveResult({
    required this.leaveType,
    required this.start,
    required this.end,
    required this.days,
    this.reason,
  });
}

class _LeaveFormDialog extends StatefulWidget {
  final Map<String, String> leaveTypes;
  const _LeaveFormDialog({required this.leaveTypes});

  @override
  State<_LeaveFormDialog> createState() => _LeaveFormDialogState();
}

class _LeaveFormDialogState extends State<_LeaveFormDialog> {
  String _leaveType = 'CASUAL';
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now();
  final TextEditingController _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  int get _days {
    final diff = _end.difference(_start).inDays;
    return diff < 0 ? 1 : diff + 1;
  }

  Future<void> _pick(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _start = picked;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = picked;
        if (_end.isBefore(_start)) _start = _end;
      }
    });
  }

  void _submit() {
    Navigator.of(context).pop(_LeaveResult(
      leaveType: _leaveType,
      start: _start,
      end: _end,
      days: _days,
      reason: _reason.text.trim().isEmpty ? null : _reason.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Apply Leave',
          style: TextStyle(fontWeight: FontWeight.w800)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Leave type',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted)),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: _leaveType,
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.surfaceAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 12),
              ),
              items: [
                for (final e in widget.leaveTypes.entries)
                  DropdownMenuItem<String>(
                    value: e.key,
                    child: Text(e.value),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _leaveType = v);
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: _dateBox('From', _start, () => _pick(true))),
                const SizedBox(width: 12),
                Expanded(child: _dateBox('To', _end, () => _pick(false))),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('$_days day${_days == 1 ? '' : 's'}',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary)),
              ),
            ),
            const SizedBox(height: 14),
            const Text('Reason (optional)',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted)),
            const SizedBox(height: 6),
            TextField(
              controller: _reason,
              maxLines: 3,
              maxLength: 250,
              decoration: InputDecoration(
                hintText: 'Add a short note…',
                filled: true,
                fillColor: AppColors.surfaceAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel',
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: AppColors.textMuted)),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.textOnPrimary,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
          ),
          child: const Text('Submit',
              style: TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }

  Widget _dateBox(String label, DateTime value, VoidCallback onTap) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted)),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(_pretty(value),
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
          ),
        ),
      ],
    );
  }

  String _pretty(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}