import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../../../shared/widgets/weekly_timetable_grid.dart';
import '../../../../shared/timetable_pdf_export.dart';
import '../providers/student_dashboard_provider.dart';

class StudentTimetablePage extends ConsumerStatefulWidget {
  const StudentTimetablePage({super.key});

  @override
  ConsumerState<StudentTimetablePage> createState() =>
      _StudentTimetablePageState();
}

class _StudentTimetablePageState extends ConsumerState<StudentTimetablePage> {
  final _searchController = TextEditingController();
  String _query = '';
  int _selectedDay = DateTime.now().weekday;
  bool _showWeekly = false;

  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_showWeekly) {
      ref.invalidate(studentTimetableWeekProvider);
      await ref.read(studentTimetableWeekProvider.future);
      return;
    }
    ref.invalidate(studentTimetableForDayProvider(_selectedDay));
    await ref.read(studentTimetableForDayProvider(_selectedDay).future);
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final timetable = _showWeekly
        ? ref.watch(studentTimetableWeekProvider)
        : ref.watch(studentTimetableForDayProvider(_selectedDay));

    return Scaffold(
      drawer: const AppDrawer(),
      backgroundColor: t.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: t.appBar,
        foregroundColor: t.appBarText,
        iconTheme: IconThemeData(color: t.appBarIcon),
        leading: Builder(
          builder: (drawerContext) => IconButton(
            tooltip: 'Open navigation menu',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => Scaffold.of(drawerContext).openDrawer(),
          ),
        ),
        title: Text(
          'My Timetable',
          style: TextStyle(color: t.appBarText, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh timetable',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: timetable.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: t.primary),
          ),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.event_busy_rounded, size: 44, color: t.textMuted),
                  const SizedBox(height: 12),
                  Text(
                    'Unable to load your timetable',
                    style: TextStyle(
                      color: t.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Check your connection and try again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: t.textMuted),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                    style: FilledButton.styleFrom(
                      backgroundColor: t.buttonPrimary,
                      foregroundColor: t.buttonText,
                    ),
                  ),
                ],
              ),
            ),
          ),
          data: (schedule) {
            final query = _query.trim().toLowerCase();
            final periods = schedule.items.where((period) {
              if (query.isEmpty) return true;
              return [
                period['subject'],
                period['teacherName'],
                period['startTime'],
                period['endTime'],
                period['period'],
              ].any((value) =>
                  value?.toString().toLowerCase().contains(query) ?? false);
            }).toList()
              ..sort((a, b) {
                if (_showWeekly) {
                  final day = ((a['dayOfWeek'] as num?)?.toInt() ?? 0)
                      .compareTo((b['dayOfWeek'] as num?)?.toInt() ?? 0);
                  if (day != 0) return day;
                }
                return _periodNumber(a).compareTo(_periodNumber(b));
              });

            return RefreshIndicator(
              color: t.primary,
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (!_showWeekly)
                    _DaySummary(
                      dayOfWeek: schedule.dayOfWeek,
                      className: schedule.classRoom?['name']?.toString(),
                      section: schedule.classRoom?['section']?.toString(),
                      count: schedule.items.length,
                      t: t,
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(
                        'Weekly schedule · ${schedule.items.length} periods',
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: periods.isEmpty
                          ? null
                          : () => exportTimetablePdf(
                                name: '',
                                className: [
                                  schedule.classRoom?['name'],
                                  schedule.classRoom?['section'],
                                ]
                                    .where((value) =>
                                        value != null &&
                                        value.toString().isNotEmpty)
                                    .join(' '),
                                entries: periods.map((period) {
                                  return TimetablePdfEntry(
                                    dayOfWeek: (period['dayOfWeek'] as num?)
                                            ?.toInt() ??
                                        schedule.dayOfWeek ??
                                        1,
                                    period:
                                        (period['period'] as num?)?.toInt() ??
                                            int.tryParse(
                                                period['period']?.toString() ??
                                                    '') ??
                                            0,
                                    startTime:
                                        period['startTime']?.toString() ?? '',
                                    endTime:
                                        period['endTime']?.toString() ?? '',
                                    subject:
                                        period['subject']?.toString() ?? '',
                                    details:
                                        period['teacherName']?.toString() ?? '',
                                  );
                                }).toList(),
                                fileName: 'student-timetable.pdf',
                              ),
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Download PDF'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment<bool>(
                        value: false,
                        label: Text('Daily'),
                        icon: Icon(Icons.today_outlined),
                      ),
                      ButtonSegment<bool>(
                        value: true,
                        label: Text('Weekly'),
                        icon: Icon(Icons.calendar_view_week_outlined),
                      ),
                    ],
                    selected: {_showWeekly},
                    onSelectionChanged: (selection) =>
                        setState(() => _showWeekly = selection.first),
                    style: ButtonStyle(
                      foregroundColor: WidgetStatePropertyAll(t.primary),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (!_showWeekly)
                    SizedBox(
                      height: 42,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _days.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final day = index + 1;
                          final selected = _selectedDay == day;
                          return ChoiceChip(
                            label: Text(_days[index].substring(0, 3)),
                            selected: selected,
                            showCheckmark: false,
                            selectedColor: t.primary,
                            backgroundColor: t.surface,
                            side: BorderSide(color: t.border),
                            labelStyle: TextStyle(
                              color: selected ? Colors.white : t.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                            onSelected: (_) =>
                                setState(() => _selectedDay = day),
                          );
                        },
                      ),
                    ),
                  if (!_showWeekly) const SizedBox(height: 14),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Search subject, teacher, or time',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                            ),
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: t.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: t.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (periods.isEmpty)
                    _EmptySchedule(t: t, filtered: query.isNotEmpty)
                  else if (_showWeekly)
                    WeeklyTimetableGrid(
                      entries: periods,
                      theme: t,
                      className: [
                        schedule.classRoom?['name'],
                        schedule.classRoom?['section'],
                      ]
                          .where((value) =>
                              value != null && value.toString().isNotEmpty)
                          .join(' '),
                    )
                  else
                    _StudentTimetableTable(
                      periods: periods,
                      t: t,
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  int _periodNumber(Map<String, dynamic> period) =>
      int.tryParse(period['period']?.toString() ?? '') ?? 0;
}

class _DaySummary extends StatelessWidget {
  const _DaySummary({
    required this.dayOfWeek,
    required this.className,
    required this.section,
    required this.count,
    required this.t,
  });

  final int? dayOfWeek;
  final String? className;
  final String? section;
  final int count;
  final ThemeTokens t;

  @override
  Widget build(BuildContext context) {
    final day = dayOfWeek != null && dayOfWeek! >= 1 && dayOfWeek! <= 7
        ? const [
            'Monday',
            'Tuesday',
            'Wednesday',
            'Thursday',
            'Friday',
            'Saturday',
            'Sunday',
          ][dayOfWeek! - 1]
        : 'Today';
    final classLabel = [className, section]
        .where((value) => value != null && value.trim().isNotEmpty)
        .join(' • ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: t.primaryGradient,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.calendar_month_rounded,
              color: Colors.white, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(day,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
                if (classLabel.isNotEmpty)
                  Text(classLabel,
                      style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count ${count == 1 ? 'period' : 'periods'}',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _StudentTimetableTable extends StatelessWidget {
  const _StudentTimetableTable({
    required this.periods,
    required this.t,
  });

  final List<Map<String, dynamic>> periods;
  final ThemeTokens t;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStatePropertyAll(t.primary),
            headingTextStyle: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
            dataTextStyle: TextStyle(color: t.textPrimary, fontSize: 13),
            horizontalMargin: 14,
            columnSpacing: 22,
            headingRowHeight: 44,
            dataRowMinHeight: 56,
            dataRowMaxHeight: 64,
            columns: [
              const DataColumn(label: Text('PERIOD')),
              DataColumn(label: Text('TIME')),
              DataColumn(label: Text('SUBJECT')),
              DataColumn(label: Text('TEACHER')),
            ],
            rows: List.generate(periods.length, (index) {
              final period = periods[index];
              final number = period['period']?.toString() ?? '—';
              final start = period['startTime']?.toString() ?? '';
              final end = period['endTime']?.toString() ?? '';
              final time = [start, end]
                  .where((value) => value.trim().isNotEmpty)
                  .join(' – ');
              final subject = period['subject']?.toString() ?? 'Subject';
              final teacher =
                  period['teacherName']?.toString() ?? 'Not assigned';

              return DataRow(
                color: WidgetStatePropertyAll(
                  index.isEven ? t.surface : t.surfaceAlt,
                ),
                onSelectChanged: (_) => _showPeriodDetails(
                  context,
                  t: t,
                  period: number,
                  time: time,
                  subject: subject,
                  teacher: teacher,
                ),
                cells: [
                  DataCell(Text(number,
                      style: TextStyle(
                          color: t.primary, fontWeight: FontWeight.w800))),
                  DataCell(Text(time.isEmpty ? '—' : time)),
                  DataCell(Text(subject,
                      style: const TextStyle(fontWeight: FontWeight.w700))),
                  DataCell(Text(teacher)),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }

  void _showPeriodDetails(
    BuildContext context, {
    required ThemeTokens t,
    required String period,
    required String time,
    required String subject,
    required String teacher,
  }) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Period $period',
                  style: TextStyle(
                      color: t.primary,
                      fontSize: 19,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              _detailLine(Icons.menu_book_rounded, 'Subject', subject, t),
              _detailLine(Icons.schedule_rounded, 'Time', time, t),
              _detailLine(Icons.person_outline_rounded, 'Teacher', teacher, t),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailLine(
          IconData icon, String label, String value, ThemeTokens t) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Icon(icon, color: t.primary, size: 20),
            const SizedBox(width: 12),
            Text('$label: ',
                style:
                    TextStyle(color: t.textMuted, fontWeight: FontWeight.w600)),
            Expanded(
              child: Text(value.isEmpty ? '—' : value,
                  style: TextStyle(
                      color: t.textPrimary, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

class _EmptySchedule extends StatelessWidget {
  const _EmptySchedule({required this.t, required this.filtered});

  final ThemeTokens t;
  final bool filtered;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: t.surface,
          border: Border.all(color: t.border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(Icons.event_note_rounded, size: 38, color: t.textMuted),
            const SizedBox(height: 10),
            Text(
              filtered ? 'No matching periods' : 'No timetable available',
              style:
                  TextStyle(color: t.textPrimary, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              filtered
                  ? 'Try another search term.'
                  : 'Your periods will appear here when they are assigned.',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.textMuted, fontSize: 12),
            ),
          ],
        ),
      );
}
