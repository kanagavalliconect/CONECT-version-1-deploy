import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../student/data/student_dashboard_model.dart';
import '../providers/student_workspace_provider.dart';

/// Complete student attendance dashboard.
///
/// Data source: `GET /me/dashboard` via [studentWorkspaceProvider] →
/// [StudentAttendanceSummary] (total, present, percent, recent[{date,status}]).
/// Subject-wise / period-wise / leave-split / minimum-% are NOT provided by the
/// API yet, so they are shown as "not available" instead of being invented.
class StudentAttendancePage extends ConsumerStatefulWidget {
  const StudentAttendancePage({super.key});

  @override
  ConsumerState<StudentAttendancePage> createState() =>
      _StudentAttendancePageState();
}

class _StudentAttendancePageState
    extends ConsumerState<StudentAttendancePage> {
  late Future<StudentDashboardData> _future;
  late Future<List<List<Map<String, dynamic>>>> _listsFuture;
  String? _selectedMonth; // 'yyyy-MM'
  int? _selectedDay; // 1..31 within the selected month

  @override
  void initState() {
    super.initState();
    _future = _load();
    _listsFuture = _loadLists();
  }

  Future<StudentDashboardData> _load() =>
      ref.read(studentWorkspaceProvider).load();

  Future<List<List<Map<String, dynamic>>>> _loadLists() => Future.wait([
        ref.read(studentWorkspaceProvider).attendance(),
        ref.read(studentWorkspaceProvider).periodAttendance(),
      ]);

  Future<void> _refresh() async {
    final next = _load();
    final lists = _loadLists();
    setState(() {
      _future = next;
      _listsFuture = lists;
    });
    await Future.wait([next, lists]);
  }

  // ── Date helpers ───────────────────────────────────────────────────────
  DateTime? _parseDate(String iso) => DateTime.tryParse(iso);

  String _monthKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

  String _dateKey(String iso) {
    final d = _parseDate(iso);
    if (d == null) return iso;
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String _monthLabel(String key) {
    final parts = key.split('-');
    if (parts.length != 2) return key;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final m = int.tryParse(parts[1]);
    return '${months[(m ?? 1) - 1]} ${parts[0]}';
  }

  String _fmtDate(String iso) {
    final d = _parseDate(iso);
    if (d == null) return iso;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}';
  }

  Color _statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'PRESENT':
        return AppColors.success;
      case 'ABSENT':
        return AppColors.danger;
      case 'LEAVE':
        return AppColors.warning;
      default:
        return AppColors.textMuted;
    }
  }

  IconData _statusIcon(String status) {
    switch (status.toUpperCase()) {
      case 'PRESENT':
        return Icons.check_circle_rounded;
      case 'ABSENT':
        return Icons.cancel_rounded;
      case 'LEAVE':
        return Icons.beach_access_rounded;
      default:
        return Icons.remove_circle_outline;
    }
  }

  String _statusLabel(String status) => status.isEmpty ? '—' : status;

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
        child: FutureBuilder<StudentDashboardData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _loading();
          }
          if (snapshot.hasError && !snapshot.hasData) {
            return _error(snapshot.error!);
          }
          final data = snapshot.data ?? const StudentDashboardData();
          final a = data.attendance;
          final profile = data.profile;

          if (a.total == 0 && a.recent.isEmpty) {
            return _empty('No attendance yet',
                'Your daily attendance will appear here.');
          }

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _refresh,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16, 14, 16, 14 + MediaQuery.of(context).padding.bottom,
              ),
              children: [
                if (profile != null) _periodChips(profile),
                const SizedBox(height: 14),
                _heroCard(a),
                const SizedBox(height: 12),
                _statsRow(a),
                if (a.minPercent != null && a.percent < a.minPercent!) ...[
                  const SizedBox(height: 12),
                  _shortageCard(a),
                ],
                const SizedBox(height: 18),
                _attendanceListsSection(a),
                const SizedBox(height: 18),
                _subjectSection(a),
                const SizedBox(height: 12),
                _missingNote(),
              ],
            ),
          );
        },
      ),
    ),
  );
  }

  // ── Sections ───────────────────────────────────────────────────────────
  Widget _periodChips(StudentProfile p) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (p.academicYear != null && p.academicYear!.isNotEmpty)
          _infoChip(Icons.calendar_today_rounded, p.academicYear!),
        if (p.semester != null)
          _infoChip(Icons.layers_rounded, 'Semester ${p.semester}'),
      ],
    );
  }

  Widget _infoChip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.primary.withOpacity(0.15)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppColors.primary),
            const SizedBox(width: 6),
            Text(text,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary)),
          ],
        ),
      );

  Widget _heroCard(StudentAttendanceSummary a) {
    final min = a.minPercent;
    final good = min == null || a.percent >= min;
    final ring = min == null
        ? AppColors.primary
        : (good ? AppColors.success : AppColors.danger);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.30),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 132,
            height: 132,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 132,
                  height: 132,
                  child: CircularProgressIndicator(
                    value: (a.percent / 100).clamp(0.0, 1.0),
                    strokeWidth: 12,
                    backgroundColor: Colors.white.withOpacity(0.20),
                    valueColor: AlwaysStoppedAnimation<Color>(ring),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${a.percent}%',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w900)),
                    const Text('overall',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Overall Attendance',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                if (min != null)
                  Text(
                    good
                        ? 'Above the ${min}% requirement'
                        : 'Below the ${min}% requirement',
                    style: TextStyle(
                        color: good ? Colors.white : Colors.redAccent,
                        fontSize: 13,
                        fontWeight: FontWeight.w700),
                  )
                else
                  const Text('Keep attending to stay above the limit',
                      style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statsRow(StudentAttendanceSummary a) {
    return Row(
      children: [
        _statCard('Total', '${a.total}', Icons.event_note_rounded,
            AppColors.accent),
        const SizedBox(width: 10),
        _statCard('Present', '${a.present}', Icons.check_circle_rounded,
            AppColors.success),
        const SizedBox(width: 10),
        _statCard('Absent', '${a.absent}', Icons.cancel_rounded,
            AppColors.danger),
      ],
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 8),
            Text(value,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _shortageCard(StudentAttendanceSummary a) {
    final min = a.minPercent!;
    final need = min - a.percent;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.danger.withOpacity(0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.danger.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: AppColors.danger, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Attendance Shortage',
                    style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.danger)),
                const SizedBox(height: 3),
                Text(
                    'You are $need% below the ${min}% minimum. See subject-wise below for affected subjects.',
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _monthFilter(List<String> months, String selected) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: months.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final key = months[i];
          final active = key == selected;
          return ChoiceChip(
            label: Text(_monthLabel(key)),
            selected: active,
            onSelected: (_) => setState(() => _selectedMonth = key),
            labelStyle: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: active ? Colors.white : AppColors.textPrimary),
            selectedColor: AppColors.primary,
            backgroundColor: AppColors.surface,
            side: BorderSide(
                color: active ? AppColors.primary : AppColors.border),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
          );
        },
      ),
    );
  }

  Widget _calendarCard(String monthKey, List<Map<String, dynamic>> records,
      int? selectedDay, ValueChanged<int> onSelectDay) {
    final parts = monthKey.split('-');
    final year = int.tryParse(parts[0]) ?? DateTime.now().year;
    final month = int.tryParse(parts[1]) ?? 1;
    final first = DateTime(year, month, 1);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final leading = first.weekday - 1; // Monday-first

    final byDay = <int, String>{};
    for (final r in records) {
      final d = _parseDate(r['date']?.toString() ?? '');
      if (d != null) byDay[d.day] = r['status']?.toString() ?? '';
    }

    const weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(_monthLabel(monthKey),
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 12),
          Row(
            children: weekdays
                .map((w) => Expanded(
                      child: Center(
                        child: Text(w,
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMuted)),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            children: [
              for (var i = 0; i < leading; i++) const SizedBox(),
              for (var day = 1; day <= daysInMonth; day++)
                _calendarCell(day, byDay[day], selectedDay == day,
                    () => onSelectDay(day)),
            ],
          ),
          const SizedBox(height: 12),
          _calendarLegend(),
        ],
      ),
    );
  }

  Widget _calendarCell(int day, String? status, bool selected, VoidCallback onTap) {
    final has = status != null && status.isNotEmpty;
    final color = has ? _statusColor(status!) : AppColors.textMuted;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 38,
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary
              : (has ? color.withOpacity(0.14) : null),
          borderRadius: BorderRadius.circular(10),
          border: selected
              ? Border.all(color: AppColors.primary, width: 2)
              : (has ? Border.all(color: color.withOpacity(0.5)) : null),
        ),
        child: Center(
          child: Text('$day',
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight:
                      (has || selected) ? FontWeight.w800 : FontWeight.w500,
                  color: selected
                      ? Colors.white
                      : (has ? color : AppColors.textPrimary))),
        ),
      ),
    );
  }

  Widget _attendanceListsSection(StudentAttendanceSummary a) {
    return FutureBuilder<List<List<Map<String, dynamic>>>>(
      future: _listsFuture,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return _loading();
        final daily = snap.data?[(0)] ?? const [];
        final periods = snap.data?[(1)] ?? const [];
        final months = daily
            .map((d) => _parseDate(d['date']?.toString() ?? ''))
            .whereType<DateTime>()
            .map(_monthKey)
            .toSet()
            .toList()
          ..sort((x, y) => y.compareTo(x));
        final nowKey = _monthKey(DateTime.now());
        if (!months.contains(nowKey)) months.insert(0, nowKey);
        final selected = (_selectedMonth != null &&
                months.contains(_selectedMonth))
            ? _selectedMonth!
            : months.first;
        final monthDaily = daily
            .where((d) =>
                _parseDate(d['date']?.toString() ?? '') != null &&
                _monthKey(_parseDate(d['date']!.toString())!) == selected)
            .toList()
          ..sort((x, y) => y['date'].compareTo(x['date']));

        final parts = selected.split('-');
        final y = int.tryParse(parts[0]) ?? DateTime.now().year;
        final m = int.tryParse(parts[1]) ?? 1;
        final selectedKey = _selectedDay != null
            ? '${selected}-${_selectedDay!.toString().padLeft(2, '0')}'
            : null;
        final dayPeriods = selectedKey == null
            ? const <Map<String, dynamic>>[]
            : periods
                .where((p) =>
                    _dateKey(p['date']?.toString() ?? '') == selectedKey)
                .toList();
        Map<String, dynamic>? dailyRec;
        if (selectedKey != null) {
          for (final d in monthDaily) {
            if (_dateKey(d['date']?.toString() ?? '') == selectedKey) {
              dailyRec = d;
              break;
            }
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _monthFilter(months, selected),
            const SizedBox(height: 14),
            _calendarCard(selected, monthDaily, _selectedDay, (day) {
              setState(() =>
                  _selectedDay = _selectedDay == day ? null : day);
            }),
            const SizedBox(height: 18),
            if (selectedKey != null) ...[
              Row(
                children: [
                  _sectionTitle('Day Detail'),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => setState(() => _selectedDay = null),
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: const Text('Clear'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _dayDetailCard(selectedKey, dailyRec, dayPeriods),
            ] else ...[
              _sectionTitle('Recent'),
              const SizedBox(height: 10),
              if (monthDaily.isEmpty)
                _emptyCard('No records',
                    'No attendance in ${_monthLabel(selected)}.')
              else
                ...monthDaily.map(_dayRowMap),
            ],
          ],
        );
      },
    );
  }

  Widget _dayRowMap(Map<String, dynamic> d) {
    final status = d['status']?.toString() ?? '';
    final color = _statusColor(status);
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
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_statusIcon(status), color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(_fmtDate(d['date']?.toString() ?? ''),
                style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(_statusLabel(status),
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: color)),
          ),
        ],
      ),
    );
  }

  Widget _dayDetailCard(String key, Map<String, dynamic>? dailyRec,
      List<Map<String, dynamic>> periods) {
    final dayStatus = dailyRec?['status']?.toString() ?? '';
    final dayColor = dayStatus.isNotEmpty
        ? _statusColor(dayStatus)
        : AppColors.textMuted;
    return Column(
      children: [
        Container(
          width: double.infinity,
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
                  color: dayColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_statusIcon(dayStatus), color: dayColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_fmtDate(key),
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary)),
                    const Text('Day Attendance',
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textMuted)),
                  ],
                ),
              ),
              if (dayStatus.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: dayColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(dayStatus,
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: dayColor)),
                ),
            ],
          ),
        ),
        if (periods.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                for (final p in periods) _periodRow(p),
              ],
            ),
          ),
        ] else
          _emptyCard('No period data', 'No period attendance on this day.'),
      ],
    );
  }

  Widget _periodRow(Map<String, dynamic> p) {
    final status = p['status']?.toString() ?? '';
    final color = _statusColor(status);
    final subject = p['subjectName']?.toString() ?? '';
    final code = p['subjectCode']?.toString() ?? '';
    final period = p['period']?.toString() ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 46,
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
            child: Text(
                '$subject${code.isNotEmpty ? ' ($code)' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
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

  Widget _calendarLegend() {
    final items = [
      ('Present', AppColors.success),
      ('Absent', AppColors.danger),
      ('Leave', AppColors.warning),
    ];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      children: [
        for (final it in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                      color: it.$2, shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Text(it.$1,
                  style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted)),
            ],
          ),
      ],
    );
  }

  Widget _subjectSection(StudentAttendanceSummary a) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Subject-wise'),
        const SizedBox(height: 10),
        if (a.subjects.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    color: AppColors.textMuted, size: 20),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Subject-wise attendance is not available yet (no period attendance recorded). Showing overall attendance only.',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted),
                  ),
                ),
              ],
            ),
          )
        else
          ...a.subjects.map((s) => _subjectCard(s, a.minPercent)),
      ],
    );
  }

  Widget _subjectCard(StudentSubjectAttendance s, int? min) {
    final short = min != null && s.percent < min;
    final color = short ? AppColors.danger : AppColors.success;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: short ? AppColors.danger.withOpacity(0.4) : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.menu_book_rounded,
                    color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary)),
                    if (s.code.isNotEmpty)
                      Text(s.code,
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${s.percent}%',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: color)),
                  Text('${s.present}/${s.total}',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (s.percent / 100).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: AppColors.border,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          if (short) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    size: 14, color: AppColors.danger),
                const SizedBox(width: 5),
                Text('Below ${min}% minimum',
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.danger)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _missingNote() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withOpacity(0.15)),
      ),
      child: const Text(
        'Note: Absent = Total − Present. Minimum % is the college-configured eligibility. Leave is not tracked separately in this data.',
        style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textMuted),
      ),
    );
  }

  Widget _sectionTitle(String text) => Row(
        children: [
          Container(
            width: 6,
            height: 18,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 10),
          Text(text,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
        ],
      );

  Widget _emptyCard(String title, String subtitle) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            const Icon(Icons.event_note_rounded,
                size: 34, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text(title,
                style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 5),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted)),
          ],
        ),
      );

  Widget _loading() => const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );

  Widget _error(Object e) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  size: 44, color: AppColors.danger),
              const SizedBox(height: 12),
              Text('$e', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary),
                onPressed: _refresh,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );

  Widget _empty(String title, String subtitle) => Center(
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
