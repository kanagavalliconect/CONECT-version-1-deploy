import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../student/data/student_dashboard_model.dart';
import '../../../notifications/presentation/widgets/notifications_bell.dart';
import '../../../../core/modules/modules_provider.dart';
import '../../../chat/presentation/pages/chat_list_page.dart';
import '../providers/student_workspace_provider.dart';
import 'student_attendance_page.dart';
import 'student_fees_page.dart';
import 'student_profile_page.dart';
import 'student_subjects_page.dart';
import 'student_teachers_page.dart';
import 'student_timetable_page.dart';

/// Dedicated landing page for college students (COLLEGE_STUDENT).
/// When [embedded] is true it is rendered inside `StudentHomeShell`
/// (no bottom nav) and shows the Campus dashboard.
class StudentDashboardPage extends ConsumerStatefulWidget {
  final bool embedded;
  const StudentDashboardPage({super.key, this.embedded = false});

  @override
  ConsumerState<StudentDashboardPage> createState() =>
      _StudentDashboardPageState();
}

class _StudentDashboardPageState extends ConsumerState<StudentDashboardPage> {
  late Future<StudentDashboardData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<StudentDashboardData> _load() =>
      ref.read(studentWorkspaceProvider).load();

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    try {
      await _future;
    } catch (_) {
      // FutureBuilder shows the error state.
    }
  }

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  // Indian digit grouping: 1,00,000
  String _inr(int amount) {
    final s = amount.abs().toString();
    final head = s.length > 3 ? s.substring(0, s.length - 3) : '';
    final grouped = head.isEmpty
        ? s
        : '${head.replaceAllMapped(RegExp(r'\B(?=(\d{2})+$)'), (_) => ',')},${s.substring(s.length - 3)}';
    return '${amount < 0 ? '-' : ''}₹$grouped';
  }

  // ═════════════════════════ UI ═════════════════════════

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

  Widget _tappable(VoidCallback onTap, Widget child) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: AppColors.primary.withOpacity(.10),
                blurRadius: 12,
                offset: const Offset(0, 4)),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(onTap: onTap, child: child),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final showChat = moduleEnabled(ref.watch(modulesProvider), 'chat');
    final showLessonPlan = moduleEnabled(ref.watch(modulesProvider), 'lesson_plan');

    final body = ColoredBox(
      color: AppColors.background,
      child: FutureBuilder<StudentDashboardData>(
        future: _future,
        builder: (context, snapshot) {
          final waiting = snapshot.connectionState == ConnectionState.waiting;
          final data = snapshot.data;
          final p = data?.profile;
          final ready = data != null && data.isStudent && p != null;
          final name =
              ready && p.name.isNotEmpty ? p.name : (user?.name ?? 'Student');
          final url =
              (ready ? p.photoUrl ?? user?.avatarUrl : user?.avatarUrl)
                      ?.trim() ??
                  '';

          final Widget content;
          if (waiting && data == null) {
            content = const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          } else if (snapshot.hasError) {
            content = _message(Icons.cloud_off_rounded,
                'Could not load your dashboard', '${snapshot.error}',
                button: 'Retry', onPressed: _refresh);
          } else if (!ready) {
            content = _message(
                Icons.account_circle_rounded,
                'No student profile linked',
                'This login is not linked to a student record. Contact your administrator.',
                button: 'Logout',
                onPressed: _logout);
          } else {
            content = RefreshIndicator(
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
                      _banner(name, url, [
                        p.course,
                        p.department,
                        if (p.semester != null) 'Semester ${p.semester}',
                        p.studentId,
                        if (p.rollNumber != null) 'Roll ${p.rollNumber}',
                        p.college?.name,
                      ]),
                      const SizedBox(height: 14),
                      Row(children: [
                        _summary(
                            'Attendance',
                            '${data.attendance.percent}%',
                            Icons.fact_check_rounded,
                            AppColors.success,
                            () => _push(const StudentAttendancePage())),
                        const SizedBox(width: 8),
                        _summary(
                            'Fees Due',
                            _inr(data.fees.totalDue),
                            Icons.account_balance_wallet_rounded,
                            data.fees.totalDue > 0
                                ? AppColors.danger
                                : AppColors.success,
                            () => _push(const StudentFeesPage())),
                      ]),
                      const SizedBox(height: 8),
                      Row(children: [
                        _summary(
                            "Today's Classes",
                            '${data.todayClasses.length}',
                            Icons.schedule_rounded,
                            AppColors.primary,
                            () => _push(const StudentTimetablePage())),
                        const SizedBox(width: 8),
                        _summary(
                            'My Subjects',
                            '${data.subjects.length}',
                            Icons.menu_book_rounded,
                            AppColors.accent,
                            () => _push(const StudentSubjectsPage())),
                      ]),
                      const SizedBox(height: 16),
                      _tabTitle('Student Modules'),
                      const SizedBox(height: 10),
                      _grid(_modules(showChat, showLessonPlan, user?.collegeId ?? '')),
                    ],
                  ),
                ),
              ),
            );
          }

          return Column(children: [
            _header(name, url),
            Expanded(child: content),
          ]);
        },
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: widget.embedded ? body : Scaffold(body: body),
      ),
    );
  }

  Widget _header(String name, String url) => ClipPath(
        clipper: _WaveClipper(),
        child: Container(
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
          padding: EdgeInsets.fromLTRB(
              16, MediaQuery.of(context).padding.top + 8, 8, 24),
          child: Row(children: [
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
                onPressed: () => _push(const StudentProfilePage()),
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

  Widget _banner(String name, String url, List<Object?> details) => Container(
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
                  ? _t(name.isEmpty ? 'S' : name[0].toUpperCase(), 22,
                      Colors.white, FontWeight.w900)
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
                child: _t(name, 17, Colors.white, FontWeight.w800, 2)),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in details)
              if (d != null && d.toString().isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(20)),
                  child:
                      _t(d.toString(), 11.5, Colors.white, FontWeight.w800),
                ),
          ]),
        ]),
      );

  Widget _summary(String label, String value, IconData icon, Color color,
          VoidCallback onTap) =>
      Expanded(
        child: _tappable(
          onTap,
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: _tint(color, .14),
                child: Icon(icon, size: 19, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Shrinks large fee amounts instead of cutting them off.
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _t(value, 18, color, FontWeight.w900)),
                    _t(label, 10.5, AppColors.textPrimary, FontWeight.w700, 2),
                  ],
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _tabTitle(String title) => Align(
        alignment: Alignment.centerLeft,
        child: ClipPath(
          clipper: _TabClipper(),
          child: Container(
            width: 210,
            height: 36,
            padding: const EdgeInsets.only(left: 14),
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(children: [
              const Icon(Icons.grid_view_rounded,
                  size: 18, color: Colors.white),
              const SizedBox(width: 8),
              _t(title, 14, Colors.white, FontWeight.w800),
            ]),
          ),
        ),
      );

  List<_ModuleTile> _modules(bool showChat, bool showLessonPlan, String collegeId) => [
        _ModuleTile('Attendance', 'View your attendance',
            Icons.fact_check_rounded, AppColors.success,
            () => _push(const StudentAttendancePage())),
        _ModuleTile('Fees', 'Payments & dues',
            Icons.account_balance_wallet_rounded, AppColors.danger,
            () => _push(const StudentFeesPage())),
        _ModuleTile('Timetable', 'Class schedules',
            Icons.calendar_month_rounded, AppColors.primary,
            () => _push(const StudentTimetablePage())),
        _ModuleTile('Subjects', 'Your subjects', Icons.menu_book_rounded,
            AppColors.accent, () => _push(const StudentSubjectsPage())),
        _ModuleTile('Teachers', 'Your class teachers', Icons.person_rounded,
            AppColors.purple, () => _push(const StudentTeachersPage())),
        _ModuleTile('Exams', 'Examinations & results',
            Icons.assignment_turned_in_rounded, AppColors.primary,
            () => context.push('/student/exams')),
        _ModuleTile('Homework', 'Assignments & tasks', Icons.assignment_rounded,
            AppColors.orange,
            () => context.push('/college/$collegeId/homework')),
        if (showLessonPlan)
          _ModuleTile('Lesson Plan', 'View lesson plans',
            Icons.auto_stories_rounded, AppColors.orange,
            () => context.push('/college/$collegeId/lesson-plans')),
        _ModuleTile('Discipline', 'Cases & appeals', Icons.gavel_rounded,
            AppColors.danger, () => context.push('/discipline')),
        if (showChat)
          _ModuleTile('Chat', 'Message your teachers', Icons.forum_rounded,
              AppColors.accent, () => _push(const ChatListPage())),
        _ModuleTile('Digital ID', 'Your student ID card', Icons.badge_rounded,
            AppColors.accent, () => context.push('/digital-id')),
      ];

  Widget _grid(List<_ModuleTile> tiles) => LayoutBuilder(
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

  Widget _message(IconData icon, String title, String text,
          {required String button, required VoidCallback onPressed}) =>
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: _tint(AppColors.primary),
              child: Icon(icon, size: 36, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            _t(title, 16, AppColors.textPrimary, FontWeight.w800, 2),
            const SizedBox(height: 6),
            _t(text, 12.5, AppColors.textMuted, FontWeight.w500, 4),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textOnPrimary),
              child: Text(button),
            ),
          ]),
        ),
      );
}

class _ModuleTile {
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _ModuleTile(
      this.label, this.subtitle, this.icon, this.color, this.onTap);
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