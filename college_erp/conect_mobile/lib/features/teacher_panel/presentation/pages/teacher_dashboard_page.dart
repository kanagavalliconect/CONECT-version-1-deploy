import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../../staff/data/models/staff_model.dart';
import '../../data/repositories/teacher_workspace.dart';
import '../providers/teacher_workspace_provider.dart';
import '../widgets/teacher_dashboard_widgets.dart';
import 'teacher_leave_page.dart';
import 'teacher_my_attendance_page.dart';
import 'teacher_my_classes_page.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../../auth/presentation/widgets/welcome_popup.dart';
import 'teacher_my_subjects_page.dart';
import 'teacher_profile_page.dart';
import 'teacher_take_attendance_page.dart';
import 'teacher_timetable_page.dart';
import '../../../exams/presentation/pages/teacher_exams_page.dart';
import '../../../discipline/presentation/pages/discipline_cases_page.dart';
import '../../../homework/presentation/pages/homework_page.dart';
import '../../../notifications/presentation/widgets/notifications_bell.dart';
import '../../../../core/modules/modules_provider.dart';
import '../../../chat/presentation/pages/chat_list_page.dart';
import '../../../notifications/presentation/pages/notifications_page.dart';
import '../../../../shared/widgets/app_bottom_nav.dart';
import '../../../feeds/presentation/pages/feeds_page.dart';
import '../../../feeds/presentation/pages/profile_page.dart';

/// Dedicated landing page for college teachers (COLLEGE_FACULTY).
/// Everything here is backed by real data: staff profile, college, timetable,
/// attendance, leave and teaching assignments.
///
/// When [embedded] is true it is rendered inside [TeacherHomeShell] (no own
/// AppBar / bottom nav) and shows the Campus dashboard: header, welcome banner,
/// two summary cards and the Teacher Modules grid.
class TeacherDashboardPage extends ConsumerStatefulWidget {
  final bool embedded;

  /// Opens the host shell's drawer (used by the embedded header hamburger).
  final VoidCallback? onOpenDrawer;

  const TeacherDashboardPage({
    super.key,
    this.embedded = false,
    this.onOpenDrawer,
  });

  @override
  ConsumerState<TeacherDashboardPage> createState() =>
      _TeacherDashboardPageState();
}

class _TeacherDashboardPageState extends ConsumerState<TeacherDashboardPage> {
  late Future<_DashboardData> _future;
  int _tab = 0;
  String? _selectedYearId;

  @override
  void initState() {
    super.initState();
    _future = _loadData();
    _showWelcomeIfNeeded();
  }

  Future<void> _showWelcomeIfNeeded() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final shown = await ref.read(authRepositoryProvider).isWelcomeShown(user.role);
    if (shown) return;
    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => WelcomePopup(
        role: user.role,
        name: user.name,
        collegeName: user.collegeName ?? 'your institution',
      ),
    ).then((_) {
      if (mounted) ref.read(authRepositoryProvider).markWelcomeShown(user.role);
    });
  }

  Future<_DashboardData> _loadData() async {
    final user = ref.read(authProvider).user;
    final staffId = user?.staffId;
    final collegeId = user?.collegeId;
    if (staffId == null || staffId.isEmpty) {
      return const _DashboardData();
    }

    final ws = ref.read(teacherWorkspaceProvider);
    StaffModel? profile;
    var assignments = <TeachingAssignmentModel>[];
    var attendance = <StaffAttendanceModel>[];
    var leaves = <StaffLeaveModel>[];

    await Future.wait([
      ws.loadProfile(staffId).then((v) {
        profile = v;
      }).catchError((_) {}),
      ws.loadAssignments(staffId).then((v) {
        assignments = v;
      }).catchError((_) {}),
      ws.loadAttendance(staffId).then((v) {
        attendance = v;
      }).catchError((_) {}),
      ws.loadLeaves(staffId).then((v) {
        leaves = v;
      }).catchError((_) {}),
    ]);

    var weekly = <TeacherClassSlot>[];
    if (collegeId != null) {
      weekly = await ws
          .loadWeeklyClasses(staffId: staffId, collegeId: collegeId)
          .catchError((_) => <TeacherClassSlot>[]);
    }

    // ── Academic years + offering→year map (for year filtering) ──
    var years = <AcademicYearItem>[];
    final offeringYear = <String, String>{};
    if (collegeId != null) {
      final academic = ref.read(collegeAcademicProvider.notifier);
      await academic.loadAcademicYears(collegeId).catchError((_) {});
      years = List.of(academic.years);
      await academic.loadOfferings(collegeId).catchError((_) {});
      for (final o in academic.offerings) {
        offeringYear[o.id] = o.academicYearId;
      }
    }

    // Resolve the active year (explicit selection → current → first).
    var yearId = _selectedYearId;
    if (yearId == null || !years.any((y) => y.id == yearId)) {
      yearId = years.isEmpty
          ? null
          : years
              .firstWhere((y) => y.isCurrent, orElse: () => years.first)
              .id;
    }

    // Filter assignments + weekly classes by the selected year when possible.
    if (offeringYear.isNotEmpty && yearId != null && yearId.isNotEmpty) {
      assignments = assignments
          .where((a) => (offeringYear[a.courseOfferingId] ?? yearId) == yearId)
          .toList();
      weekly = weekly
          .where((s) =>
              (offeringYear[s.assignment.courseOfferingId] ?? yearId) == yearId)
          .toList();
    }

    final today = DayNames.todayShort();
    final todaySlots = weekly
        .where((s) => s.entry.dayOfWeek == today)
        .toList()
      ..sort((a, b) => a.entry.period.compareTo(b.entry.period));

    return _DashboardData(
      profile: profile,
      assignments: assignments,
      weekly: weekly,
      todaySlots: todaySlots,
      attendance: attendance,
      leaves: leaves,
      years: years,
      selectedYearId: yearId,
    );
  }

  Future<void> _refresh() async {
    setState(() => _future = _loadData());
    await _future;
  }

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final staffId = user?.staffId;

    if (widget.embedded) {
      return _embeddedBody(user);
    }

    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('My Dashboard',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        actions: [
          const NotificationsBell(),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _refresh,
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Logout',
            onPressed: _logout,
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: AppBottomNav(
        current: _tab,
        onTap: (i) => setState(() => _tab = i),
      ),
      body: SafeArea(
        child: _tabBody(user, staffId),
      ),
    );
  }

  /// Embedded (Campus tab) layout — premium redesign:
  /// top bar · profile banner · summary cards · academic year · modules grid.
  Widget _embeddedBody(dynamic user) {
    final showChat = moduleEnabled(ref.watch(modulesProvider), 'chat');
    return ColoredBox(
      color: AppColors.surfaceAlt,
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<_DashboardData>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary));
            }
            final data = snapshot.data ?? const _DashboardData();
            final name = data.profile?.name ??
                user?.name?.toString() ??
                'Teacher';
            final presentCount = data.attendance
                .where((a) => a.status == 'PRESENT')
                .length;
            final attendanceTotal = data.attendance.length;
            final pendingLeaves =
                data.leaves.where((l) => l.status == 'PENDING').length;
            return ListView(
              padding: EdgeInsets.fromLTRB(
                16, 10, 16, 10 + MediaQuery.of(context).padding.bottom,
              ),
              children: [
                TeacherTopBar(
                  onMenu: widget.onOpenDrawer,
                  onProfileTap: () => _push(const TeacherProfilePage()),
                  name: name,
                  avatarUrl: data.profile?.profileUrl ?? user?.avatarUrl,
                  bell: const NotificationsBell(color: AppColors.primary),
                ),
                const SizedBox(height: 16),
                TeacherProfileBanner(
                  greeting: _greeting(),
                  name: name,
                  designation: data.profile?.designation,
                  employeeId: data.profile?.employeeId,
                  department: data.profile?.departmentName ??
                      data.profile?.department,
                  college: user?.collegeName?.toString(),
                  avatarUrl: data.profile?.profileUrl ?? user?.avatarUrl,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    TeacherSummaryCard(
                      label: 'My Classes',
                      value: '${data.assignments.length}',
                      icon: Icons.class_rounded,
                      color: AppColors.primary,
                      onTap: () => _push(const TeacherMyClassesPage()),
                    ),
                    const SizedBox(width: 12),
                    TeacherSummaryCard(
                      label: "Today's Schedule",
                      value: '${data.todaySlots.length}',
                      icon: Icons.schedule_rounded,
                      color: AppColors.accent,
                      onTap: () => _push(const TeacherTimetablePage()),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    TeacherSummaryCard(
                      label: 'Attendance',
                      value: attendanceTotal == 0
                          ? '—'
                          : '$presentCount/$attendanceTotal',
                      icon: Icons.fact_check_rounded,
                      color: AppColors.success,
                      onTap: () => _push(const TeacherMyAttendancePage()),
                    ),
                    const SizedBox(width: 12),
                    TeacherSummaryCard(
                      label: 'Pending Tasks',
                      value: '$pendingLeaves',
                      icon: Icons.pending_actions_rounded,
                      color: AppColors.warning,
                      onTap: () => _push(const TeacherLeavePage()),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TeacherAcademicYearBar(
                  yearNames: data.years.map((y) => y.name).toList(),
                  yearIdsByName: {
                    for (final y in data.years) y.name: y.id,
                  },
                  selectedName: data.years
                      .firstWhere((y) => y.id == data.selectedYearId,
                          orElse: () => data.years.isEmpty
                              ? AcademicYearItem(
                                  id: '',
                                  name: '',
                                  startDate: DateTime.now(),
                                  endDate: DateTime.now(),
                                  isCurrent: false,
                                  status: '')
                              : data.years.first)
                      .name,
                  onChanged: (id) {
                    if (id == null || id.isEmpty) return;
                    setState(() {
                      _selectedYearId = id;
                      _future = _loadData();
                    });
                  },
                ),
                const SizedBox(height: 20),
                const TeacherSectionHeader('Teacher Modules'),
                const SizedBox(height: 12),
                _modulesGrid(user, showChat),
              ],
            );
          },
        ),
      ),
      ),
    );
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  /// Teacher Modules — premium cards in a 2-column grid.
  Widget _modulesGrid(dynamic user, bool showChat) {
    final collegeId = user?.collegeId;

    final modules = <_ModuleTile>[
      _ModuleTile('My Classes', 'View assigned classes', Icons.class_rounded,
          AppColors.primary, () => _push(const TeacherMyClassesPage())),
      _ModuleTile('My Subjects', 'Subjects & curriculum', Icons.menu_book_rounded,
          AppColors.accent, () => _push(const TeacherMySubjectsPage())),
      _ModuleTile('Take Attendance', 'Mark class attendance',
          Icons.how_to_reg_rounded, AppColors.success,
          () => _push(const TeacherTakeAttendancePage())),
      _ModuleTile('Timetable', 'Class schedules & periods',
          Icons.calendar_month_rounded, AppColors.orange,
          () => _push(const TeacherTimetablePage())),
      _ModuleTile('Exams', 'Manage examinations',
          Icons.assignment_turned_in_rounded, AppColors.danger,
          () => _push(TeacherExamsPage(collegeId: collegeId))),
      _ModuleTile('Homework', 'Create & grade homework',
          Icons.assignment_rounded, AppColors.primary,
          () => _push(HomeworkPage(
              collegeId: collegeId, canCreate: true, canGrade: true))),
      _ModuleTile('Discipline', 'View discipline cases', Icons.gavel_rounded,
          AppColors.danger,
          () => _push(DisciplineCasesPage(
              collegeId: collegeId, canManage: true, canApprove: false))),
      _ModuleTile('Leave Management', 'Apply & track leave',
          Icons.event_note_rounded, AppColors.warning,
          () => _push(const TeacherLeavePage())),
      if (showChat)
        _ModuleTile('Chat', 'Message your students',
            Icons.forum_rounded, AppColors.accent,
            () => _push(const ChatListPage())),
      _ModuleTile('Notifications', 'Alerts & updates',
          Icons.notifications_rounded, AppColors.accent,
          () => _push(const NotificationsPage())),
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      mainAxisExtent: 150,
      children: [
        for (final m in modules)
          TeacherModuleCard(
            title: m.label,
            subtitle: m.subtitle,
            icon: m.icon,
            color: m.color,
            onTap: m.onTap,
          ),
      ],
    );
  }

  Widget _tabBody(dynamic user, String? staffId) {
    switch (_tab) {
      case 1:
        return const FeedsPage(embedded: true);
      case 2:
        return const NotificationsPage();
      case 3:
        return ProfilePage(userId: ref.read(authProvider).user?.id ?? '');
      default:
        return staffId == null || staffId.isEmpty
            ? _noStaff()
            : RefreshIndicator(
                onRefresh: _refresh,
                child: FutureBuilder<_DashboardData>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                          child: CircularProgressIndicator(
                              color: AppColors.primary));
                    }
                    final data = snapshot.data ?? const _DashboardData();
                    return _buildBody(context, user, data);
                  },
                ),
              );
    }
  }

  Widget _buildBody(
      BuildContext context, dynamic user, _DashboardData data) {
    final name =
        data.profile?.name ?? user?.name?.toString() ?? 'Teacher';
    return ListView(
      padding: EdgeInsets.fromLTRB(
        20, 16, 20, 16 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        _profileCard(data.profile, user, name),
        const SizedBox(height: 16),
        _statsRow(data),
        const SizedBox(height: 22),
        _sectionHeader("Today's Schedule", trailing: {
          'label': 'Full week',
          'onTap': () => _push(const TeacherTimetablePage()),
        }),
        const SizedBox(height: 12),
        if (data.todaySlots.isEmpty)
          _emptyCard('No classes today',
              'You have no scheduled periods for ${DayNames.fullOf(DayNames.todayShort())}.')
        else
          ...data.todaySlots.map(_todayRow),
        const SizedBox(height: 22),
        _sectionHeader('Quick Actions'),
        const SizedBox(height: 12),
        _actionsGrid(),
        const SizedBox(height: 22),
        _sectionHeader('My Subjects & Classes'),
        const SizedBox(height: 12),
        if (data.assignments.isEmpty)
          _emptyCard('No subjects assigned yet',
              'Your administrator has not assigned any subjects to you.')
        else
          ...data.assignments.map(_subjectCard),
      ],
    );
  }

  // ── Profile ────────────────────────────────────────────────────────────

  Widget _profileCard(StaffModel? profile, dynamic user, String name) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
        .join();
    final college = user?.collegeName?.toString();
    final designation = profile?.designation;
    final employeeId = profile?.employeeId;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _avatar(profile?.profileUrl, initials),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.4)),
                    if (designation != null && designation.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(designation,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontSize: 13,
                              fontWeight: FontWeight.w600)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _pill(Icons.badge_rounded, 'Faculty'),
              if (employeeId != null && employeeId.isNotEmpty)
                _pill(Icons.confirmation_number_rounded, employeeId),
              if (college != null && college.isNotEmpty)
                _pill(Icons.account_balance_rounded, college),
            ],
          ),
        ],
      ),
    );
  }

  Widget _avatar(String? url, String initials) {
    final hasUrl = url != null && url.trim().isNotEmpty;
    return CircleAvatar(
      radius: 30,
      backgroundColor: Colors.white.withOpacity(0.20),
      backgroundImage: hasUrl ? NetworkImage(url) : null,
      child: hasUrl
          ? null
          : Text(initials.isEmpty ? 'T' : initials,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900)),
    );
  }

  Widget _pill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  // ── Stats ──────────────────────────────────────────────────────────────

  Widget _statsRow(_DashboardData data) {
    final present =
        data.attendance.where((r) => r.status == 'PRESENT').length;
    final total = data.attendance.length;
    final percent = total > 0 ? (present / total * 100) : 0.0;
    final pending = data.leaves.where((l) => l.status == 'PENDING').length;

    return Row(
      children: [
        _statTile(
          label: 'Attendance',
          value: percent.toStringAsFixed(0),
          suffix: '%',
          icon: Icons.fact_check_rounded,
          color: AppColors.success,
          onTap: () => _push(const TeacherMyAttendancePage()),
        ),
        const SizedBox(width: 12),
        _statTile(
          label: "Today's Classes",
          value: '${data.todaySlots.length}',
          icon: Icons.schedule_rounded,
          color: AppColors.primary,
          onTap: () => _push(const TeacherTimetablePage()),
        ),
        const SizedBox(width: 12),
        _statTile(
          label: 'Pending Leave',
          value: '$pending',
          icon: Icons.event_busy_rounded,
          color: AppColors.warning,
          onTap: () => _push(const TeacherLeavePage()),
        ),
      ],
    );
  }

  Widget _statTile({
    required String label,
    required String value,
    String suffix = '',
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 10),
              Text('$value$suffix',
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 2),
              Text(label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted)),
            ],
          ),
        ),
      ),
    );
  }

  // ── Today's schedule ───────────────────────────────────────────────────

  Widget _todayRow(TeacherClassSlot slot) {
    final window = periodWindowLabel(slot.config, slot.entry.period);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Center(
              child: Text('P${slot.entry.period}',
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(slot.entry.subjectName ?? slot.assignment.subjectName,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 4),
                Text(
                    '${slot.entry.subjectCode ?? slot.assignment.subjectCode} · ${slot.assignment.semesterName}',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                children: [
                  const Icon(Icons.schedule_rounded,
                      size: 13, color: AppColors.accent),
                  const SizedBox(width: 4),
                  Text(window,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accent)),
                ],
              ),
              if (slot.entry.room != null && slot.entry.room!.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(slot.entry.room!,
                      style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Quick actions ──────────────────────────────────────────────────────

  Widget _actionsGrid() {
    final actions = <_ActionTile>[
      _ActionTile('Take Attendance', Icons.how_to_reg_rounded, AppColors.primary,
          () => _push(const TeacherTakeAttendancePage())),
      _ActionTile('My Timetable', Icons.calendar_month_rounded, AppColors.accent,
          () => _push(const TeacherTimetablePage())),
      _ActionTile('My Attendance', Icons.fact_check_rounded, AppColors.success,
          () => _push(const TeacherMyAttendancePage())),
      _ActionTile('Leave', Icons.event_note_rounded, AppColors.warning,
          () => _push(const TeacherLeavePage())),
      _ActionTile('Exams', Icons.assignment_rounded, AppColors.primary,
          () => _push(const TeacherExamsPage())),
      _ActionTile('Discipline', Icons.gavel_rounded, AppColors.danger,
          () => _push(DisciplineCasesPage(
              collegeId: ref.read(authProvider).user?.collegeId,
              canManage: true,
              canApprove: false))),
      _ActionTile('Homework', Icons.assignment_rounded, AppColors.primary,
          () => _push(HomeworkPage(
              collegeId: ref.read(authProvider).user?.collegeId,
              canCreate: true,
              canGrade: true))),
      _ActionTile('Notifications', Icons.notifications_rounded, AppColors.accent,
          () => _push(const NotificationsPage())),
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.55,
      children: [
        for (final a in actions)
          InkWell(
            onTap: a.onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: a.color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(a.icon, color: a.color, size: 22),
                  ),
                  const Spacer(),
                  Text(a.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ── Subjects ───────────────────────────────────────────────────────────

  Widget _subjectCard(TeachingAssignmentModel a) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(Icons.menu_book_rounded,
                color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.subjectName,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 4),
                Text('${a.subjectCode} · Year ${a.yearOfStudy} · ${a.semesterName}',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted)),
              ],
            ),
          ),
          if (a.isPrimary)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.success.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text('Primary',
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.success)),
            ),
        ],
      ),
    );
  }

  // ── Shared bits ────────────────────────────────────────────────────────

  Widget _sectionHeader(String title, {Map<String, dynamic>? trailing}) {
    final label = trailing?['label'] as String?;
    final onTap = trailing?['onTap'] as VoidCallback?;
    return Row(
      children: [
        const Icon(Icons.circle, size: 8, color: AppColors.primary),
        const SizedBox(width: 8),
        Text(title,
            style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
        const Spacer(),
        if (label != null && onTap != null)
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary)),
                  const Icon(Icons.chevron_right_rounded,
                      size: 18, color: AppColors.primary),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _emptyCard(String title, String subtitle) {
    return Container(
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
              textAlign: TextAlign.center,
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
  }

  Widget _noStaff() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.account_circle_rounded,
                size: 52, color: AppColors.textMuted),
            const SizedBox(height: 14),
            const Text('No staff profile linked',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 6),
            const Text(
                'This login is not linked to a staff record. Contact your administrator.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted)),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Logout'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardData {
  final StaffModel? profile;
  final List<TeachingAssignmentModel> assignments;
  final List<TeacherClassSlot> weekly;
  final List<TeacherClassSlot> todaySlots;
  final List<StaffAttendanceModel> attendance;
  final List<StaffLeaveModel> leaves;
  final List<AcademicYearItem> years;
  final String? selectedYearId;

  const _DashboardData({
    this.profile,
    this.assignments = const [],
    this.weekly = const [],
    this.todaySlots = const [],
    this.attendance = const [],
    this.leaves = const [],
    this.years = const [],
    this.selectedYearId,
  });
}

class _ActionTile {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _ActionTile(this.label, this.icon, this.color, this.onTap);
}

class _ModuleTile {
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _ModuleTile(this.label, this.subtitle, this.icon, this.color, this.onTap);
}
