import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../shell/presentation/shell_page.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../admin/data/models/timetable_model.dart';
import '../../../../shared/timetable_pdf_export.dart';
import '../../../../shared/widgets/weekly_timetable_grid.dart';
import '../providers/homework_providers.dart';

class TeacherTimetablePage extends ConsumerStatefulWidget {
  const TeacherTimetablePage({super.key});

  @override
  ConsumerState<TeacherTimetablePage> createState() =>
      _TeacherTimetablePageState();
}

class _TeacherTimetablePageState extends ConsumerState<TeacherTimetablePage> {
  Color get _primary => ref.read(themeTokensProvider).primary;
  Color get _background => ref.read(themeTokensProvider).background;
  Color get _surface => ref.read(themeTokensProvider).surface;
  Color get _text => ref.read(themeTokensProvider).textPrimary;
  Color get _muted => ref.read(themeTokensProvider).textSecondary;
  Color get _border => ref.read(themeTokensProvider).border;
  Color get _lightMaroon => Color.alphaBlend(
      ref.read(themeTokensProvider).primary.withOpacity(0.06),
      ref.read(themeTokensProvider).surface);

  int _selectedDay = DateTime.now().weekday;
  bool _showWeekly = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  static List<String> _days = [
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
    ref.invalidate(teacherTimetableProvider);
    await ref.read(teacherTimetableProvider.future);
  }

  List<TimetableModel> _getDayEntries(
    List<TimetableModel> entries,
  ) {
    final query = _searchQuery.trim().toLowerCase();
    final result = entries.where((entry) {
      final matchesDay = _showWeekly || entry.dayOfWeek == _selectedDay;
      final matchesSearch = query.isEmpty ||
          '${entry.subject} ${entry.classLabel} ${entry.startTime} ${entry.endTime} ${entry.period}'
              .toLowerCase()
              .contains(query);
      return matchesDay && matchesSearch;
    }).toList();

    result.sort((a, b) {
      if (_showWeekly && a.dayOfWeek != b.dayOfWeek) {
        return a.dayOfWeek.compareTo(b.dayOfWeek);
      }
      return a.period.compareTo(b.period);
    });

    return result;
  }

  int? _minutesFromTime(String value) {
    final normalized = value.trim().toUpperCase();

    final match = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)?$',
    ).firstMatch(normalized);

    if (match == null) return null;

    var hour = int.tryParse(match.group(1)!) ?? -1;
    final minute = int.tryParse(match.group(2)!) ?? -1;
    final meridiem = match.group(3);

    if (minute < 0 || minute > 59) return null;

    if (meridiem != null) {
      if (hour < 1 || hour > 12) return null;
      if (meridiem == 'AM' && hour == 12) hour = 0;
      if (meridiem == 'PM' && hour != 12) hour += 12;
    }

    if (hour < 0 || hour > 23) return null;

    return hour * 60 + minute;
  }

  bool _isCurrentPeriod(TimetableModel entry) {
    final now = DateTime.now();

    if (now.weekday != _selectedDay) return false;

    final start = _minutesFromTime(entry.startTime);
    final end = _minutesFromTime(entry.endTime);

    if (start == null || end == null) return false;

    final current = now.hour * 60 + now.minute;

    return current >= start && current < end;
  }

  @override
  Widget build(BuildContext context) {
    final timetableState = ref.watch(teacherTimetableProvider);
    final t = ref.watch(themeTokensProvider);

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: t.header,
        foregroundColor: t.appBarText,
        elevation: 0,
        leading: Builder(
          builder: (headerContext) {
            final isPageRoot = GoRouterState.of(headerContext).uri.path ==
                '/teacher/timetable';
            final showDrawer = isPageRoot;
            return IconButton(
              tooltip: showDrawer ? 'Open navigation menu' : 'Back',
              icon: Icon(
                showDrawer ? Icons.menu_rounded : Icons.arrow_back_rounded,
                color: Colors.white,
              ),
              onPressed: () {
                final currentShell = ShellPage.shellScaffoldKey.currentState;
                final isPageRoot = GoRouterState.of(headerContext).uri.path ==
                    '/teacher/timetable';
                if (isPageRoot) {
                  currentShell?.openDrawer();
                } else if (GoRouter.of(headerContext).canPop()) {
                  GoRouter.of(headerContext).pop();
                } else {
                  GoRouter.of(headerContext).go('/teacher/dashboard');
                }
              },
            );
          },
        ),
        title: Text(
          'My Timetable',
          style: TextStyle(
            color: t.appBarText,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh timetable',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: timetableState.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: _primary),
          ),
          error: (error, stackTrace) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: _lightMaroon,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      Icons.calendar_month_outlined,
                      size: 42,
                      color: _primary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Unable to load your timetable',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _text,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error.toString(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _muted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
          data: (entries) {
            final dayEntries = _getDayEntries(entries);

            return RefreshIndicator(
              color: _primary,
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  _buildSummary(entries),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: dayEntries.isEmpty
                          ? null
                          : () => exportTimetablePdf(
                                name: '',
                                className: 'Assigned Classes',
                                entries: dayEntries
                                    .map(
                                      (entry) => TimetablePdfEntry(
                                        dayOfWeek: entry.dayOfWeek,
                                        period: entry.period,
                                        startTime: entry.startTime,
                                        endTime: entry.endTime,
                                        subject: entry.subject,
                                        details: entry.classLabel,
                                      ),
                                    )
                                    .toList(),
                                fileName: 'teacher-timetable.pdf',
                              ),
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Download PDF'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Weekly Schedule',
                    style: TextStyle(
                      color: _text,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'View your assigned periods by day or for the full week.',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment<bool>(
                          value: false,
                          label: Text('Daily'),
                          icon: Icon(Icons.today_outlined)),
                      ButtonSegment<bool>(
                          value: true,
                          label: Text('Weekly'),
                          icon: Icon(Icons.calendar_view_week_outlined)),
                    ],
                    selected: {_showWeekly},
                    onSelectionChanged: (selection) =>
                        setState(() => _showWeekly = selection.first),
                    style: ButtonStyle(
                        foregroundColor: WidgetStatePropertyAll(_primary)),
                  ),
                  if (!_showWeekly) ...[
                    const SizedBox(height: 12),
                    _buildDaySelector(),
                  ],
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _showWeekly
                          ? null
                          : () => setState(
                              () => _selectedDay = DateTime.now().weekday),
                      icon: const Icon(Icons.today_rounded, size: 18),
                      label: const Text('Today'),
                    ),
                  ),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _searchQuery = value),
                    decoration: InputDecoration(
                      hintText: 'Search subject or class',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchQuery.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                      filled: true,
                      fillColor: _surface,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: _border)),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: _border)),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _showWeekly ? 'All week' : _days[_selectedDay - 1],
                          style: TextStyle(
                            color: _text,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: _lightMaroon,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${dayEntries.length} ${dayEntries.length == 1 ? 'Period' : 'Periods'}',
                          style: TextStyle(
                            color: _primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (entries.isEmpty)
                    _TimetableEmptyState(
                      title: 'No timetable available',
                      message:
                          'Your timetable will appear here once your institution assigns your periods.',
                    )
                  else if (dayEntries.isEmpty)
                    _TimetableEmptyState(
                      title: 'No periods scheduled',
                      message:
                          'There are no timetable entries assigned to you for this day.',
                    )
                  else if (_showWeekly)
                    WeeklyTimetableGrid(
                      entries: dayEntries
                          .map((entry) => <String, dynamic>{
                                'dayOfWeek': entry.dayOfWeek,
                                'period': entry.period,
                                'startTime': entry.startTime,
                                'endTime': entry.endTime,
                                'subject': entry.subject,
                                // The shared parent grid displays this detail
                                // beneath the subject; for teachers it is the
                                // assigned class rather than the teacher name.
                                'teacherName': entry.classLabel,
                              })
                          .toList(),
                      theme: t,
                      className: 'Assigned Classes',
                    )
                  else
                    _buildTimetableTable(dayEntries, showDay: false),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSummary(List<TimetableModel> entries) {
    final todayEntries = entries
        .where((entry) => entry.dayOfWeek == DateTime.now().weekday)
        .length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _primary,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.calendar_month_rounded,
                color: Colors.white, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Weekly schedule',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text('${entries.length} assigned periods',
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Today  $todayEntries',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDaySelector() {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _days.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final dayNumber = index + 1;
          final selected = _selectedDay == dayNumber;

          return ChoiceChip(
            label: Text(_days[index].substring(0, 3)),
            selected: selected,
            showCheckmark: false,
            selectedColor: _primary,
            backgroundColor: _surface,
            side: BorderSide(
              color: selected ? _primary : _border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            labelStyle: TextStyle(
              color: selected ? Colors.white : _text,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
            onSelected: (_) {
              setState(() {
                _selectedDay = dayNumber;
              });
            },
          );
        },
      ),
    );
  }

  Widget _buildTimetableTable(List<TimetableModel> entries,
      {bool showDay = false}) {
    return Container(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStatePropertyAll(_primary),
            headingTextStyle: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
            dataTextStyle: TextStyle(color: _text, fontSize: 13),
            horizontalMargin: 14,
            columnSpacing: 22,
            headingRowHeight: 44,
            dataRowMinHeight: 56,
            dataRowMaxHeight: 64,
            columns: [
              if (showDay) const DataColumn(label: Text('DAY')),
              DataColumn(label: Text('PERIOD')),
              DataColumn(label: Text('TIME')),
              DataColumn(label: Text('SUBJECT')),
              DataColumn(label: Text('CLASS')),
              DataColumn(label: Text('STATUS')),
            ],
            rows: List.generate(entries.length, (index) {
              final entry = entries[index];
              final isCurrent = _isCurrentPeriod(entry);
              return DataRow(
                color: WidgetStatePropertyAll(
                  isCurrent
                      ? _lightMaroon
                      : index.isEven
                          ? _surface
                          : Color.alphaBlend(
                              _primary.withOpacity(0.025), _surface),
                ),
                onSelectChanged: (_) => _showPeriodDetails(entry, isCurrent),
                cells: [
                  if (showDay)
                    DataCell(
                        Text(_days[entry.dayOfWeek.clamp(1, 7).toInt() - 1])),
                  DataCell(Text('P${entry.period}',
                      style: TextStyle(
                          color: _primary, fontWeight: FontWeight.w800))),
                  DataCell(Text('${entry.startTime} – ${entry.endTime}')),
                  DataCell(Text(entry.subject,
                      style: const TextStyle(fontWeight: FontWeight.w700))),
                  DataCell(Text(entry.classLabel.isEmpty
                      ? 'Class not assigned'
                      : entry.classLabel)),
                  DataCell(_statusPill(isCurrent)),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _statusPill(bool isCurrent) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: isCurrent ? _primary : _lightMaroon,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          isCurrent ? 'NOW' : 'SCHEDULED',
          style: TextStyle(
            color: isCurrent ? Colors.white : _primary,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
      );

  void _showPeriodDetails(TimetableModel entry, bool isCurrent) {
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
              Text('Period ${entry.period}',
                  style: TextStyle(
                      color: _primary,
                      fontSize: 19,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              _detailLine(Icons.menu_book_rounded, 'Subject', entry.subject),
              _detailLine(Icons.schedule_rounded, 'Time',
                  '${entry.startTime} – ${entry.endTime}'),
              _detailLine(
                  Icons.groups_outlined,
                  'Class',
                  entry.classLabel.isEmpty
                      ? 'Class not assigned'
                      : entry.classLabel),
              _detailLine(Icons.circle, 'Status',
                  isCurrent ? 'Currently in progress' : 'Scheduled'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailLine(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Icon(icon, color: _primary, size: 20),
            const SizedBox(width: 12),
            Text('$label: ',
                style: TextStyle(color: _muted, fontWeight: FontWeight.w600)),
            Expanded(
              child: Text(value,
                  style: TextStyle(color: _text, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

class _TimetableEmptyState extends StatelessWidget {
  final String title;
  final String message;

  _TimetableEmptyState({
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 38,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE5E7EB),
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              Icons.calendar_today_outlined,
              size: 38,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 17),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: const Color(0xFF202124),
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: const Color(0xFF687386),
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
