import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/parent_repository.dart';

/// Read-only, day-wise period (hour-wise) attendance report for the selected child.
/// Data is grouped by date; each date shows its periods with subject + status.
class ParentAttendancePage extends ConsumerStatefulWidget {
  final String? childId;
  final String childName;
  const ParentAttendancePage({super.key, this.childId, required this.childName});

  @override
  ConsumerState<ParentAttendancePage> createState() => _ParentAttendancePageState();
}

class _ParentAttendancePageState extends ConsumerState<ParentAttendancePage> {
  late Future<List<List<Map<String, dynamic>>>> _future;
  DateTime? _pickedDate;

  @override
  void initState() {
    super.initState();
    _pickedDate = DateTime.now();
    _future = _load();
  }

  Future<List<List<Map<String, dynamic>>>> _load() => Future.wait([
        parentRepositoryProvider.periodAttendance(childId: widget.childId),
        parentRepositoryProvider.attendance(childId: widget.childId),
      ]);

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _pickedDate ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      helpText: 'Select attendance date',
    );
    if (picked != null) setState(() => _pickedDate = picked);
  }

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  String _dateKey(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String _dateLabel(String key) {
    final d = DateTime.tryParse(key);
    if (d == null) return key;
    final wd = _weekdays[d.weekday - 1];
    return '$wd, ${d.day} ${_months[d.month - 1]} ${d.year}';
  }

  String _hhmm(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final d = DateTime.tryParse(iso);
    if (d == null) return '';
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  Color _statusColor(String s) {
    switch (s.toUpperCase()) {
      case 'PRESENT':
        return AppColors.success;
      case 'ABSENT':
        return AppColors.danger;
      case 'LATE':
      case 'PARTIAL':
        return AppColors.warning;
      default:
        return AppColors.accent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final todayKey = _dateKey(DateTime.now().toIso8601String());
    final selectedKey =
        _dateKey((_pickedDate ?? DateTime.now()).toIso8601String());
    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: Text('${widget.childName} · Attendance',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        actions: [
          if (selectedKey != todayKey)
            IconButton(
              tooltip: 'Today',
              icon: const Icon(Icons.today_rounded),
              onPressed: () => setState(() => _pickedDate = DateTime.now()),
            ),
          IconButton(
            tooltip: 'Pick date',
            icon: const Icon(Icons.calendar_month_rounded),
            onPressed: _pickDate,
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _refresh,
        child: FutureBuilder<List<List<Map<String, dynamic>>>>(
          future: _future,
          builder: (context, snapshot) {
            final strip = _buildDateStrip(selectedKey);
            if (snapshot.connectionState == ConnectionState.waiting) {
              return ListView(
                padding: EdgeInsets.fromLTRB(
                  16, 10, 16, 16 + MediaQuery.of(context).padding.bottom,
                ),
                children: [
                  strip,
                  const SizedBox(height: 60),
                  const Center(
                      child: CircularProgressIndicator(color: AppColors.primary)),
                ],
              );
            }
            final periods = snapshot.data?[(0)] ?? const [];
            final daily = snapshot.data?[(1)] ?? const [];
            final dayRows = periods
                .where((r) =>
                    _dateKey(r['date']?.toString() ?? '') == selectedKey)
                .toList();
            final dailyRow = _findDaily(daily, selectedKey);
            final hasAny = periods.isNotEmpty || daily.isNotEmpty;
            return ListView(
              padding: EdgeInsets.fromLTRB(
                16, 10, 16, 10 + MediaQuery.of(context).padding.bottom,
              ),
              children: [
                strip,
                const SizedBox(height: 8),
                if (!hasAny)
                  ..._emptyState(
                      'No attendance marked yet.', Icons.fact_check_outlined)
                else ...[
                  if (dailyRow != null) _dayStatusCard(dailyRow),
                  if (dayRows.isNotEmpty)
                    _dayCard(selectedKey, dayRows)
                  else
                    ..._emptyState(
                        'No period attendance on ${_dateLabel(selectedKey)}.',
                        Icons.event_busy_rounded),
                ],
              ],
            );
          },
        ),
      ),
    ));
  }

  List<Widget> _emptyState(String msg, IconData icon) => [
        const SizedBox(height: 40),
        Icon(icon, size: 44, color: AppColors.textMuted),
        const SizedBox(height: 12),
        Center(
          child: Text(msg,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
        ),
      ];

  Widget _buildDateStrip(String selectedKey) {
    final today = DateTime.now();
    final days = List.generate(7, (i) => today.subtract(Duration(days: i)));
    return SizedBox(
      height: 62,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: days.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final d = days[i];
          final sel = _dateKey(d.toIso8601String()) == selectedKey;
          return GestureDetector(
            onTap: () => setState(() => _pickedDate = d),
            child: Container(
              width: 52,
              decoration: BoxDecoration(
                color: sel ? AppColors.primary : AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: sel ? AppColors.primary : AppColors.border),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(_weekdays[d.weekday - 1],
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: sel ? Colors.white : AppColors.textMuted)),
                  const SizedBox(height: 2),
                  Text('${d.day}',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: sel ? Colors.white : AppColors.textPrimary)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Map<String, dynamic>? _findDaily(
      List<Map<String, dynamic>> daily, String key) {
    for (final d in daily) {
      if (_dateKey(d['date']?.toString() ?? '') == key) return d;
    }
    return null;
  }

  Widget _dayStatusCard(Map<String, dynamic> d) {
    final status = d['status']?.toString() ?? '';
    final color = _statusColor(status);
    final key = _dateKey(d['date']?.toString() ?? '');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.how_to_reg_rounded, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Day Attendance',
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                Text(_dateLabel(key),
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textMuted)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(status,
                style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: color)),
          ),
        ],
      ),
    );
  }

  Widget _dayCard(String key, List<Map<String, dynamic>> periods) {
    final present = periods.where((p) => p['status'] == 'PRESENT').length;
    final total = periods.length;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Date header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.06),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded,
                    size: 16, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_dateLabel(key),
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary)),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: present == total
                        ? AppColors.success.withOpacity(0.12)
                        : AppColors.warning.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('$present/$total present',
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: present == total
                              ? AppColors.success
                              : AppColors.warning)),
                ),
              ],
            ),
          ),
          // Period rows
          for (final p in periods) _periodRow(p),
        ],
      ),
    );
  }

  Widget _periodRow(Map<String, dynamic> p) {
    final status = p['status']?.toString() ?? '';
    final color = _statusColor(status);
    final subject = p['subjectName']?.toString() ?? '';
    final code = p['subjectCode']?.toString() ?? '';
    final period = p['period']?.toString() ?? '';
    final inT = _hhmm(p['checkIn']?.toString());
    final outT = _hhmm(p['checkOut']?.toString());
    final time = (inT.isNotEmpty || outT.isNotEmpty)
        ? '${inT.isEmpty ? '--:--' : inT} – ${outT.isEmpty ? '--:--' : outT}'
        : '';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: [
          Container(
            width: 54,
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text('P$period',
                  style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(subject.isEmpty ? 'Subject' : subject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary)),
                if (code.isNotEmpty || time.isNotEmpty)
                  Text([code, time].where((e) => e.isNotEmpty).join(' · '),
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textMuted)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(status,
                style: TextStyle(
                    fontSize: 10.5, fontWeight: FontWeight.w800, color: color)),
          ),
        ],
      ),
    );
  }
}