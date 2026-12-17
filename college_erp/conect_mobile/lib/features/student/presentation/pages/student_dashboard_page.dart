import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/student_dashboard_model.dart';
import '../../data/student_dashboard_repository.dart';
import '../../../notifications/presentation/widgets/notifications_bell.dart';
import '../../../notifications/presentation/pages/notifications_page.dart';
import '../../../../shared/widgets/app_bottom_nav.dart';
import '../../../feeds/presentation/pages/feeds_page.dart';
import '../../../records/presentation/pages/student_results_page.dart';
import '../../../feeds/presentation/pages/profile_page.dart';

final _studentDashboardRepoProvider = Provider<StudentDashboardRepository>(
  (ref) => StudentDashboardRepository(),
);

/// Dedicated landing page for college students (COLLEGE_STUDENT).
/// Every section is backed by the student's own real data via `/me/dashboard`.
class StudentDashboardPage extends ConsumerStatefulWidget {
  const StudentDashboardPage({super.key});

  @override
  ConsumerState<StudentDashboardPage> createState() =>
      _StudentDashboardPageState();
}

class _StudentDashboardPageState extends ConsumerState<StudentDashboardPage> {
  late Future<StudentDashboardData> _future;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<StudentDashboardData> _load() =>
      ref.read(_studentDashboardRepoProvider).load();

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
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
      bottomNavigationBar: AppBottomNav(
        current: _tab,
        onTap: (i) => setState(() => _tab = i),
      ),
      body: SafeArea(child: _tabBody()),
    );
  }

  Widget _tabBody() {
    switch (_tab) {
      case 1:
        return const FeedsPage(embedded: true);
      case 2:
        return const NotificationsPage();
      case 3:
        return ProfilePage(userId: ref.read(authProvider).user?.id ?? '');
      default:
        return RefreshIndicator(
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
              return _buildBody(data);
            },
          ),
        );
    }
  }

  Widget _buildBody(StudentDashboardData data) {
    final p = data.profile!;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        20, 16, 20, 16 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        _profileCard(p),
        const SizedBox(height: 16),
        _statsRow(data),
        const SizedBox(height: 22),
        _sectionHeader("Today's Schedule"),
        const SizedBox(height: 12),
        if (data.todayClasses.isEmpty)
          _emptyCard('No classes today',
              'You have no scheduled periods for today.')
        else
          ...data.todayClasses.map(_todayRow),
        const SizedBox(height: 22),
        _sectionHeader('Quick Actions'),
        const SizedBox(height: 12),
        _actionsGrid(data),
        const SizedBox(height: 22),
        _sectionHeader('My Subjects'),
        const SizedBox(height: 12),
        if (data.subjects.isEmpty)
          _emptyCard('No subjects yet',
              'Your subjects appear here once your timetable is published.')
        else
          ...data.subjects.map(_subjectCard),
        const SizedBox(height: 22),
        _sectionHeader('Explore'),
        const SizedBox(height: 12),
        _exploreChips(),
      ],
    );
  }

  // ── Profile ────────────────────────────────────────────────────────────
  Widget _profileCard(StudentProfile p) {
    final initials = p.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
        .join();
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
              _avatar(p.photoUrl, initials),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.4)),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (p.course != null && p.course!.isNotEmpty) p.course!,
                        if (p.department != null && p.department!.isNotEmpty)
                          p.department!,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                    ),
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
              _pill(Icons.badge_rounded, p.studentId),
              if (p.semester != null) _pill(Icons.layers_rounded, 'Sem ${p.semester}'),
              if (p.rollNumber != null && p.rollNumber!.isNotEmpty)
                _pill(Icons.confirmation_number_rounded, p.rollNumber!),
              if (p.college != null && p.college!.name.isNotEmpty)
                _pill(Icons.account_balance_rounded, p.college!.name),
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
          : Text(initials.isEmpty ? 'S' : initials,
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
  Widget _statsRow(StudentDashboardData data) {
    return Row(
      children: [
        _statTile(
          label: 'Attendance',
          value: '${data.attendance.percent}',
          suffix: '%',
          icon: Icons.fact_check_rounded,
          color: AppColors.success,
          onTap: () => _showAttendance(data),
        ),
        const SizedBox(width: 12),
        _statTile(
          label: 'Fees Due',
          value: _inr(data.fees.totalDue),
          icon: Icons.account_balance_wallet_rounded,
          color: data.fees.totalDue > 0 ? AppColors.danger : AppColors.success,
          onTap: () => _showFees(data),
        ),
        const SizedBox(width: 12),
        _statTile(
          label: "Today's Classes",
          value: '${data.todayClasses.length}',
          icon: Icons.schedule_rounded,
          color: AppColors.primary,
          onTap: () => _showTimetable(data),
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 19,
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
  Widget _todayRow(StudentClassSlot slot) {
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
              child: Text('P${slot.period}',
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
                Text(slot.subjectName,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 4),
                Text(
                    [
                      if (slot.subjectCode.isNotEmpty) slot.subjectCode,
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
          Row(
            children: [
              const Icon(Icons.schedule_rounded,
                  size: 13, color: AppColors.accent),
              const SizedBox(width: 4),
              Text(slot.time,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accent)),
            ],
          ),
        ],
      ),
    );
  }

  // ── Quick actions ──────────────────────────────────────────────────────
  Widget _actionsGrid(StudentDashboardData data) {
    final actions = <_ActionTile>[
      _ActionTile('Attendance', Icons.fact_check_rounded, AppColors.success,
          () => _showAttendance(data)),
      _ActionTile('Fees', Icons.account_balance_wallet_rounded, AppColors.danger,
          () => _showFees(data)),
      _ActionTile('Timetable', Icons.calendar_month_rounded, AppColors.primary,
          () => _showTimetable(data)),
      _ActionTile('Subjects', Icons.menu_book_rounded, AppColors.accent,
          () => _showSubjects(data)),
      _ActionTile('Exams', Icons.assignment_rounded, AppColors.primary,
          () => context.push('/student/exams')),
      _ActionTile('My Results', Icons.grade_rounded, AppColors.primary,
          () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const StudentResultsPage()))),
      _ActionTile('Discipline', Icons.gavel_rounded, AppColors.danger,
          () => context.push('/discipline')),
      _ActionTile('Homework', Icons.assignment_rounded, AppColors.primary,
          () => context.push('/college/${ref.read(authProvider).user?.collegeId ?? ''}/homework')),
      _ActionTile('Notifications', Icons.notifications_rounded, AppColors.accent,
          () => context.push('/notifications')),
    ];
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final a in actions)
          SizedBox(
            width: (MediaQuery.of(context).size.width - 52) / 2,
            child: InkWell(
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
          ),
      ],
    );
  }

  // ── Subjects ───────────────────────────────────────────────────────────
  Widget _subjectCard(StudentSubject s) {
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
                Text(s.name,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                if (s.code.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(s.code,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Explore chips (user-facing shell) ──────────────────────────────────
  Widget _exploreChips() {
    final items = <_ExploreItem>[
      _ExploreItem('Campus', Icons.school_rounded, '/campus'),
      _ExploreItem('Events', Icons.celebration_rounded, '/events'),
      _ExploreItem('Careers', Icons.work_outline_rounded, '/careers'),
      _ExploreItem('Games', Icons.sports_esports_rounded, '/games'),
      _ExploreItem('Feed', Icons.dynamic_feed_rounded, '/feeds'),
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final it in items)
          InkWell(
            onTap: () => context.go(it.route),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(it.icon, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Text(it.label,
                      style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ── Detail sheets ──────────────────────────────────────────────────────
  void _showAttendance(StudentDashboardData data) {
    final a = data.attendance;
    _sheet(
      title: 'My Attendance',
      icon: Icons.fact_check_rounded,
      color: AppColors.success,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _miniStat('Percent', '${a.percent}%', AppColors.success),
              const SizedBox(width: 12),
              _miniStat('Present', '${a.present}', AppColors.primary),
              const SizedBox(width: 12),
              _miniStat('Total', '${a.total}', AppColors.accent),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Recent',
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          if (a.recent.isEmpty)
            _emptyCard('No attendance records yet',
                'Your daily attendance will appear here.')
          else
            ...a.recent.map((d) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Icon(
                        d.status == 'PRESENT'
                            ? Icons.check_circle_rounded
                            : d.status == 'ABSENT'
                                ? Icons.cancel_rounded
                                : Icons.remove_circle_outline,
                        size: 18,
                        color: d.status == 'PRESENT'
                            ? AppColors.success
                            : d.status == 'ABSENT'
                                ? AppColors.danger
                                : AppColors.textMuted,
                      ),
                      const SizedBox(width: 10),
                      Text(_fmtDate(d.date),
                          style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary)),
                      const Spacer(),
                      Text(d.status,
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted)),
                    ],
                  ),
                )),
        ],
      ),
    );
  }

  void _showFees(StudentDashboardData data) {
    final f = data.fees;
    _sheet(
      title: 'My Fees',
      icon: Icons.account_balance_wallet_rounded,
      color: f.totalDue > 0 ? AppColors.danger : AppColors.success,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _miniStat('Total', _inr(f.totalAmount), AppColors.accent),
              const SizedBox(width: 12),
              _miniStat('Paid', _inr(f.totalPaid), AppColors.success),
              const SizedBox(width: 12),
              _miniStat('Due', _inr(f.totalDue),
                  f.totalDue > 0 ? AppColors.danger : AppColors.success),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Recent',
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          if (f.recent.isEmpty)
            _emptyCard('No fees recorded',
                'Your fee statements will appear here.')
          else
            ...f.recent.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.feeType,
                                style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary)),
                            Text('${item.academicYear} · Sem ${item.semester}',
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                      Text(_inr(item.due),
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: item.due > 0
                                  ? AppColors.danger
                                  : AppColors.success)),
                    ],
                  ),
                )),
        ],
      ),
    );
  }

  void _showTimetable(StudentDashboardData data) {
    _sheet(
      title: "Today's Timetable",
      icon: Icons.calendar_month_rounded,
      color: AppColors.primary,
      child: data.todayClasses.isEmpty
          ? _emptyCard('No classes today',
              'You have no scheduled periods for today.')
          : Column(
              children: data.todayClasses.map(_todayRow).toList(),
            ),
    );
  }

  void _showSubjects(StudentDashboardData data) {
    _sheet(
      title: 'My Subjects',
      icon: Icons.menu_book_rounded,
      color: AppColors.accent,
      child: data.subjects.isEmpty
          ? _emptyCard('No subjects yet',
              'Your subjects appear here once your timetable is published.')
          : Column(
              children: data.subjects.map(_subjectCard).toList(),
            ),
    );
  }

  void _sheet({
    required String title,
    required IconData icon,
    required Color color,
    required Widget child,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.95,
        minChildSize: 0.3,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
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
                  const SizedBox(width: 12),
                  Text(title,
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary)),
                ],
              ),
              const SizedBox(height: 18),
              child,
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniStat(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: color)),
            const SizedBox(height: 3),
            Text(label,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }

  // ── Shared bits ────────────────────────────────────────────────────────
  Widget _sectionHeader(String title) {
    return Row(
      children: [
        const Icon(Icons.circle, size: 8, color: AppColors.primary),
        const SizedBox(width: 8),
        Text(title,
            style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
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

  // ── Formatters ─────────────────────────────────────────────────────────
  String _inr(int amount) {
    final s = amount.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '₹$buf';
  }

  String _fmtDate(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}';
  }
}

class _ActionTile {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _ActionTile(this.label, this.icon, this.color, this.onTap);
}

class _ExploreItem {
  final String label;
  final IconData icon;
  final String route;
  const _ExploreItem(this.label, this.icon, this.route);
}