import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/app_drawer.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../homework/presentation/providers/homework_providers.dart';
import '../../../teacher_attendance/presentation/widgets/teacher_self_attendance_card.dart';

enum _DashboardFilter {
  overview,
  classes,
  subjects,
  homework,
}

class TeacherDashboardPage extends ConsumerStatefulWidget {
  const TeacherDashboardPage({super.key});

  @override
  ConsumerState<TeacherDashboardPage> createState() =>
      _TeacherDashboardPageState();
}

class _TeacherDashboardPageState
    extends ConsumerState<TeacherDashboardPage> {
  final TextEditingController _searchController =
      TextEditingController();

  _DashboardFilter _selectedFilter = _DashboardFilter.overview;

  bool _showAllClasses = false;
  bool _showAllHomework = false;
  bool _showAllSubjects = false;

  String _searchQuery = '';

  List<dynamic> _extractList(dynamic value, [int depth = 0]) {
    if (depth > 4 || value == null) return [];

    if (value is List) return value;

    if (value is Map) {
      if (value['data'] != null) {
        final result = _extractList(value['data'], depth + 1);
        if (result.isNotEmpty) return result;
      }

      for (final key in [
        'classes',
        'items',
        'subjects',
        'subjectAssignments',
        'assignments',
        'homework',
        'results',
      ]) {
        if (value[key] != null) {
          final result = _extractList(value[key], depth + 1);
          if (result.isNotEmpty) return result;
        }
      }
    }

    return [];
  }

  String _readText(
    dynamic value,
    List<String> keys, [
    String fallback = '',
  ]) {
    if (value is! Map) return fallback;

    for (final key in keys) {
      final item = value[key];

      if (item != null && item.toString().trim().isNotEmpty) {
        return item.toString().trim();
      }
    }

    return fallback;
  }

  int _studentCount(dynamic item) {
    if (item is! Map) return 0;

    final count = item['studentCount'] ??
        item['totalStudents'] ??
        item['studentsCount'] ??
        item['strength'] ??
        item['totalStrength'];

    return int.tryParse(count?.toString() ?? '') ?? 0;
  }

  Future<void> _refreshDashboard() async {
    await Future.wait([
      ref.refresh(teacherClassesProvider.future),
      ref.refresh(teacherSubjectsProvider.future),
      ref.refresh(homeworkAssignmentsProvider.future),
    ]);
  }

  void _navigate(BuildContext context, String route) {
    context.go(route);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);

    final classesAsync = ref.watch(teacherClassesProvider);
    final subjectsAsync = ref.watch(teacherSubjectsProvider);
    final homeworkAsync = ref.watch(homeworkAssignmentsProvider);

    final classes = classesAsync.when(
      data: (data) => _extractList(data),
      loading: () => <dynamic>[],
      error: (_, __) => <dynamic>[],
    );

    final subjects = subjectsAsync.when(
      data: (data) => _extractList(data),
      loading: () => <dynamic>[],
      error: (_, __) => <dynamic>[],
    );

    final homework = homeworkAsync.when(
      data: (data) => _extractList(data),
      loading: () => <dynamic>[],
      error: (_, __) => <dynamic>[],
    );

    final totalStudents = classes.fold<int>(
      0,
      (total, item) => total + _studentCount(item),
    );

    final filteredClasses = classes.where((item) {
      final name = _readText(
        item,
        ['className', 'name', 'classRoomName', 'grade'],
      );

      final section = _readText(
        item,
        ['sectionName', 'section', 'sectionLabel'],
      );

      final search = _searchQuery.toLowerCase();

      return name.toLowerCase().contains(search) ||
          section.toLowerCase().contains(search);
    }).toList();

    final showClasses =
        _selectedFilter == _DashboardFilter.overview ||
            _selectedFilter == _DashboardFilter.classes;

    final showSubjects =
        _selectedFilter == _DashboardFilter.overview ||
            _selectedFilter == _DashboardFilter.subjects;

    final showHomework =
        _selectedFilter == _DashboardFilter.overview ||
            _selectedFilter == _DashboardFilter.homework;

    final showOverview =
        _selectedFilter == _DashboardFilter.overview;

    return Scaffold(
      key: shellScaffoldKey,
      backgroundColor: t.surface,
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        automaticallyImplyLeading: false,
        toolbarHeight: 58,
        leading: Builder(
          builder: (drawerContext) {
            final canGoBack = GoRouter.of(context).canPop();

            if (canGoBack) {
              return IconButton(
                tooltip: 'Go back',
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: Colors.white,
                ),
                onPressed: () {
                  if (GoRouter.of(context).canPop()) {
                    context.pop();
                  } else {
                    context.go('/teacher/classes');
                  }
                },
              );
            }

            return IconButton(
              tooltip: 'Open navigation menu',
              icon: const Icon(
                Icons.menu_rounded,
                color: Colors.white,
                size: 26,
              ),
              onPressed: () {
                Scaffold.of(drawerContext).openDrawer();
              },
            );
          },
        ),
        title: const Text(
          'Teacher Dashboard',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh dashboard',
            onPressed: _refreshDashboard,
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: t.primary,
          onRefresh: _refreshDashboard,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final horizontalPadding =
                  constraints.maxWidth >= 900 ? 28.0 : 16.0;

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: 18,
                ),
                children: [
                  _WelcomeCard(
                    primary: t.primary,
                  ),

                  if (showOverview) ...[
                    const SizedBox(height: 16),
                    const TeacherSelfAttendanceCard(),
                  ],

                  const SizedBox(height: 24),

                  _sectionHeading(
                    'Dashboard Overview',
                    'View your teaching activities',
                    t,
                  ),

                  const SizedBox(height: 14),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FilterChip(
                          label: 'Overview',
                          icon: Icons.dashboard_outlined,
                          selected: _selectedFilter ==
                              _DashboardFilter.overview,
                          primary: t.primary,
                          surface: t.surface,
                          onTap: () {
                            setState(() {
                              _selectedFilter =
                                  _DashboardFilter.overview;
                            });
                          },
                        ),
                        const SizedBox(width: 9),
                        _FilterChip(
                          label: 'Classes',
                          icon: Icons.meeting_room_outlined,
                          selected: _selectedFilter ==
                              _DashboardFilter.classes,
                          primary: t.primary,
                          surface: t.surface,
                          onTap: () {
                            setState(() {
                              _selectedFilter =
                                  _DashboardFilter.classes;
                            });
                          },
                        ),
                        const SizedBox(width: 9),
                        _FilterChip(
                          label: 'Subjects',
                          icon: Icons.menu_book_outlined,
                          selected: _selectedFilter ==
                              _DashboardFilter.subjects,
                          primary: t.primary,
                          surface: t.surface,
                          onTap: () {
                            setState(() {
                              _selectedFilter =
                                  _DashboardFilter.subjects;
                            });
                          },
                        ),
                        const SizedBox(width: 9),
                        _FilterChip(
                          label: 'Homework',
                          icon: Icons.assignment_outlined,
                          selected: _selectedFilter ==
                              _DashboardFilter.homework,
                          primary: t.primary,
                          surface: t.surface,
                          onTap: () {
                            setState(() {
                              _selectedFilter =
                                  _DashboardFilter.homework;
                            });
                          },
                        ),
                      ],
                    ),
                  ),

                  if (showOverview) ...[
                    const SizedBox(height: 24),
                    _sectionHeading(
                      'Quick Statistics',
                      'Your current teaching summary',
                      t,
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;

                        final columns = width >= 1000
                            ? 4
                            : width >= 600
                                ? 4
                                : 2;

                        return GridView.count(
                          crossAxisCount: columns,
                          shrinkWrap: true,
                          physics:
                              const NeverScrollableScrollPhysics(),
                          crossAxisSpacing: 13,
                          mainAxisSpacing: 13,
                          childAspectRatio:
                              width >= 600 ? 1.65 : 1.48,
                          children: [
                            _DashboardStatCard(
                              title: 'My Classes',
                              value: classesAsync.isLoading
                                  ? '...'
                                  : classesAsync.hasError
                                      ? '--'
                                      : '${classes.length}',
                              subtitle: 'Assigned classes',
                              icon: Icons.meeting_room_outlined,
                              primary: t.primary,
                              surface: t.surface,
                              textPrimary: t.textPrimary,
                              textMuted: t.textMuted,
                              onTap: () => _navigate(
                                context,
                                '/teacher/classes',
                              ),
                            ),
                            _DashboardStatCard(
                              title: 'Students',
                              value: classesAsync.isLoading
                                  ? '...'
                                  : classesAsync.hasError
                                      ? '--'
                                      : '$totalStudents',
                              subtitle: 'Total students',
                              icon: Icons.groups_outlined,
                              primary: t.primary,
                              surface: t.surface,
                              textPrimary: t.textPrimary,
                              textMuted: t.textMuted,
                              onTap: () => _navigate(
                                context,
                                '/teacher/classes',
                              ),
                            ),
                            _DashboardStatCard(
                              title: 'Subjects',
                              value: subjectsAsync.isLoading
                                  ? '...'
                                  : subjectsAsync.hasError
                                      ? '--'
                                      : '${subjects.length}',
                              subtitle: 'My subjects',
                              icon: Icons.menu_book_outlined,
                              primary: t.primary,
                              surface: t.surface,
                              textPrimary: t.textPrimary,
                              textMuted: t.textMuted,
                              onTap: () => _navigate(
                                context,
                                '/teacher/subjects',
                              ),
                            ),
                            _DashboardStatCard(
                              title: 'Homework',
                              value: homeworkAsync.isLoading
                                  ? '...'
                                  : homeworkAsync.hasError
                                      ? '--'
                                      : '${homework.length}',
                              subtitle: 'Assignments',
                              icon: Icons.assignment_outlined,
                              primary: t.primary,
                              surface: t.surface,
                              textPrimary: t.textPrimary,
                              textMuted: t.textMuted,
                              onTap: () => _navigate(
                                context,
                                '/teacher/homework',
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],

                  if (showOverview) ...[
                    const SizedBox(height: 28),
                    _sectionHeading(
                      'Quick Actions',
                      'Access your daily teaching tools',
                      t,
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;

                        final columns = width >= 1000
                            ? 4
                            : width >= 600
                                ? 3
                                : 2;

                        final actions = [
                          _ActionData(
                            'Discipline Reports',
                            'Report incidents',
                            Icons.report_problem_outlined,
                            '/teacher/discipline',
                          ),
                          _ActionData(
                            'Attendance',
                            'Manage attendance',
                            Icons.fact_check_outlined,
                            '/teacher/attendance',
                          ),
                          _ActionData(
                            'Attendance History',
                            'Previous records',
                            Icons.history_rounded,
                            '/teacher/attendance/history',
                          ),
                          _ActionData(
                            'My Homework',
                            'Create assignments',
                            Icons.assignment_outlined,
                            '/teacher/homework',
                          ),
                          _ActionData(
                            'Review Submissions',
                            'Check submissions',
                            Icons.rate_review_outlined,
                            '/teacher/homework/reviews',
                          ),
                          _ActionData(
                            'Examinations',
                            'Manage exam marks',
                            Icons.quiz_outlined,
                            '/teacher/exams',
                          ),
                          _ActionData(
                            'My Timetable',
                            'Daily schedule',
                            Icons.calendar_month_outlined,
                            '/teacher/timetable',
                          ),
                          _ActionData(
                            'Messages',
                            'Chat with others',
                            Icons.chat_bubble_outline,
                            '/chat',
                          ),
                        ];

                        return GridView.builder(
                          itemCount: actions.length,
                          shrinkWrap: true,
                          physics:
                              const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: columns,
                            crossAxisSpacing: 13,
                            mainAxisSpacing: 13,
                            childAspectRatio:
                                width >= 600 ? 1.75 : 1.55,
                          ),
                          itemBuilder: (context, index) {
                            final action = actions[index];

                            return _QuickActionCard(
                              data: action,
                              primary: t.primary,
                              surface: t.surface,
                              textPrimary: t.textPrimary,
                              textMuted: t.textMuted,
                              onTap: () => _navigate(
                                context,
                                action.route,
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ],

                  if (showClasses) ...[
                    const SizedBox(height: 28),
                    _sectionHeading(
                      'My Assigned Classes',
                      '${classes.length} assigned classes',
                      t,
                      trailing: _ViewAllButton(
                        primary: t.primary,
                        onTap: () => _navigate(
                          context,
                          '/teacher/classes',
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    _SearchBox(
                      controller: _searchController,
                      query: _searchQuery,
                      primary: t.primary,
                      surface: t.surface,
                      textPrimary: t.textPrimary,
                      textMuted: t.textMuted,
                      onChanged: (value) {
                        setState(() {
                          _searchQuery = value.trim();
                        });
                      },
                      onClear: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                        });
                      },
                    ),

                    const SizedBox(height: 14),

                    classesAsync.when(
                      loading: () => _LoadingIndicator(
                        primary: t.primary,
                      ),
                      error: (_, __) => _DashboardMessage(
                        message: 'Unable to load your classes.',
                        primary: t.primary,
                        textMuted: t.textMuted,
                        surface: t.surface,
                        onRetry: () =>
                            ref.invalidate(teacherClassesProvider),
                      ),
                      data: (_) {
                        if (filteredClasses.isEmpty) {
                          return _DashboardEmpty(
                            message: _searchQuery.isNotEmpty
                                ? 'No matching classes found.'
                                : 'No classes assigned yet.',
                            icon: Icons.meeting_room_outlined,
                            textMuted: t.textMuted,
                          );
                        }

                        final visibleClasses = _showAllClasses
                            ? filteredClasses
                            : filteredClasses.take(5).toList();

                        return Column(
                          children: [
                            ...visibleClasses.map((item) {
                              final name = _readText(
                                item,
                                [
                                  'className',
                                  'name',
                                  'classRoomName',
                                  'grade',
                                ],
                                'Class',
                              );

                              final section = _readText(
                                item,
                                [
                                  'sectionName',
                                  'section',
                                  'sectionLabel',
                                ],
                              );

                              final id = _readText(
                                item,
                                ['id', 'classRoomId'],
                              );

                              final count = _readText(
                                item,
                                [
                                  'studentCount',
                                  'totalStudents',
                                  'studentsCount',
                                  'strength',
                                  'totalStrength',
                                ],
                                '—',
                              );

                              return _ClassCard(
                                name: name,
                                section: section,
                                count: count,
                                primary: t.primary,
                                surface: t.surface,
                                textPrimary: t.textPrimary,
                                textMuted: t.textMuted,
                                onTap: id.isEmpty
                                    ? null
                                    : () => context.push(
                                          '/teacher/classes/$id/students',
                                        ),
                              );
                            }),
                            if (filteredClasses.length > 5)
                              _ExpandButton(
                                label: _showAllClasses
                                    ? 'Show Less'
                                    : 'View All ${filteredClasses.length} Classes',
                                expanded: _showAllClasses,
                                primary: t.primary,
                                onTap: () {
                                  setState(() {
                                    _showAllClasses = !_showAllClasses;
                                  });
                                },
                              ),
                          ],
                        );
                      },
                    ),
                  ],

                  if (showSubjects &&
                      (_selectedFilter == _DashboardFilter.subjects ||
                          subjects.isNotEmpty)) ...[
                    const SizedBox(height: 28),
                    _sectionHeading(
                      'My Subjects',
                      'Your assigned subjects',
                      t,
                      trailing: _ViewAllButton(
                        primary: t.primary,
                        onTap: () => _navigate(
                          context,
                          '/teacher/subjects',
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    subjectsAsync.when(
                      loading: () => _LoadingIndicator(
                        primary: t.primary,
                      ),
                      error: (_, __) => _DashboardMessage(
                        message: 'Unable to load subjects.',
                        primary: t.primary,
                        textMuted: t.textMuted,
                        surface: t.surface,
                        onRetry: () =>
                            ref.invalidate(teacherSubjectsProvider),
                      ),
                      data: (_) {
                        if (subjects.isEmpty) {
                          return _DashboardEmpty(
                            message: 'No subjects assigned yet.',
                            icon: Icons.menu_book_outlined,
                            textMuted: t.textMuted,
                          );
                        }

                        final visibleSubjects = _showAllSubjects
                            ? subjects
                            : subjects.take(5).toList();

                        return Column(
                          children: [
                            ...visibleSubjects.map((item) {
                              final name = _readText(
                                item,
                                [
                                  'subjectName',
                                  'name',
                                  'subject',
                                  'title',
                                ],
                                'Subject',
                              );

                              final className = _readText(
                                item,
                                [
                                  'className',
                                  'classRoomName',
                                  'grade',
                                ],
                              );

                              return _SubjectCard(
                                name: name,
                                className: className,
                                primary: t.primary,
                                surface: t.surface,
                                textPrimary: t.textPrimary,
                                textMuted: t.textMuted,
                              );
                            }),
                            if (subjects.length > 5)
                              _ExpandButton(
                                label: _showAllSubjects
                                    ? 'Show Less'
                                    : 'View All ${subjects.length} Subjects',
                                expanded: _showAllSubjects,
                                primary: t.primary,
                                onTap: () {
                                  setState(() {
                                    _showAllSubjects = !_showAllSubjects;
                                  });
                                },
                              ),
                          ],
                        );
                      },
                    ),
                  ],

                  if (showHomework) ...[
                    const SizedBox(height: 28),
                    _sectionHeading(
                      'Recent Homework',
                      'Latest assignments',
                      t,
                      trailing: _ViewAllButton(
                        primary: t.primary,
                        onTap: () => _navigate(
                          context,
                          '/teacher/homework',
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    homeworkAsync.when(
                      loading: () => _LoadingIndicator(
                        primary: t.primary,
                      ),
                      error: (_, __) => _DashboardMessage(
                        message: 'Unable to load homework.',
                        primary: t.primary,
                        textMuted: t.textMuted,
                        surface: t.surface,
                        onRetry: () =>
                            ref.invalidate(homeworkAssignmentsProvider),
                      ),
                      data: (_) {
                        if (homework.isEmpty) {
                          return _DashboardEmpty(
                            message: 'No homework assignments found.',
                            icon: Icons.assignment_outlined,
                            textMuted: t.textMuted,
                          );
                        }

                        final visibleHomework = _showAllHomework
                            ? homework
                            : homework.take(3).toList();

                        return Column(
                          children: [
                            ...visibleHomework.map((item) {
                              final title = _readText(
                                item,
                                ['title', 'name'],
                                'Homework',
                              );

                              final subject = _readText(
                                item,
                                ['subjectName', 'subject'],
                                'Subject not specified',
                              );

                              final status = _readText(
                                item,
                                ['status', 'submissionStatus'],
                              );

                              final dueDate = _readText(
                                item,
                                [
                                  'dueDate',
                                  'submissionDate',
                                  'deadline',
                                ],
                              );

                              return _HomeworkCard(
                                title: title,
                                subject: subject,
                                status: status,
                                dueDate: dueDate,
                                primary: t.primary,
                                surface: t.surface,
                                textPrimary: t.textPrimary,
                                textMuted: t.textMuted,
                                onTap: () => _navigate(
                                  context,
                                  '/teacher/homework/reviews',
                                ),
                              );
                            }),
                            if (homework.length > 3)
                              _ExpandButton(
                                label: _showAllHomework
                                    ? 'Show Less'
                                    : 'View All ${homework.length} Assignments',
                                expanded: _showAllHomework,
                                primary: t.primary,
                                onTap: () {
                                  setState(() {
                                    _showAllHomework = !_showAllHomework;
                                  });
                                },
                              ),
                          ],
                        );
                      },
                    ),
                  ],

                  const SizedBox(height: 28),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _sectionHeading(
    String title,
    String subtitle,
    ThemeTokens t, {
    Widget? trailing,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }
}

// ---------------------------------------------------------
// COMMON CARD DECORATION
// LIGHT GREY OUTLINE + SOFT ELEVATION
// ---------------------------------------------------------

BoxDecoration _cardDecoration(
  Color surface, {
  double radius = 15,
}) {
  return BoxDecoration(
    color: surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: const Color(0xFFE2E5E9),
      width: 1,
    ),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withOpacity(0.025),
        blurRadius: 8,
        spreadRadius: 0,
        offset: const Offset(0, 2),
      ),
    ],
  );
}

// ---------------------------------------------------------
// WELCOME CARD
// ---------------------------------------------------------

class _WelcomeCard extends StatelessWidget {
  final Color primary;

  _WelcomeCard({
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    final greeting = now.hour < 12
        ? 'Good morning'
        : now.hour < 17
            ? 'Good afternoon'
            : 'Good evening';

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final date = '${now.day} ${months[now.month - 1]} ${now.year}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: primary,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        children: [
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.person_outline_rounded,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$greeting!',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Welcome to your dashboard',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      color: Colors.white70,
                      size: 12,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      date,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.school_outlined,
            color: Colors.white30,
            size: 36,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------
// FILTER CHIP
// ---------------------------------------------------------

class _FilterChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color primary;
  final Color surface;
  final VoidCallback onTap;

  _FilterChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.primary,
    required this.surface,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? primary : surface,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: selected ? primary : surface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected
                  ? primary
                  : const Color(0xFFE2E5E9),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : primary,
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// STATISTICS CARD
// ---------------------------------------------------------

class _DashboardStatCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color primary;
  final Color surface;
  final Color textPrimary;
  final Color textMuted;
  final VoidCallback onTap;

  _DashboardStatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.primary,
    required this.surface,
    required this.textPrimary,
    required this.textMuted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Ink(
          decoration: _cardDecoration(surface),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    height: 35,
                    width: 35,
                    decoration: BoxDecoration(
                      color: primary.withOpacity(0.09),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: primary,
                    ),
                  ),
                  Icon(
                    Icons.north_east_rounded,
                    size: 15,
                    color: textMuted,
                  ),
                ],
              ),
              const SizedBox(height: 9),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// QUICK ACTION DATA
// ---------------------------------------------------------

class _ActionData {
  final String title;
  final String subtitle;
  final IconData icon;
  final String route;

  const _ActionData(
    this.title,
    this.subtitle,
    this.icon,
    this.route,
  );
}

// ---------------------------------------------------------
// QUICK ACTION CARD
// ---------------------------------------------------------

class _QuickActionCard extends StatelessWidget {
  final _ActionData data;
  final Color primary;
  final Color surface;
  final Color textPrimary;
  final Color textMuted;
  final VoidCallback onTap;

  _QuickActionCard({
    required this.data,
    required this.primary,
    required this.surface,
    required this.textPrimary,
    required this.textMuted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Ink(
          decoration: _cardDecoration(surface),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                height: 37,
                width: 37,
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  data.icon,
                  color: primary,
                  size: 20,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                data.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                data.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textMuted,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// SEARCH BOX
// ---------------------------------------------------------

class _SearchBox extends StatelessWidget {
  final TextEditingController controller;
  final String query;
  final Color primary;
  final Color surface;
  final Color textPrimary;
  final Color textMuted;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  _SearchBox({
    required this.controller,
    required this.query,
    required this.primary,
    required this.surface,
    required this.textPrimary,
    required this.textMuted,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: _cardDecoration(surface, radius: 13),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: TextStyle(
          color: textPrimary,
          fontSize: 13,
        ),
        decoration: InputDecoration(
          hintText: 'Search class or section...',
          hintStyle: TextStyle(
            color: textMuted,
            fontSize: 13,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: textMuted,
            size: 21,
          ),
          suffixIcon: query.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear search',
                  onPressed: onClear,
                  icon: Icon(
                    Icons.close_rounded,
                    color: textMuted,
                    size: 19,
                  ),
                )
              : null,
          filled: true,
          fillColor: surface,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(
              color: primary.withOpacity(0.35),
              width: 1,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// CLASS CARD
// ---------------------------------------------------------

class _ClassCard extends StatelessWidget {
  final String name;
  final String section;
  final String count;
  final Color primary;
  final Color surface;
  final Color textPrimary;
  final Color textMuted;
  final VoidCallback? onTap;

  _ClassCard({
    required this.name,
    required this.section,
    required this.count,
    required this.primary,
    required this.surface,
    required this.textPrimary,
    required this.textMuted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(
        left: 2,
        right: 2,
        bottom: 13,
      ),
      decoration: _cardDecoration(surface),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 17,
            ),
            child: Row(
              children: [
                Container(
                  height: 43,
                  width: 43,
                  decoration: BoxDecoration(
                    color: primary.withOpacity(0.09),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.class_outlined,
                    color: primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        section.isEmpty ? name : '$name - $section',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.groups_outlined,
                            size: 14,
                            color: textMuted,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Students: $count',
                            style: TextStyle(
                              color: textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: textMuted,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// SUBJECT CARD
// ---------------------------------------------------------

class _SubjectCard extends StatelessWidget {
  final String name;
  final String className;
  final Color primary;
  final Color surface;
  final Color textPrimary;
  final Color textMuted;

  _SubjectCard({
    required this.name,
    required this.className,
    required this.primary,
    required this.surface,
    required this.textPrimary,
    required this.textMuted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(
        left: 2,
        right: 2,
        bottom: 13,
      ),
      decoration: _cardDecoration(surface),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        child: Row(
          children: [
            Container(
              height: 43,
              width: 43,
              decoration: BoxDecoration(
                color: primary.withOpacity(0.09),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.menu_book_outlined,
                color: primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (className.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      className,
                      style: TextStyle(
                        color: textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// HOMEWORK CARD
// ---------------------------------------------------------

class _HomeworkCard extends StatelessWidget {
  final String title;
  final String subject;
  final String status;
  final String dueDate;
  final Color primary;
  final Color surface;
  final Color textPrimary;
  final Color textMuted;
  final VoidCallback onTap;

  _HomeworkCard({
    required this.title,
    required this.subject,
    required this.status,
    required this.dueDate,
    required this.primary,
    required this.surface,
    required this.textPrimary,
    required this.textMuted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(
        left: 2,
        right: 2,
        bottom: 13,
      ),
      decoration: _cardDecoration(surface),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 17,
            ),
            child: Row(
              children: [
                Container(
                  height: 43,
                  width: 43,
                  decoration: BoxDecoration(
                    color: primary.withOpacity(0.09),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.assignment_outlined,
                    color: primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 10,
                        runSpacing: 5,
                        children: [
                          Text(
                            subject,
                            style: TextStyle(
                              color: textMuted,
                              fontSize: 11,
                            ),
                          ),
                          if (status.isNotEmpty)
                            Text(
                              status,
                              style: TextStyle(
                                color: primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          if (dueDate.isNotEmpty)
                            Text(
                              'Due: $dueDate',
                              style: TextStyle(
                                color: textMuted,
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 5),
                Icon(
                  Icons.chevron_right_rounded,
                  color: textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// VIEW ALL BUTTON
// ---------------------------------------------------------

class _ViewAllButton extends StatelessWidget {
  final Color primary;
  final VoidCallback onTap;

  _ViewAllButton({
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: primary,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'View All',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(width: 3),
          Icon(
            Icons.arrow_forward_rounded,
            size: 14,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------
// EXPAND BUTTON
// ---------------------------------------------------------

class _ExpandButton extends StatelessWidget {
  final String label;
  final bool expanded;
  final Color primary;
  final VoidCallback onTap;

  _ExpandButton({
    required this.label,
    required this.expanded,
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: TextButton.icon(
        onPressed: onTap,
        icon: Icon(
          expanded
              ? Icons.keyboard_arrow_up
              : Icons.keyboard_arrow_down,
          size: 19,
        ),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        style: TextButton.styleFrom(
          foregroundColor: primary,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// LOADING INDICATOR
// ---------------------------------------------------------

class _LoadingIndicator extends StatelessWidget {
  final Color primary;

  _LoadingIndicator({
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 25),
      child: Center(
        child: SizedBox(
          height: 23,
          width: 23,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: primary,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// EMPTY STATE
// ---------------------------------------------------------

class _DashboardEmpty extends StatelessWidget {
  final String message;
  final IconData icon;
  final Color textMuted;

  const _DashboardEmpty({
    required this.message,
    required this.icon,
    required this.textMuted,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 25),
      child: Column(
        children: [
          Icon(
            icon,
            size: 32,
            color: textMuted.withOpacity(0.65),
          ),
          const SizedBox(height: 9),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------
// ERROR STATE
// ---------------------------------------------------------

class _DashboardMessage extends StatelessWidget {
  final String message;
  final Color primary;
  final Color textMuted;
  final Color surface;
  final VoidCallback onRetry;

  _DashboardMessage({
    required this.message,
    required this.primary,
    required this.textMuted,
    required this.surface,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.all(17),
      decoration: _cardDecoration(surface),
      child: Column(
        children: [
          Icon(
            Icons.cloud_off_outlined,
            color: textMuted,
            size: 27,
          ),
          const SizedBox(height: 9),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textMuted,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white,
              size: 17,
            ),
            label: const Text(
              'Retry',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
              ),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
