import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
/// When [embedded] is true it is rendered inside TeacherHomeShell
/// (no own bottom nav) and shows the Campus dashboard.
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

  // ═════════════════════════ Data ═════════════════════════

  Future<void> _showWelcomeIfNeeded() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final shown =
        await ref.read(authRepositoryProvider).isWelcomeShown(user.role);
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
    if (staffId == null || staffId.isEmpty) return const _DashboardData();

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

    var yearId = _selectedYearId;
    if (yearId == null || !years.any((y) => y.id == yearId)) {
      yearId = years.isEmpty
          ? null
          : years
              .firstWhere((y) => y.isCurrent, orElse: () => years.first)
              .id;
    }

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
    final todaySlots = weekly.where((s) => s.entry.dayOfWeek == today).toList()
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

  // ═════════════════════════ Layout ═════════════════════════

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final staffId = user?.staffId;

    final Widget body;
    if (widget.embedded) {
      body = ColoredBox(color: AppColors.background, child: _dashboard(user));
    } else {
      body = Scaffold(
        backgroundColor: AppColors.background,
        appBar: _tab == 0
            ? null
            : AppBar(
                elevation: 0,
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary,
                title: const Text('My Dashboard',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
              ),
        bottomNavigationBar: AppBottomNav(
          current: _tab,
          onTap: (i) => setState(() => _tab = i),
        ),
        body: _tabBody(user, staffId),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15, child: body),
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
            ? SafeArea(child: _noStaff())
            : _dashboard(user);
    }
  }

  Widget _dashboard(dynamic user) {
    return FutureBuilder<_DashboardData>(
      future: _future,
      builder: (context, snapshot) {
        // Earlier data stays on screen while refreshing or changing year.
        final loading = !snapshot.hasData && !snapshot.hasError;
        final data = snapshot.data ?? const _DashboardData();
        final name =
            data.profile?.name ?? user?.name?.toString() ?? 'Teacher';

        return Column(children: [
          _header(user, data, name),
          Expanded(
            child: loading
                ? const Center(
                    child:
                        CircularProgressIndicator(color: AppColors.primary))
                : RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: _refresh,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 600),
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(12, 10, 12,
                              24 + MediaQuery.of(context).padding.bottom),
                          children: [
                            _banner(user, data, name),
                            const SizedBox(height: 14),
                            ...(widget.embedded
                                ? _campus(user, data)
                                : _home(data)),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ]);
      },
    );
  }

  List<Widget> _campus(dynamic user, _DashboardData data) {
    final present =
        data.attendance.where((a) => a.status == 'PRESENT').length;
    final total = data.attendance.length;
    final pending = data.leaves.where((l) => l.status == 'PENDING').length;

    return [
      Row(children: [
        _summary('My Classes', '${data.assignments.length}',
            Icons.class_rounded, AppColors.primary,
            () => _push(const TeacherMyClassesPage())),
        const SizedBox(width: 8),
        _summary("Today's Schedule", '${data.todaySlots.length}',
            Icons.schedule_rounded, AppColors.accent,
            () => _push(const TeacherTimetablePage())),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        _summary('Attendance', total == 0 ? '—' : '$present/$total',
            Icons.fact_check_rounded, AppColors.success,
            () => _push(const TeacherMyAttendancePage())),
        const SizedBox(width: 8),
        _summary('Pending Tasks', '$pending', Icons.pending_actions_rounded,
            AppColors.warning, () => _push(const TeacherLeavePage())),
      ]),
      if (data.years.isNotEmpty) ...[
        const SizedBox(height: 12),
        _yearBar(data),
      ],
      const SizedBox(height: 16),
      _tabTitle('Teacher Modules', Icons.grid_view_rounded),
      const SizedBox(height: 10),
      _grid(_modules(user)),
    ];
  }

  List<Widget> _home(_DashboardData data) {
    final present =
        data.attendance.where((r) => r.status == 'PRESENT').length;
    final total = data.attendance.length;
    final percent = total > 0 ? present / total * 100 : 0.0;
    final pending = data.leaves.where((l) => l.status == 'PENDING').length;
    final collegeId = ref.read(authProvider).user?.collegeId;

    return [
      Row(children: [
        _stat('Attendance', '${percent.toStringAsFixed(0)}%',
            Icons.fact_check_rounded, AppColors.success,
            () => _push(const TeacherMyAttendancePage())),
        const SizedBox(width: 8),
        _stat("Today's Classes", '${data.todaySlots.length}',
            Icons.schedule_rounded, AppColors.primary,
            () => _push(const TeacherTimetablePage())),
        const SizedBox(width: 8),
        _stat('Pending Leave', '$pending', Icons.event_busy_rounded,
            AppColors.warning, () => _push(const TeacherLeavePage())),
      ]),
      const SizedBox(height: 16),
      Row(children: [
        _tabTitle("Today's Schedule", Icons.event_rounded),
        const Spacer(),
        IconButton(
          tooltip: 'Full week',
          icon: const Icon(Icons.calendar_view_week_rounded,
              color: AppColors.primary),
          onPressed: () => _push(const TeacherTimetablePage()),
        ),
      ]),
      const SizedBox(height: 8),
      if (data.todaySlots.isEmpty)
        _empty('No classes today',
            'You have no scheduled periods for ${DayNames.fullOf(DayNames.todayShort())}.')
      else
        ...data.todaySlots.map(_todayRow),
      const SizedBox(height: 8),
      _tabTitle('Quick Actions', Icons.bolt_rounded),
      const SizedBox(height: 10),
      _grid([
        _Tile('Take Attendance', 'Mark class attendance',
            Icons.how_to_reg_rounded, AppColors.primary,
            () => _push(const TeacherTakeAttendancePage())),
        _Tile('My Timetable', 'Periods this week',
            Icons.calendar_month_rounded, AppColors.accent,
            () => _push(const TeacherTimetablePage())),
        _Tile('My Attendance', 'Your records', Icons.fact_check_rounded,
            AppColors.success, () => _push(const TeacherMyAttendancePage())),
        _Tile('Leave', 'Apply & track', Icons.event_note_rounded,
            AppColors.warning, () => _push(const TeacherLeavePage())),
        _Tile('Exams', 'Manage examinations',
            Icons.assignment_turned_in_rounded, AppColors.primary,
            () => _push(const TeacherExamsPage())),
        _Tile(
            'Discipline',
            'View cases',
            Icons.gavel_rounded,
            AppColors.danger,
            () => _push(DisciplineCasesPage(
                collegeId: collegeId, canManage: true, canApprove: false))),
        _Tile(
            'Homework',
            'Create & grade',
            Icons.assignment_rounded,
            AppColors.primary,
            () => _push(HomeworkPage(
                collegeId: collegeId, canCreate: true, canGrade: true))),
        _Tile('Notifications', 'Alerts & updates', Icons.notifications_rounded,
            AppColors.accent, () => _push(const NotificationsPage())),
      ]),
      const SizedBox(height: 16),
      _tabTitle('My Subjects', Icons.menu_book_rounded),
      const SizedBox(height: 10),
      if (data.assignments.isEmpty)
        _empty('No subjects assigned yet',
            'Your administrator has not assigned any subjects to you.')
      else
        ...data.assignments.map(_subjectCard),
    ];
  }

  List<_Tile> _modules(dynamic user) {
    final collegeId = user?.collegeId;
    return [
      _Tile('My Classes', 'View assigned classes', Icons.class_rounded,
          AppColors.primary, () => _push(const TeacherMyClassesPage())),
      _Tile('My Subjects', 'Subjects & curriculum', Icons.menu_book_rounded,
          AppColors.accent, () => _push(const TeacherMySubjectsPage())),
      _Tile('Take Attendance', 'Mark class attendance',
          Icons.how_to_reg_rounded, AppColors.success,
          () => _push(const TeacherTakeAttendancePage())),
      _Tile('Timetable', 'Class schedules & periods',
          Icons.calendar_month_rounded, AppColors.orange,
          () => _push(const TeacherTimetablePage())),
      _Tile('Exams', 'Manage examinations',
          Icons.assignment_turned_in_rounded, AppColors.danger,
          () => _push(TeacherExamsPage(collegeId: collegeId))),
      _Tile(
          'Homework',
          'Create & grade homework',
          Icons.assignment_rounded,
          AppColors.primary,
          () => _push(HomeworkPage(
              collegeId: collegeId, canCreate: true, canGrade: true))),
      if (moduleEnabled(ref.watch(modulesProvider), 'lesson_plan'))
        _Tile('Lesson Plan', 'Plan & review lessons', Icons.auto_stories_rounded,
          AppColors.primary,
          () => context.push('/college/$collegeId/lesson-plans')),
      _Tile(
          'Discipline',
          'View discipline cases',
          Icons.gavel_rounded,
          AppColors.danger,
          () => _push(DisciplineCasesPage(
              collegeId: collegeId, canManage: true, canApprove: false))),
      _Tile('Leave Management', 'Apply & track leave', Icons.event_note_rounded,
          AppColors.warning, () => _push(const TeacherLeavePage())),
      if (moduleEnabled(ref.watch(modulesProvider), 'chat'))
        _Tile('Chat', 'Message your students', Icons.forum_rounded,
            AppColors.accent, () => _push(const ChatListPage())),
      _Tile('Notifications', 'Alerts & updates', Icons.notifications_rounded,
          AppColors.accent, () => _push(const NotificationsPage())),
    ];
  }

  // ═════════════════════════ Widgets ═════════════════════════

  Text _t(String v, double size,
          [Color c = AppColors.textPrimary,
          FontWeight w = FontWeight.w600,
          int lines = 1]) =>
      Text(v,
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
          style:
              TextStyle(fontSize: size, color: c, fontWeight: w, height: 1.25));

  Color _tint(Color c, [double o = 0.1]) =>
      Color.alphaBlend(c.withOpacity(o), AppColors.surface);

  BoxDecoration _cardDeco() => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: AppColors.primary.withOpacity(.10),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      );

  Widget _tappable(VoidCallback onTap, Widget child) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: _cardDeco(),
        child: Material(
          color: Colors.transparent,
          child: InkWell(onTap: onTap, child: child),
        ),
      );

  Widget _header(dynamic user, _DashboardData data, String name) {
    final url =
        (data.profile?.profileUrl ?? user?.avatarUrl)?.toString().trim() ?? '';
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        padding: EdgeInsets.fromLTRB(
            8, MediaQuery.of(context).padding.top + 8, 8, 24),
        child: Row(children: [
          if (widget.embedded && widget.onOpenDrawer != null)
            IconButton(
              tooltip: 'Menu',
              icon: const Icon(Icons.menu_rounded, color: Colors.white),
              onPressed: widget.onOpenDrawer,
            )
          else
            const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t(_greeting(), 12, Colors.white70),
                _t(name, 18, Colors.white, FontWeight.w800),
              ],
            ),
          ),
          const NotificationsBell(color: Colors.white),
          if (widget.embedded)
            IconButton(
              tooltip: 'Profile',
              onPressed: () => _push(const TeacherProfilePage()),
              icon: CircleAvatar(
                radius: 16,
                backgroundColor: Colors.white24,
                backgroundImage: url.isEmpty ? null : NetworkImage(url),
                child: url.isEmpty
                    ? const Icon(Icons.person_rounded,
                        size: 18, color: Colors.white)
                    : null,
              ),
            )
          else ...[
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              onPressed: _refresh,
            ),
            IconButton(
              tooltip: 'Logout',
              icon: const Icon(Icons.logout_rounded, color: Colors.white),
              onPressed: _logout,
            ),
          ],
        ]),
      ),
    );
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Widget _banner(dynamic user, _DashboardData data, String name) {
    final p = data.profile;
    final url = (p?.profileUrl ?? user?.avatarUrl)?.toString().trim() ?? '';
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
        .join();
    final chips = <(IconData, String?)>[
      (Icons.confirmation_number_rounded, p?.employeeId),
      (Icons.apartment_rounded, p?.departmentName ?? p?.department),
      (Icons.account_balance_rounded, user?.collegeName?.toString()),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: Colors.white24,
            backgroundImage: url.isEmpty ? null : NetworkImage(url),
            child: url.isEmpty
                ? _t(initials.isEmpty ? 'T' : initials, 20, Colors.white,
                    FontWeight.w900)
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t(name, 17, Colors.white, FontWeight.w800, 2),
                _t(p?.designation ?? 'Faculty', 12.5, Colors.white70),
              ],
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in chips)
            if ((c.$2 ?? '').isNotEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(20)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(c.$1, size: 13, color: Colors.white),
                  const SizedBox(width: 5),
                  Flexible(
                      child: _t(c.$2!, 11.5, Colors.white, FontWeight.w800)),
                ]),
              ),
        ]),
      ]),
    );
  }

  Widget _summary(String label, String value, IconData icon, Color color,
          VoidCallback onTap) =>
      Expanded(
        child: _tappable(
          onTap,
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: _tint(color, .14),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _t(value, 18, color, FontWeight.w900),
                    _t(label, 10.5, AppColors.textPrimary, FontWeight.w700, 2),
                  ],
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _stat(String label, String value, IconData icon, Color color,
          VoidCallback onTap) =>
      Expanded(
        child: _tappable(
          onTap,
          Container(
            width: double.infinity,
            color: _tint(color, .08),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            child: Column(children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 4),
              _t(value, 18, color, FontWeight.w900),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _t(
                      label, 10.5, AppColors.textPrimary, FontWeight.w700)),
            ]),
          ),
        ),
      );

  Widget _yearBar(_DashboardData data) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: _cardDeco(),
        child: Row(children: [
          const Icon(Icons.calendar_today_rounded,
              size: 18, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: data.selectedYearId,
                items: [
                  for (final y in data.years)
                    DropdownMenuItem(
                        value: y.id,
                        child: _t(y.name, 13.5, AppColors.textPrimary,
                            FontWeight.w700)),
                ],
                onChanged: (id) {
                  if (id == null || id.isEmpty) return;
                  setState(() {
                    _selectedYearId = id;
                    _future = _loadData();
                  });
                },
              ),
            ),
          ),
        ]),
      );

  Widget _tabTitle(String title, IconData icon) => Align(
        alignment: Alignment.centerLeft,
        widthFactor: 1,
        child: ClipPath(
          clipper: _TabClipper(),
          child: Container(
            width: 210,
            height: 36,
            padding: const EdgeInsets.only(left: 14),
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(children: [
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              _t(title, 14, Colors.white, FontWeight.w800),
            ]),
          ),
        ),
      );

  Widget _grid(List<_Tile> tiles) => LayoutBuilder(
        builder: (_, box) => GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: box.maxWidth >= 520 ? 3 : 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 136,
          ),
          itemCount: tiles.length,
          itemBuilder: (_, i) {
            final m = tiles[i];
            return _tappable(
              m.onTap,
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: _tint(m.color, .14),
                      child: Icon(m.icon, size: 21, color: m.color),
                    ),
                    const Spacer(),
                    _t(m.label, 13.5, AppColors.textPrimary, FontWeight.w800),
                    const SizedBox(height: 2),
                    _t(m.subtitle, 11, AppColors.textMuted, FontWeight.w500, 2),
                  ],
                ),
              ),
            );
          },
        ),
      );

  Widget _listCard(Widget leading, List<Widget> lines) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: _cardDeco(),
          child: Container(
            decoration: const BoxDecoration(
                border: Border(
                    left: BorderSide(color: AppColors.primary, width: 5))),
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: _tint(AppColors.primary, .12),
                child: leading,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: lines),
              ),
            ]),
          ),
        ),
      );

  Widget _todayRow(TeacherClassSlot slot) {
    final window = periodWindowLabel(slot.config, slot.entry.period);
    final room = slot.entry.room?.trim() ?? '';
    return _listCard(
      _t('P${slot.entry.period}', 14, AppColors.primary, FontWeight.w900),
      [
        _t(slot.entry.subjectName ?? slot.assignment.subjectName, 15,
            AppColors.textPrimary, FontWeight.w800, 2),
        const SizedBox(height: 2),
        _t('${slot.entry.subjectCode ?? slot.assignment.subjectCode} · ${slot.assignment.semesterName}',
            12, AppColors.textMuted),
        const SizedBox(height: 4),
        _t(room.isEmpty ? window : '$window · $room', 12, AppColors.accent,
            FontWeight.w700, 2),
      ],
    );
  }

  Widget _subjectCard(TeachingAssignmentModel a) => _listCard(
        const Icon(Icons.menu_book_rounded,
            color: AppColors.primary, size: 22),
        [
          _t(a.subjectName, 15, AppColors.textPrimary, FontWeight.w800, 2),
          const SizedBox(height: 2),
          _t('${a.subjectCode} · Year ${a.yearOfStudy} · ${a.semesterName}', 12,
              AppColors.textMuted, FontWeight.w600, 2),
          if (a.isPrimary) ...[
            const SizedBox(height: 4),
            _t('Primary', 11, AppColors.success, FontWeight.w900),
          ],
        ],
      );

  Widget _empty(String title, String subtitle) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(22),
        decoration: _cardDeco(),
        child: Column(children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: _tint(AppColors.primary, .10),
            child: const Icon(Icons.event_note_rounded,
                color: AppColors.primary, size: 28),
          ),
          const SizedBox(height: 10),
          _t(title, 14.5, AppColors.textPrimary, FontWeight.w800, 2),
          const SizedBox(height: 4),
          _t(subtitle, 12.5, AppColors.textMuted, FontWeight.w500, 4),
        ]),
      );

  Widget _noStaff() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _empty('No staff profile linked',
                'This login is not linked to a staff record. Contact your administrator.'),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _logout,
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textOnPrimary),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Logout'),
            ),
          ]),
        ),
      );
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

class _Tile {
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _Tile(this.label, this.subtitle, this.icon, this.color, this.onTap);
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(0, s.height - 8)
    ..quadraticBezierTo(s.width * .45, s.height + 4, s.width * .75, s.height - 3)
    ..quadraticBezierTo(s.width * .9, s.height - 7, s.width, s.height - 18)
    ..lineTo(s.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _TabClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(s.width, 0)
    ..quadraticBezierTo(s.width - 14, s.height, s.width - 40, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}