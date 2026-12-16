import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../shared/timetable_pdf_export.dart';
import '../../../../shared/widgets/weekly_timetable_grid.dart';

import 'package:conect_mobile/features/shell/presentation/shell_page.dart';
import 'package:conect_mobile/shared/widgets/app_drawer.dart';
import 'package:conect_mobile/features/notifications/presentation/widgets/notification_bell.dart';

import '../../data/models/parent_dashboard_model.dart';
import '../providers/parent_dashboard_provider.dart';

class ParentDashboardPage extends ConsumerWidget {
  const ParentDashboardPage({super.key});

  static Color get primary => AppColors.primary;
  static Color get background => AppColors.background;
  static Color get textDark => AppColors.textPrimary;
  static Color get muted => AppColors.textMuted;

  String money(int amount) {
    return '₹${amount.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (match) => ',',
        )}';
  }

  String formatDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return 'Date unavailable';

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final childrenAsync = ref.watch(parentChildrenProvider);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Open navigation menu',
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () => ShellPage.shellScaffoldKey.currentState?.openDrawer(),
        ),
        title: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Parent Portal',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 3),
            Text(
              'Your children’s academic overview',
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: NotificationBell(
              iconColor: Colors.white,
              buttonColor: Colors.transparent,
            ),
          ),
        ],
      ),
      backgroundColor: background,
      body: SafeArea(
        child: childrenAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) => _ErrorView(
            message: error.toString(),
            onRetry: () => ref.invalidate(parentChildrenProvider),
          ),
          data: (children) {
            if (children.isEmpty) {
              return _ErrorView(
                message:
                    'No students are linked to this parent account yet. Please contact your school.',
                onRetry: () => ref.invalidate(parentChildrenProvider),
              );
            }

            final storedId = ref.watch(selectedParentChildIdProvider);
            final selectedChild = children.firstWhere(
              (child) => child['id']?.toString() == storedId,
              orElse: () => children.first,
            );
            final studentId = selectedChild['id']?.toString() ?? '';
            if (studentId.isEmpty) {
              return _ErrorView(
                message: 'Could not identify the selected student.',
                onRetry: () => ref.invalidate(parentChildrenProvider),
              );
            }

            final dashboard = ref.watch(parentDashboardProvider(studentId));
            return dashboard.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => _ErrorView(
                message: error.toString(),
                onRetry: () => ref.invalidate(
                  parentDashboardProvider(studentId),
                ),
              ),
              data: (data) => RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(parentChildrenProvider);
                  ref.invalidate(parentDashboardProvider(studentId));
                  await ref.read(parentDashboardProvider(studentId).future);
                },
                child: _buildContent(
                  context,
                  data,
                  children,
                  studentId,
                  (id) => ref
                      .read(selectedParentChildIdProvider.notifier)
                      .state = id,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    ParentDashboardModel data,
    List<Map<String, dynamic>> children,
    String selectedChildId,
    ValueChanged<String> onChildSelected,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 850;

        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(22),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1250),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 25),

                  _buildStudentCard(
                    data.student,
                    children,
                    selectedChildId,
                    onChildSelected,
                  ),
                  const SizedBox(height: 24),

                  _sectionTitle('Class Timetable'),
                  const SizedBox(height: 12),
                  _parentTimetableCard(context, selectedChildId),
                  const SizedBox(height: 26),

                  _sectionTitle('Academic Overview'),
                  const SizedBox(height: 14),

                  GridView.count(
                    crossAxisCount: wide ? 4 : 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: wide ? 1.45 : 1.35,
                    children: [
                      _StatCard(
                        title: 'Attendance',
                        value: '${data.attendance.percent}%',
                        subtitle:
                            '${data.attendance.presentDays}/${data.attendance.totalDays} days present',
                        icon: Icons.fact_check_outlined,
                        color: const Color(0xFF16865C),
                      ),
                      _StatCard(
                        title: 'Pending Fees',
                        value: money(data.fees.totalPending),
                        subtitle: '${data.fees.pendingCount} pending fees',
                        icon: Icons.account_balance_wallet_outlined,
                        color: const Color(0xFFE28B26),
                      ),
                      _StatCard(
                        title: 'Homework',
                        value: '${data.homework.pendingCount}',
                        subtitle: 'Pending assignments',
                        icon: Icons.menu_book_outlined,
                        color: const Color(0xFF7257C7),
                      ),
                      _StatCard(
                        title: 'Messages',
                        value: '${data.unreadMessages}',
                        subtitle: 'Unread messages',
                        icon: Icons.mark_email_unread_outlined,
                        color: const Color(0xFF2584BD),
                      ),
                    ],
                  ),

                  const SizedBox(height: 26),

                  _sectionTitle("Today's Attendance"),
                  const SizedBox(height: 12),
                  _attendanceCard(data.attendance),

                  const SizedBox(height: 26),

                  _sectionTitle('Fee Summary'),
                  const SizedBox(height: 12),
                  _feeCard(data.fees),

                  const SizedBox(height: 26),

                  _sectionTitle('Pending Homework'),
                  const SizedBox(height: 12),
                  _homeworkCard(data.homework),

                  const SizedBox(height: 26),

                  _sectionTitle('Upcoming Events'),
                  const SizedBox(height: 12),
                  _eventsCard(data.events),

                  const SizedBox(height: 26),

                  // Discipline History
                  _sectionTitle('Student Discipline'),
                  const SizedBox(height: 12),
                  _buildDisciplineCard(context),

                  const SizedBox(height: 26),

                  _buildFooter(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _parentTimetableCard(BuildContext context, String studentId) {
    var showWeekly = false;
    var selectedDay = DateTime.now().weekday;
    var query = '';
    return StatefulBuilder(
      builder: (context, setLocalState) => Consumer(
        builder: (context, ref, _) {
          final schedule = showWeekly
              ? ref.watch(parentTimetableProvider(studentId))
              : ref.watch(parentDailyTimetableProvider((
                  studentId: studentId,
                  dayOfWeek: selectedDay,
                )));
          Future<void> refreshTimetable() async {
            if (showWeekly) {
              ref.invalidate(parentTimetableProvider(studentId));
              await ref.read(parentTimetableProvider(studentId).future);
            } else {
              final params = (studentId: studentId, dayOfWeek: selectedDay);
              ref.invalidate(parentDailyTimetableProvider(params));
              await ref.read(parentDailyTimetableProvider(params).future);
            }
          }
          return schedule.when(
          loading: () => const Card(
            child: Padding(
              padding: EdgeInsets.all(22),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (error, _) => Card(
            child: ListTile(
              leading: const Icon(Icons.error_outline, color: Colors.red),
              title: const Text('Unable to load timetable'),
              subtitle: Text(error.toString()),
              trailing: IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: refreshTimetable,
              ),
            ),
          ),
          data: (data) {
            final items = (data['items'] as List? ?? const [])
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .where((item) {
                  if (!showWeekly &&
                      (int.tryParse(item['dayOfWeek']?.toString() ?? '') ??
                              selectedDay) !=
                          selectedDay) {
                    return false;
                  }
                  if (query.trim().isEmpty) return true;
                  return [
                    item['subject'],
                    item['teacherName'],
                    item['startTime'],
                    item['endTime'],
                    item['period'],
                  ].any((value) => value
                      ?.toString()
                      .toLowerCase()
                      .contains(query.trim().toLowerCase()) ?? false);
                })
                .toList()
              ..sort((a, b) {
                if (showWeekly) {
                  final day = (int.tryParse(a['dayOfWeek']?.toString() ?? '') ?? 0)
                      .compareTo(int.tryParse(b['dayOfWeek']?.toString() ?? '') ?? 0);
                  if (day != 0) return day;
                }
                return (int.tryParse(a['period']?.toString() ?? '') ?? 0)
                    .compareTo(int.tryParse(b['period']?.toString() ?? '') ?? 0);
              });
            final room = data['classRoom'] is Map
                ? Map<String, dynamic>.from(data['classRoom'] as Map)
                : <String, dynamic>{};
            final classLabel = [room['name'], room['section']]
                .where((value) => value != null && value.toString().isNotEmpty)
                .join(' · ');
            return Card(
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                    child: Row(children: [
                      Expanded(
                          child: Text(
                              classLabel.isEmpty ? 'Student class' : classLabel,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700))),
                      IconButton(
                        tooltip: 'Download timetable PDF',
                        onPressed: items.isEmpty
                            ? null
                            : () => exportTimetablePdf(
                                  name: '',
                                  className: classLabel,
                                  entries: items.map((item) {
                                    return TimetablePdfEntry(
                                      dayOfWeek: int.tryParse(
                                            item['dayOfWeek']?.toString() ?? '',
                                          ) ??
                                          1,
                                      period: int.tryParse(
                                            item['period']?.toString() ?? '',
                                          ) ??
                                          0,
                                      startTime:
                                          item['startTime']?.toString() ?? '',
                                      endTime:
                                          item['endTime']?.toString() ?? '',
                                      subject:
                                          item['subject']?.toString() ?? '',
                                      details:
                                          item['teacherName']?.toString() ?? '',
                                    );
                                  }).toList(),
                                  fileName: 'parent-child-timetable.pdf',
                                ),
                        icon: const Icon(Icons.download_rounded),
                      ),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(
                              value: false,
                              label: Text('Daily'),
                              icon: Icon(Icons.today_outlined),
                            ),
                            ButtonSegment(
                              value: true,
                              label: Text('Weekly'),
                              icon: Icon(Icons.calendar_view_week_outlined),
                            ),
                          ],
                          selected: {showWeekly},
                          onSelectionChanged: (selection) => setLocalState(
                            () => showWeekly = selection.first,
                          ),
                          style: ButtonStyle(
                            foregroundColor:
                                WidgetStatePropertyAll(primary),
                          ),
                        ),
                        if (!showWeekly) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 40,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: 7,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 7),
                              itemBuilder: (context, index) {
                                final day = index + 1;
                                final selected = day == selectedDay;
                                return ChoiceChip(
                                  label: Text(const [
                                    'Mon',
                                    'Tue',
                                    'Wed',
                                    'Thu',
                                    'Fri',
                                    'Sat',
                                    'Sun',
                                  ][index]),
                                  selected: selected,
                                  showCheckmark: false,
                                  selectedColor: primary,
                                  labelStyle: TextStyle(
                                    color: selected ? Colors.white : textDark,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  onSelected: (_) => setLocalState(
                                    () => selectedDay = day,
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        TextField(
                          onChanged: (value) =>
                              setLocalState(() => query = value),
                          decoration: InputDecoration(
                            hintText: 'Search subject, teacher, or time',
                            prefixIcon: const Icon(Icons.search_rounded),
                            isDense: true,
                            filled: true,
                            fillColor: AppColors.background,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          showWeekly
                              ? 'Weekly schedule · ${items.length} periods'
                              : '${_weekDay(selectedDay)} schedule · ${items.length} periods',
                          style: TextStyle(
                            color: textDark,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                          'No published timetable is available for this class yet.'),
                    )
                  else if (showWeekly)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                      child: WeeklyTimetableGrid(
                        entries: items,
                        theme: ref.watch(themeTokensProvider),
                        className: classLabel,
                      ),
                    )
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: WidgetStatePropertyAll(primary),
                        headingTextStyle: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700),
                        columns: [
                          DataColumn(label: Text('PERIOD')),
                          DataColumn(label: Text('TIME')),
                          DataColumn(label: Text('SUBJECT')),
                          DataColumn(label: Text('TEACHER')),
                        ],
                        rows: items
                            .map((item) => DataRow(cells: [
                                  DataCell(
                                      Text(item['period']?.toString() ?? '—')),
                                  DataCell(Text(
                                      '${item['startTime'] ?? ''} – ${item['endTime'] ?? ''}')),
                                  DataCell(
                                      Text(item['subject']?.toString() ?? '—')),
                                  DataCell(Text(
                                      item['teacherName']?.toString() ??
                                          'Not assigned')),
                                ]))
                            .toList(),
                      ),
                    ),
                ],
              ),
            );
          },
          );
        },
      ),
    );
  }

  String _weekDay(dynamic value) {
    final day =
        value is num ? value.toInt() : int.tryParse(value?.toString() ?? '');
    if (day == null || day < 1 || day > 7) return '—';
    return const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][day - 1];
  }

  // Parent dashboard header with drawer button.
  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          child: IconButton(
            tooltip: 'Open navigation menu',
            onPressed: () {
              shellScaffoldKey.currentState?.openDrawer();
            },
            icon: Icon(
              Icons.menu_rounded,
              color: AppColors.textPrimary,
              size: 25,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          height: 46,
          width: 46,
          decoration: BoxDecoration(
            color: primary,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            Icons.school_rounded,
            color: Colors.white,
            size: 25,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Parent Portal',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'Your child’s academic overview',
                style: TextStyle(fontSize: 12, color: muted),
              ),
            ],
          ),
        ),
        NotificationBell(
          iconColor: textDark,
          buttonColor: Colors.white,
        ),
      ],
    );
  }

  Widget _buildStudentCard(
    StudentInfo student,
    List<Map<String, dynamic>> children,
    String selectedChildId,
    ValueChanged<String> onChildSelected,
  ) {
    final selectedIndex = children.indexWhere(
      (child) => child['id']?.toString() == selectedChildId,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: Colors.white.withOpacity(0.2),
            backgroundImage: student.avatarUrl?.isNotEmpty == true
                ? NetworkImage(student.avatarUrl!)
                : null,
            child: student.avatarUrl?.isNotEmpty == true
                ? null
                : const Icon(Icons.person, color: Colors.white, size: 32),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  children.length > 1 && selectedIndex >= 0
                      ? 'CHILD ${selectedIndex + 1} OF ${children.length}'
                      : 'STUDENT PROFILE',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  student.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Student ID: ${student.id}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                ),
              ],
            ),
          ),
          if (children.length > 1)
            PopupMenuButton<String>(
              tooltip: 'Switch child',
              onSelected: onChildSelected,
              itemBuilder: (context) => children.map((child) {
                final id = child['id']?.toString() ?? '';
                final name = child['name']?.toString() ?? 'Student';
                final classRoom = child['classRoom'];
                final classLabel = classRoom is Map
                    ? [classRoom['name'], classRoom['section']]
                        .where((value) =>
                            value != null && value.toString().isNotEmpty)
                        .join(' · ')
                    : '';
                return PopupMenuItem<String>(
                  value: id,
                  child: Row(
                    children: [
                      Icon(
                        id == selectedChildId
                            ? Icons.check_circle_rounded
                            : Icons.person_outline_rounded,
                        size: 19,
                        color:
                            id == selectedChildId ? AppColors.primary : muted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(name,
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            if (classLabel.isNotEmpty)
                              Text(
                                classLabel,
                                style: TextStyle(fontSize: 11, color: muted),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              child: Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withOpacity(0.28)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.swap_horiz_rounded,
                        color: Colors.white, size: 18),
                    SizedBox(width: 4),
                    Text(
                      'Switch',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            const Icon(
              Icons.verified_user_outlined,
              color: Colors.white,
              size: 25,
            ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 17,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  Widget _attendanceCard(AttendanceSummary attendance) {
    final status = attendance.todayStatus.replaceAll('_', ' ');

    return _Panel(
      child: Row(
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFE8F6EF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.fact_check_outlined,
              color: Color(0xFF16865C),
              size: 27,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Today's Status",
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  status,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                if (attendance.todayCheckIn != null)
                  Text(
                    'Check-in: ${formatDateTime(attendance.todayCheckIn!)}',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            '${attendance.percent}%',
            style: const TextStyle(
              color: Color(0xFF16865C),
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  String formatDateTime(String value) {
    final date = DateTime.tryParse(value)?.toLocal();
    if (date == null) return 'Unavailable';

    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  Widget _feeCard(FeeSummary fees) {
    return _Panel(
      child: Column(
        children: [
          _FeeRow(
            title: 'Pending Amount',
            amount: money(fees.totalPending),
            color: const Color(0xFFE28B26),
          ),
          const Divider(height: 24),
          _FeeRow(
            title: 'Overdue Amount',
            amount: money(fees.totalOverdue),
            color: const Color(0xFFD94A4A),
          ),
          const Divider(height: 24),
          _FeeRow(
            title: 'Total Paid',
            amount: money(fees.totalPaid),
            color: const Color(0xFF16865C),
          ),
        ],
      ),
    );
  }

  Widget _homeworkCard(HomeworkSummary homework) {
    if (homework.items.isEmpty) {
      return const _EmptyPanel(
        icon: Icons.menu_book_outlined,
        message: 'No pending homework available',
      );
    }

    return _Panel(
      child: Column(
        children: homework.items.map((item) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0EDFF),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.assignment_outlined,
                    color: Color(0xFF7257C7),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.subject,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Due: ${formatDate(item.dueDate)}',
                        style: const TextStyle(
                          color: Color(0xFFD17C20),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _eventsCard(EventSummary events) {
    if (events.items.isEmpty) {
      return const _EmptyPanel(
        icon: Icons.event_outlined,
        message: 'No upcoming events',
      );
    }

    return _Panel(
      child: Column(
        children: events.items.map((event) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              children: [
                Container(
                  width: 45,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF0FF),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.event_available_outlined,
                    color: primary,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${formatDate(event.startAt)} • ${event.category}',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                      if (event.location?.isNotEmpty == true)
                        Text(
                          event.location!,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (event.rsvp)
                  const Icon(
                    Icons.check_circle,
                    color: Color(0xFF16865C),
                  ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // Student Discipline History navigation card.
  Widget _buildDisciplineCard(BuildContext context) {
    return InkWell(
      onTap: () {
        context.push('/parent/discipline');
      },
      borderRadius: BorderRadius.circular(17),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: const Color(0xFFEAEDF3),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.025),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              height: 50,
              width: 50,
              decoration: BoxDecoration(
                color: const Color(0xFFF8EAE8),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.history_edu_outlined,
                color: AppColors.primary,
                size: 26,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Discipline History',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'View discipline reports sent by teachers',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 16,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'Powered by Conect',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFEAEDF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 21),
              const Spacer(),
              const Icon(
                Icons.arrow_outward,
                size: 15,
                color: Color(0xFF98A2B3),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                title,
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF98A2B3),
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final Widget child;

  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFEAEDF3)),
      ),
      child: child,
    );
  }
}

class _FeeRow extends StatelessWidget {
  final String title;
  final String amount;
  final Color color;

  const _FeeRow({
    required this.title,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 13,
            ),
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyPanel({
    required this.icon,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF98A2B3)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: Color(0xFFD94A4A),
            ),
            const SizedBox(height: 15),
            const Text(
              'Unable to load dashboard',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
