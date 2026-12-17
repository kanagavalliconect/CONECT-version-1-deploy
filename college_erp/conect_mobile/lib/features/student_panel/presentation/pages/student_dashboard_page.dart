import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../student/data/student_dashboard_model.dart';
import '../../../notifications/presentation/widgets/notifications_bell.dart';
import '../../../../core/modules/modules_provider.dart';
import '../../../chat/presentation/pages/chat_list_page.dart';
import '../providers/student_workspace_provider.dart';
import '../widgets/student_dashboard_widgets.dart';
import 'student_attendance_page.dart';
import 'student_fees_page.dart';
import 'student_profile_page.dart';
import 'student_subjects_page.dart';
import 'student_teachers_page.dart';
import 'student_timetable_page.dart';

/// Dedicated landing page for college students (COLLEGE_STUDENT).
/// Everything here is backed by the student's own real data via `/me/dashboard`.
///
/// When [embedded] is true it is rendered inside `StudentHomeShell` (no own
/// AppBar / bottom nav) and shows the Campus dashboard: header, welcome banner,
/// summary cards and the Student Modules grid. Each module opens its own page.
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
    setState(() => _future = _load());
    await _future;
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

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _embeddedBody();

    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Student Panel',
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
      body: _embeddedBody(),
    );
  }

  Widget _embeddedBody() {
    final user = ref.watch(authProvider).user;
    final showChat = moduleEnabled(ref.watch(modulesProvider), 'chat');
    return ColoredBox(
      color: AppColors.surfaceAlt,
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: FutureBuilder<StudentDashboardData>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary));
              }
              final data = snapshot.data ?? const StudentDashboardData();
              if (!data.isStudent || data.profile == null) {
                return _noStudent();
              }
              final p = data.profile!;
              final name = p.name.isNotEmpty ? p.name : 'Student';
              return ListView(
                padding: EdgeInsets.fromLTRB(
                  16, 10, 16, 10 + MediaQuery.of(context).padding.bottom,
                ),
                children: [
                  StudentTopBar(
                    name: name,
                    avatarUrl: p.photoUrl ?? user?.avatarUrl,
                    bell: const NotificationsBell(color: AppColors.primary),
                    onProfileTap: () => _push(const StudentProfilePage()),
                  ),
                  const SizedBox(height: 16),
                  StudentProfileBanner(
                    greeting: _greeting(),
                    name: name,
                    course: p.course,
                    department: p.department,
                    studentId: p.studentId,
                    semester: p.semester?.toString(),
                    rollNumber: p.rollNumber,
                    college: p.college?.name,
                    avatarUrl: p.photoUrl ?? user?.avatarUrl,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      StudentSummaryCard(
                        label: 'Attendance',
                        value: '${data.attendance.percent}%',
                        icon: Icons.fact_check_rounded,
                        color: AppColors.success,
                        onTap: () => _push(const StudentAttendancePage()),
                      ),
                      const SizedBox(width: 12),
                      StudentSummaryCard(
                        label: 'Fees Due',
                        value: _inr(data.fees.totalDue),
                        icon: Icons.account_balance_wallet_rounded,
                        color: data.fees.totalDue > 0
                            ? AppColors.danger
                            : AppColors.success,
                        onTap: () => _push(const StudentFeesPage()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      StudentSummaryCard(
                        label: "Today's Classes",
                        value: '${data.todayClasses.length}',
                        icon: Icons.schedule_rounded,
                        color: AppColors.primary,
                        onTap: () => _push(const StudentTimetablePage()),
                      ),
                      const SizedBox(width: 12),
                      StudentSummaryCard(
                        label: 'My Subjects',
                        value: '${data.subjects.length}',
                        icon: Icons.menu_book_rounded,
                        color: AppColors.accent,
                        onTap: () => _push(const StudentSubjectsPage()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const StudentSectionHeader('Student Modules'),
                  const SizedBox(height: 12),
                  _modulesGrid(showChat, user?.collegeId ?? ''),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _modulesGrid(bool showChat, String collegeId) {
    final modules = <_ModuleTile>[
      _ModuleTile('Attendance', 'View your attendance', Icons.fact_check_rounded,
          AppColors.success, () => _push(const StudentAttendancePage())),
      _ModuleTile('Fees', 'Payments & dues',
          Icons.account_balance_wallet_rounded, AppColors.danger,
          () => _push(const StudentFeesPage())),
      _ModuleTile('Timetable', 'Class schedules', Icons.calendar_month_rounded,
          AppColors.primary, () => _push(const StudentTimetablePage())),
      _ModuleTile('Subjects', 'Your subjects', Icons.menu_book_rounded,
          AppColors.accent, () => _push(const StudentSubjectsPage())),
      _ModuleTile('Teachers', 'Your class teachers',
          Icons.person_rounded, AppColors.purple,
          () => _push(const StudentTeachersPage())),
      _ModuleTile('Exams', 'Examinations & results',
          Icons.assignment_turned_in_rounded, AppColors.primary,
          () => context.push('/student/exams')),
      _ModuleTile('Homework', 'Assignments & tasks', Icons.assignment_rounded,
          AppColors.orange, () => context.push('/college/$collegeId/homework')),
      _ModuleTile('Discipline', 'Cases & appeals', Icons.gavel_rounded,
          AppColors.danger, () => context.push('/discipline')),
      if (showChat)
        _ModuleTile('Chat', 'Message your teachers', Icons.forum_rounded,
            AppColors.accent, () => _push(const ChatListPage())),
      _ModuleTile('Digital ID', 'Your student ID card', Icons.badge_rounded,
          AppColors.accent, () => context.push('/digital-id')),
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
          StudentModuleCard(
            title: m.label,
            subtitle: m.subtitle,
            icon: m.icon,
            color: m.color,
            onTap: m.onTap,
          ),
      ],
    );
  }

  Widget _noStudent() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.account_circle_rounded,
                size: 52, color: AppColors.textMuted),
            const SizedBox(height: 14),
            const Text('No student profile linked',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 6),
            const Text(
                'This login is not linked to a student record. Contact your administrator.',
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

  String _inr(int amount) {
    final s = amount.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '₹$buf';
  }
}

class _ModuleTile {
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _ModuleTile(this.label, this.subtitle, this.icon, this.color, this.onTap);
}