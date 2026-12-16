import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../providers/campus_providers.dart';

class AttendancePage extends ConsumerStatefulWidget {
  const AttendancePage({super.key});

  @override
  ConsumerState<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends ConsumerState<AttendancePage> {
  final _searchController = TextEditingController();
  String _query = '';
  String _status = 'ALL';
  String _dateRange = 'All dates';
  DateTime _calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selectedDate;
  List<AttendanceModel>? _cachedSource;
  List<AttendanceModel> _cachedFilteredRecords = const [];
  String? _cachedQuery;
  String? _cachedStatus;
  String? _cachedDateRange;
  static const _dateRanges = [
    'All dates',
    'Last 30 days',
    'Last 90 days',
    'This year'
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(attendanceProvider);
    await ref.read(attendanceProvider.future);
  }

  bool _withinRange(DateTime date) {
    final now = DateTime.now();
    switch (_dateRange) {
      case 'Last 30 days':
        return !date.isBefore(now.subtract(const Duration(days: 30)));
      case 'Last 90 days':
        return !date.isBefore(now.subtract(const Duration(days: 90)));
      case 'This year':
        return date.year == now.year;
      default:
        return true;
    }
  }

  List<AttendanceModel> _filter(List<AttendanceModel> records) {
    if (identical(records, _cachedSource) &&
        _cachedQuery == _query &&
        _cachedStatus == _status &&
        _cachedDateRange == _dateRange) {
      return _cachedFilteredRecords;
    }
    final filtered = records.where((record) {
      final statusMatch =
          _status == 'ALL' || record.status.toUpperCase() == _status;
      final searchable = <String>[
        DateFormat('EEE, dd MMM yyyy').format(record.date),
        record.status,
        record.session,
        record.session == 'EVENING' ? 'Evening' : 'Morning',
        record.gate ?? '',
        if (record.checkIn != null)
          DateFormat('hh:mm a').format(record.checkIn!),
        if (record.checkOut != null)
          DateFormat('hh:mm a').format(record.checkOut!),
      ];
      final queryMatch = _query.isEmpty ||
          searchable.any((s) => s.toLowerCase().contains(_query));
      return statusMatch && _withinRange(record.date) && queryMatch;
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    _cachedSource = records;
    _cachedQuery = _query;
    _cachedStatus = _status;
    _cachedDateRange = _dateRange;
    return _cachedFilteredRecords = filtered;
  }

  Color _statusColor(ThemeTokens t, String status) {
    switch (status.toUpperCase()) {
      case 'PRESENT':
        return t.success;
      case 'ABSENT':
        return t.danger;
      case 'LATE':
        return t.warning;
      default:
        return t.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final attendance = ref.watch(attendanceProvider);
    final isParent =
        ref.watch(authProvider).user?.role.toUpperCase() == 'PARENT';
    return Scaffold(
      drawer: const AppDrawer(),
      backgroundColor: t.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: t.appBar,
        foregroundColor: isParent ? Colors.white : t.appBarText,
        iconTheme: IconThemeData(color: isParent ? Colors.white : t.appBarIcon),
        elevation: 0,
        leading: Builder(
          builder: (drawerContext) => IconButton(
            tooltip: 'Open navigation menu',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => Scaffold.of(drawerContext).openDrawer(),
          ),
        ),
        title: Text(
          isParent ? 'Child Attendance' : 'My Attendance',
          style: TextStyle(
            color: isParent ? Colors.white : t.appBarText,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
              tooltip: 'Refresh attendance',
              onPressed: _refresh,
              icon: Icon(Icons.refresh_rounded,
                  color: isParent ? Colors.white : t.appBarIcon)),
          const SizedBox(width: 4),
        ],
      ),
      body: attendance.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.primary)),
        error: (error, _) => _errorView(t, error),
        data: (data) {
          final records = _filter(data.records);
          if (_selectedDate == null && data.records.isNotEmpty) {
            final latestDate = data.records
                .map((record) => record.date)
                .reduce((a, b) => a.isAfter(b) ? a : b);
            _selectedDate = DateTime(
              latestDate.year,
              latestDate.month,
              latestDate.day,
            );
            _calendarMonth =
                DateTime(latestDate.year, latestDate.month);
          }
          final counts = <String, int>{'PRESENT': 0, 'ABSENT': 0, 'LATE': 0};
          for (final record in data.records) {
            final status = record.status.toUpperCase();
            if (counts.containsKey(status)) {
              counts[status] = counts[status]! + 1;
            }
          }
          final present = counts['PRESENT']!;
          final absent = counts['ABSENT']!;
          final late = counts['LATE']!;
          return RefreshIndicator(
            color: t.primary,
            onRefresh: _refresh,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxWidth =
                    constraints.maxWidth > 760 ? 760.0 : constraints.maxWidth;
                return Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: maxWidth,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      children: [
                        _overview(t, data, present),
                        const SizedBox(height: 12),
                        LayoutBuilder(builder: (context, box) {
                          final w = box.maxWidth;
                          final cardWidth = w >= 560
                              ? (w - 20) / 3
                              : w < 340
                                  ? w
                                  : (w - 10) / 2;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _stat(t, cardWidth, 'PRESENT', present,
                                  t.success, Icons.check_circle_outline),
                              _stat(t, cardWidth, 'ABSENT', absent, t.danger,
                                  Icons.cancel_outlined),
                              _stat(t, cardWidth, 'LATE', late, t.warning,
                                  Icons.schedule_rounded),
                            ],
                          );
                        }),
                        const SizedBox(height: 18),
                        Row(children: [
                          Expanded(
                            child: Text(
                              'Attendance history',
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            '${records.length} sessions',
                            style: TextStyle(color: t.textMuted, fontSize: 12),
                          ),
                        ]),
                        const SizedBox(height: 10),
                        _filters(t),
                        const SizedBox(height: 10),
                        if (records.isEmpty) _emptyView(t),
                        _attendanceCalendar(t, records),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _overview(ThemeTokens t, AttendanceData data, int present) {
    final percent = data.percent.clamp(0, 100);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: t.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text('Attendance overview',
                  style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w800))),
          Text('$percent%',
              style: TextStyle(
                  color: t.primary, fontSize: 22, fontWeight: FontWeight.w900)),
        ]),
        const SizedBox(height: 9),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
              value: percent / 100,
              minHeight: 8,
              backgroundColor: t.primary.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(t.primary)),
        ),
        const SizedBox(height: 7),
        Text('$present present out of ${data.total} recorded sessions',
            style: TextStyle(color: t.textMuted, fontSize: 12)),
      ]),
    );
  }

  Widget _stat(ThemeTokens t, double width, String status, int value,
      Color color, IconData icon) {
    final selected = _status == status;
    final label = status[0] + status.substring(1).toLowerCase();
    return SizedBox(
      width: width,
      child: Material(
        color: selected ? color.withValues(alpha: 0.08) : t.surface,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => setState(() => _status = selected ? 'ALL' : status),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: selected ? color : t.border)),
            child: Row(children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('$value',
                        style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w900)),
                    Text(label,
                        style: TextStyle(color: t.textMuted, fontSize: 11)),
                  ])),
              if (selected)
                Icon(Icons.filter_alt_rounded, size: 16, color: color),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _filters(ThemeTokens t) => Column(children: [
        TextField(
          controller: _searchController,
          onChanged: (value) =>
              setState(() => _query = value.trim().toLowerCase()),
          style: TextStyle(color: t.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Search date, status or gate',
            hintStyle: TextStyle(color: t.textMuted, fontSize: 13),
            prefixIcon: Icon(Icons.search_rounded, color: t.textMuted),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                    icon: Icon(Icons.close_rounded, color: t.textMuted),
                  ),
            filled: true,
            fillColor: t.surface,
            contentPadding: const EdgeInsets.symmetric(vertical: 11),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: t.border)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: t.border)),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                  children: ['ALL', 'PRESENT', 'ABSENT', 'LATE'].map((value) {
                final selected = value == _status;
                final label = value == 'ALL'
                    ? 'All'
                    : value[0] + value.substring(1).toLowerCase();
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(label),
                    selected: selected,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    selectedColor: t.primary,
                    backgroundColor: t.surface,
                    side: BorderSide(color: selected ? t.primary : t.border),
                    labelStyle: TextStyle(
                        color: selected ? Colors.white : t.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700),
                    onSelected: (_) => setState(() => _status = value),
                  ),
                );
              }).toList()),
            ),
          ),
          const SizedBox(width: 7),
          SizedBox(
            width: 128,
            child: DropdownButtonFormField<String>(
              initialValue: _dateRange,
              isExpanded: true,
              decoration: InputDecoration(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
                filled: true,
                fillColor: t.surface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: t.border)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: t.border)),
              ),
              style: TextStyle(color: t.textPrimary, fontSize: 11),
              items: _dateRanges
                  .map((value) => DropdownMenuItem(
                      value: value,
                      child: Text(value, overflow: TextOverflow.ellipsis)))
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _dateRange = value);
              },
            ),
          ),
        ]),
      ]);

  Widget _attendanceCalendar(
    ThemeTokens t,
    List<AttendanceModel> records,
  ) {
    final recordsByDay = <String, List<AttendanceModel>>{};
    for (final record in records) {
      recordsByDay.putIfAbsent(_dayKey(record.date), () => []).add(record);
    }

    final firstDay = DateTime(_calendarMonth.year, _calendarMonth.month, 1);
    final leadingDays = firstDay.weekday - 1;
    final daysInMonth =
        DateTime(_calendarMonth.year, _calendarMonth.month + 1, 0).day;
    final selectedDate = _selectedDate ?? DateTime.now();
    final selectedRecords =
        recordsByDay[_dayKey(selectedDate)] ?? const <AttendanceModel>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: t.border),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _changeCalendarMonth(-1),
                    icon: Icon(Icons.chevron_left_rounded, color: t.textPrimary),
                  ),
                  Expanded(
                    child: Text(
                      DateFormat('MMMM yyyy').format(_calendarMonth),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _changeCalendarMonth(1),
                    icon:
                        Icon(Icons.chevron_right_rounded, color: t.textPrimary),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
                    .map(
                      (day) => Expanded(
                        child: Center(
                          child: Text(
                            day,
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: leadingDays + daysInMonth,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  childAspectRatio: 1,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 2,
                ),
                itemBuilder: (context, index) {
                  if (index < leadingDays) return const SizedBox.shrink();
                  final day = index - leadingDays + 1;
                  final date = DateTime(
                    _calendarMonth.year,
                    _calendarMonth.month,
                    day,
                  );
                  final dayRecords =
                      recordsByDay[_dayKey(date)] ?? const <AttendanceModel>[];
                  final selected = _sameDay(date, selectedDate);
                  final statusColor = dayRecords.isEmpty
                      ? t.textMuted
                      : _statusColor(t, dayRecords.first.status);

                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => setState(() => _selectedDate = date),
                      child: Center(
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected
                                ? t.primary
                                : dayRecords.isEmpty
                                    ? Colors.transparent
                                    : statusColor.withValues(alpha: 0.12),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Text(
                                '$day',
                                style: TextStyle(
                                  color: selected
                                      ? Colors.white
                                      : dayRecords.isEmpty
                                          ? t.textPrimary
                                          : statusColor,
                                  fontSize: 12,
                                  fontWeight: selected || dayRecords.isNotEmpty
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                ),
                              ),
                              if (dayRecords.length > 1)
                                Positioned(
                                  bottom: 3,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? t.primary
                                          : t.surface,
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: dayRecords.take(2).map(
                                        (record) {
                                          return Container(
                                            width: 4,
                                            height: 4,
                                            margin:
                                                const EdgeInsets.only(right: 1),
                                            decoration: BoxDecoration(
                                              color: selected
                                                  ? Colors.white
                                                  : _statusColor(
                                                      t, record.status),
                                              shape: BoxShape.circle,
                                            ),
                                          );
                                        },
                                      ).toList(),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 14,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _calendarLegend(t, 'Present', t.success),
                  _calendarLegend(t, 'Absent', t.danger),
                  _calendarLegend(t, 'Late', t.warning),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          DateFormat('EEEE, dd MMM yyyy').format(selectedDate),
          style: TextStyle(
            color: t.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        if (selectedRecords.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: t.border),
            ),
            child: Text(
              'No attendance recorded for this day.',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.textMuted, fontSize: 12),
            ),
          )
        else
          ...selectedRecords.map(
            (record) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _record(t, record),
            ),
          ),
      ],
    );
  }

  Widget _calendarLegend(ThemeTokens t, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(color: t.textMuted, fontSize: 10)),
      ],
    );
  }

  void _changeCalendarMonth(int amount) {
    final next = DateTime(
      _calendarMonth.year,
      _calendarMonth.month + amount,
    );
    setState(() {
      _calendarMonth = next;
      _selectedDate = next;
    });
  }

  String _dayKey(DateTime date) =>
      '${date.year}-${date.month}-${date.day}';

  bool _sameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  Widget _record(ThemeTokens t, AttendanceModel record) {
    final status = record.status.toUpperCase();
    final color = _statusColor(t, status);
    final inTime = record.checkIn == null
        ? '--'
        : DateFormat('hh:mm a').format(record.checkIn!);
    final outTime = record.checkOut == null
        ? '--'
        : DateFormat('hh:mm a').format(record.checkOut!);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: t.border)),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10)),
          child: Icon(Icons.calendar_today_rounded, color: color, size: 17),
        ),
        const SizedBox(width: 10),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(DateFormat('EEE, dd MMM yyyy').format(record.date),
              style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Wrap(spacing: 9, runSpacing: 3, children: [
            _meta(
              t,
              Icons.wb_sunny_outlined,
              record.session == 'EVENING' ? 'Evening' : 'Morning',
            ),
            _meta(t, Icons.login_rounded, 'In $inTime'),
            _meta(t, Icons.logout_rounded, 'Out $outTime'),
            if (record.gate?.trim().isNotEmpty == true)
              _meta(t, Icons.meeting_room_outlined, record.gate!),
          ]),
        ])),
        const SizedBox(width: 7),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(20)),
          child: Text(status.replaceAll('_', ' '),
              style: TextStyle(
                  color: color, fontSize: 10, fontWeight: FontWeight.w800)),
        ),
      ]),
    );
  }

  Widget _meta(ThemeTokens t, IconData icon, String value) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: t.textMuted),
          const SizedBox(width: 3),
          Text(value, style: TextStyle(color: t.textMuted, fontSize: 10))
        ],
      );

  Widget _emptyView(ThemeTokens t) {
    final filtered =
        _status != 'ALL' || _dateRange != 'All dates' || _query.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.border)),
      child: Column(children: [
        Icon(filtered ? Icons.filter_alt_off_rounded : Icons.event_busy_rounded,
            size: 34, color: t.textMuted),
        const SizedBox(height: 8),
        Text(filtered ? 'No matching attendance records' : 'No records yet',
            textAlign: TextAlign.center,
            style:
                TextStyle(color: t.textPrimary, fontWeight: FontWeight.w700)),
        if (filtered)
          TextButton(
            onPressed: () {
              _searchController.clear();
              setState(() {
                _query = '';
                _status = 'ALL';
                _dateRange = 'All dates';
              });
            },
            child: Text('Clear filters', style: TextStyle(color: t.primary)),
          ),
      ]),
    );
  }

  Widget _errorView(ThemeTokens t, Object error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.error_outline_rounded, size: 42, color: t.danger),
            const SizedBox(height: 10),
            Text('Unable to load attendance',
                style: TextStyle(
                    color: t.textPrimary, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('$error',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(color: t.textMuted, fontSize: 12)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _refresh,
              style: FilledButton.styleFrom(
                  backgroundColor: t.buttonPrimary,
                  foregroundColor: t.buttonText),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ]),
        ),
      );
}
