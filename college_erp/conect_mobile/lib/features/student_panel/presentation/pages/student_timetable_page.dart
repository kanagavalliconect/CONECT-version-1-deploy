import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../student/data/student_dashboard_model.dart';
import '../providers/student_workspace_provider.dart';

/// The signed-in student's weekly timetable with a premium, mobile-first UI.
///
/// Data comes from `GET /me/timetable` (self-scoped). Class status (ongoing /
/// upcoming / completed / cancelled) is derived on-device from the actual
/// scheduled date + local time — students cannot change it.
class StudentTimetablePage extends ConsumerStatefulWidget {
  const StudentTimetablePage({super.key});

  @override
  ConsumerState<StudentTimetablePage> createState() =>
      _StudentTimetablePageState();
}

enum _ClsStatus { ongoing, upcoming, completed, cancelled }

const _completedGreen = Color(0xFF2E7D32);
const _sunShort = 'Sun';

const _dayNames = {
  'Mon': 'Monday',
  'Tue': 'Tuesday',
  'Wed': 'Wednesday',
  'Thu': 'Thursday',
  'Fri': 'Friday',
  'Sat': 'Saturday',
  'Sun': 'Sunday',
};

class _StudentTimetablePageState
    extends ConsumerState<StudentTimetablePage> {
  late Future<StudentTimetableData> _future;
  String? _selectedDay;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<StudentTimetableData> _load() =>
      ref.read(studentWorkspaceProvider).loadTimetable();

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  // ── Date / status helpers ──────────────────────────────────────────

  int _weekdayIndex(String short) => const {
        'Mon': 0,
        'Tue': 1,
        'Wed': 2,
        'Thu': 3,
        'Fri': 4,
        'Sat': 5,
        'Sun': 6,
      }[short] ??
      0;

  DateTime _mondayOf(DateTime now) =>
      DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));

  DateTime _dateForDay(String short, DateTime now) =>
      _mondayOf(now).add(Duration(days: _weekdayIndex(short)));

  DateTime _combine(DateTime day, String hhmm) {
    final parts = hhmm.split(':');
    final h = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 0;
    final m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
    return DateTime(day.year, day.month, day.day, h, m);
  }

  _ClsStatus _statusOf(TimetableSlot slot, DateTime now) {
    if (slot.cancelled) return _ClsStatus.cancelled;
    final day = _dateForDay(slot.dayOfWeek, now);
    final start = _combine(day, slot.startTime);
    final end = _combine(day, slot.endTime);
    if (now.isBefore(start)) return _ClsStatus.upcoming;
    if (!now.isBefore(end)) return _ClsStatus.completed;
    return _ClsStatus.ongoing;
  }

  Color _statusColor(_ClsStatus s) {
    switch (s) {
      case _ClsStatus.ongoing:
        return AppColors.primary;
      case _ClsStatus.upcoming:
        return AppColors.purple;
      case _ClsStatus.completed:
        return _completedGreen;
      case _ClsStatus.cancelled:
        return AppColors.danger;
    }
  }

  String _statusLabel(_ClsStatus s) {
    switch (s) {
      case _ClsStatus.ongoing:
        return 'ONGOING';
      case _ClsStatus.upcoming:
        return 'UPCOMING';
      case _ClsStatus.completed:
        return 'COMPLETED';
      case _ClsStatus.cancelled:
        return 'CANCELLED';
    }
  }

  String _todayShort(DateTime now) =>
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][now.weekday - 1];

  String _longDate(DateTime d) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    const days = [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
      'Sunday'
    ];
    return '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]} ${d.year}';
  }

  List<String> _dayList(StudentTimetableData data) {
    final working = data.config?.workingDays ?? const [];
    final days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    if (working.contains(_sunShort)) days.add(_sunShort);
    return days;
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
        title: const Text('Timetable',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: FutureBuilder<StudentTimetableData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }
          if (snapshot.hasError) {
            return _errorState(snapshot.error);
          }
          final data = snapshot.data ?? const StudentTimetableData();
          if (!data.available || data.entries.isEmpty) {
            return _emptyState(
              data.available
                  ? 'No timetable published yet'
                  : 'Timetable unavailable',
              data.available
                  ? 'Your college has not published a timetable for your '
                      'semester yet.'
                  : 'We could not find an active enrollment for your account.',
            );
          }
          return _content(data);
        },
      ),
      ),
    );
  }

  Widget _content(StudentTimetableData data) {
    final now = DateTime.now();
    final todayShort = _todayShort(now);
    final days = _dayList(data);
    final selected = _selectedDay ??
        (days.contains(todayShort) ? todayShort : days.first);
    _selectedDay = selected;

    final working = data.config?.workingDays ?? const [];
    final isWorking = working.contains(selected);
    final isToday = selected == todayShort;
    final daySlots = data.forDay(selected)
      ..sort((a, b) {
        final p = a.period.compareTo(b.period);
        return p != 0 ? p : a.startTime.compareTo(b.startTime);
      });

    return RefreshIndicator(
      onRefresh: _refresh,
      color: AppColors.primary,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          16, 14, 16, 14 + MediaQuery.of(context).padding.bottom,
        ),
        children: [
          _hero(data, now, todayShort),
          const SizedBox(height: 16),
          _daySelector(days, selected, now),
          const SizedBox(height: 18),
          if (!isWorking)
            _holidayCard(selected)
          else if (daySlots.isEmpty)
            _noClassesCard(selected)
          else ...[
            if (isToday) ...[
              _currentClassCard(daySlots, now),
              const SizedBox(height: 12),
              _nextClassCard(daySlots, now),
              const SizedBox(height: 18),
            ],
            _sectionHeader(selected, isToday, daySlots.length),
            const SizedBox(height: 10),
            for (int i = 0; i < daySlots.length; i++)
              _timelineItem(daySlots[i], now, isLast: i == daySlots.length - 1),
          ],
        ],
      ),
    );
  }

  // ── Hero ───────────────────────────────────────────────────────────

  Widget _hero(StudentTimetableData data, DateTime now, String todayShort) {
    final college = (data.college?.name.isNotEmpty ?? false)
        ? data.college!.name
        : 'College';
    final todayCount = data.forDay(todayShort).length;
    final subtitle = [
      if (data.academicYear != null && data.academicYear!.isNotEmpty)
        'Academic Year ${data.academicYear}',
      if (data.semester != null)
        (data.semesterName != null && data.semesterName!.isNotEmpty)
            ? data.semesterName
            : 'Semester ${data.semester}',
    ].join(' · ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.calendar_month_rounded,
                    color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(college,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900)),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(_longDate(now),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('$todayCount ${todayCount == 1 ? 'class' : 'classes'} today',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Day selector ───────────────────────────────────────────────────

  Widget _daySelector(List<String> days, String selected, DateTime now) {
    final monday = _mondayOf(now);
    return SizedBox(
      height: 78,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final short = days[i];
          final date = monday.add(Duration(days: _weekdayIndex(short)));
          final isSel = short == selected;
          final isToday = short == _todayShort(now);
          return _dayChip(short, date, isSel, isToday);
        },
      ),
    );
  }

  Widget _dayChip(String short, DateTime date, bool isSel, bool isToday) {
    final bg = isSel ? AppColors.primary : AppColors.surface;
    final fg = isSel ? Colors.white : AppColors.textPrimary;
    final subFg = isSel ? Colors.white70 : AppColors.textMuted;
    return Container(
      width: 62,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isSel ? AppColors.primary : AppColors.border,
            width: isSel ? 0 : 1),
        boxShadow: isSel
            ? [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.30),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                )
              ]
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(short,
              style: TextStyle(
                  color: fg,
                  fontSize: 13,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('${date.day}',
              style: TextStyle(
                  color: subFg,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: isToday ? AppColors.primaryLight : Colors.transparent,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }

  // ── Current / next cards ───────────────────────────────────────────

  Widget _currentClassCard(List<TimetableSlot> slots, DateTime now) {
    final ongoing = slots.where((s) => _statusOf(s, now) == _ClsStatus.ongoing);
    if (ongoing.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: const [
            Icon(Icons.notifications_paused_rounded,
                color: AppColors.textMuted, size: 20),
            SizedBox(width: 12),
            Expanded(
              child: Text('No class running right now',
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary)),
            ),
          ],
        ),
      );
    }
    final slot = ongoing.first;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.30),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.20),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('ONGOING NOW',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8)),
              ),
              const Spacer(),
              const Icon(Icons.sensors_rounded,
                  color: Colors.white, size: 18),
            ],
          ),
          const SizedBox(height: 12),
          Text(slot.subjectName,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          _heroMeta(Icons.schedule_rounded,
              '${slot.startTime} – ${slot.endTime}  ·  Period ${slot.period}'),
          if (slot.staffName != null && slot.staffName!.trim().isNotEmpty)
            _heroMeta(Icons.person_rounded, slot.staffName!),
          if (slot.room != null && slot.room!.trim().isNotEmpty)
            _heroMeta(Icons.room_rounded, slot.room!),
        ],
      ),
    );
  }

  Widget _nextClassCard(List<TimetableSlot> slots, DateTime now) {
    final upcoming = slots
        .where((s) => _statusOf(s, now) == _ClsStatus.upcoming)
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    if (upcoming.isEmpty) {
      return const SizedBox.shrink();
    }
    final slot = upcoming.first;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.purple.withOpacity(0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.purple.withOpacity(0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.purple.withOpacity(0.14),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Center(
              child: Text('P${slot.period}',
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: AppColors.purple)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('UP NEXT',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: AppColors.purple,
                        letterSpacing: 0.8)),
                const SizedBox(height: 3),
                Text(slot.subjectName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 3),
                Text(
                    [
                      '${slot.startTime} – ${slot.endTime}',
                      if (slot.room != null && slot.room!.trim().isNotEmpty)
                        slot.room!,
                    ].join(' · '),
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.purple),
        ],
      ),
    );
  }

  Widget _heroMeta(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Row(
          children: [
            Icon(icon, color: Colors.white70, size: 15),
            const SizedBox(width: 7),
            Expanded(
              child: Text(text,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );

  // ── Section header + timeline ──────────────────────────────────────

  Widget _sectionHeader(String day, bool isToday, int count) {
    return Row(
      children: [
        Text(
          isToday ? "Today's Timetable" : '${_dayNames[day] ?? day} Timetable',
          style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.10),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text('$count',
              style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary)),
        ),
      ],
    );
  }

  Widget _timelineItem(TimetableSlot slot, DateTime now, {bool isLast = false}) {
    final status = _statusOf(slot, now);
    final color = _statusColor(status);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Rail (dot only — no intrinsic-height dependency)
        Container(
          width: 22,
          padding: const EdgeInsets.only(top: 22),
          alignment: Alignment.topCenter,
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.surfaceAlt, width: 2),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: _slotCard(slot, status, color)),
      ],
    );
  }

  Widget _slotCard(TimetableSlot slot, _ClsStatus status, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: status == _ClsStatus.ongoing
                ? color
                : AppColors.border,
            width: status == _ClsStatus.ongoing ? 1.5 : 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Center(
              child: Text('P${slot.period}',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: color)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(slot.subjectName,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                              decoration: status == _ClsStatus.cancelled
                                  ? TextDecoration.lineThrough
                                  : null)),
                    ),
                    const SizedBox(width: 8),
                    _statusBadge(status, color),
                  ],
                ),
                if (slot.subjectCode.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(slot.subjectCode,
                      style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted)),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded,
                        size: 14, color: AppColors.accent),
                    const SizedBox(width: 5),
                    Text('${slot.startTime} – ${slot.endTime}',
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent)),
                  ],
                ),
                if (slot.staffName != null && slot.staffName!.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  _metaLine(Icons.person_rounded, slot.staffName!),
                ],
                if (slot.room != null && slot.room!.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  _metaLine(Icons.room_rounded, slot.room!),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaLine(IconData icon, String text) => Row(
        children: [
          Icon(icon, size: 14, color: AppColors.textMuted),
          const SizedBox(width: 5),
          Expanded(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted)),
          ),
        ],
      );

  Widget _statusBadge(_ClsStatus status, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(_statusLabel(status),
            style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                color: color,
                letterSpacing: 0.4)),
      );

  // ── States ─────────────────────────────────────────────────────────

  Widget _holidayCard(String day) => _stateCard(
        icon: Icons.weekend_rounded,
        title: '${_dayNames[day] ?? day} is a holiday',
        subtitle: 'No classes are scheduled for this day. Enjoy your break!',
      );

  Widget _noClassesCard(String day) => _stateCard(
        icon: Icons.event_available_rounded,
        title: 'No classes scheduled',
        subtitle: 'There are no periods scheduled for ${_dayNames[day] ?? day}.',
      );

  Widget _emptyState(String title, String subtitle) =>
      _stateCard(icon: Icons.calendar_month_rounded, title: title, subtitle: subtitle);

  Widget _errorState(Object? error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded,
                size: 46, color: AppColors.danger),
            const SizedBox(height: 14),
            const Text('Could not load timetable',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 6),
            Text('$error',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted)),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _refresh,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stateCard({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 60, left: 30, right: 30),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 40, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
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
