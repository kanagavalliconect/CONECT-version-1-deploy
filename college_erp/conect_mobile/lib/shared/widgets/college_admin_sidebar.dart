import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/colleges/college_theme.dart';
import '../../features/colleges/data/college_api.dart';
import '../../features/colleges/presentation/pages/college_profile_page.dart';
import '../../features/colleges/presentation/providers/college_home_nav_provider.dart';
import '../../features/staff/presentation/pages/staff_list_page.dart';
import '../../features/student/presentation/pages/student_list_page.dart';
import '../../features/campus/presentation/pages/attendance_page.dart';
import '../../features/campus/presentation/pages/timetable_page.dart';
import '../../features/fees/presentation/pages/fees_dashboard_page.dart';
import '../../features/records/presentation/pages/fee_heads_page.dart';
import '../../features/records/presentation/pages/results_admin_page.dart';
import '../../features/records/presentation/pages/clinical_page.dart';

// ── UI-only design tokens (mirror the college dashboard) ──
const Color _gold = Color(0xFFE9B949);
const Color _goldDeep = Color(0xFFC9932B);
const Color _surfaceLine = Color(0xFFF0E6E9);

/// ONE shared College Admin sidebar used by the dashboard AND every module page.
///
/// Reproduces the exact maroon header + menu + academic section + logout of the
/// College Dashboard so a COLLEGE_ADMIN sees the same navigation everywhere.
/// Loads the college (name/code/status/logo) itself via [CollegeApi.me], so it
/// works on any page without extra wiring.
class CollegeAdminSidebar extends ConsumerStatefulWidget {
  final bool expanded;
  final bool inDrawer;

  /// Called after a navigation is triggered so the host can close its drawer.
  final VoidCallback? onNavigate;

  const CollegeAdminSidebar({
    super.key,
    this.expanded = true,
    this.inDrawer = false,
    this.onNavigate,
  });

  @override
  ConsumerState<CollegeAdminSidebar> createState() =>
      _CollegeAdminSidebarState();
}

class _CollegeAdminSidebarState extends ConsumerState<CollegeAdminSidebar> {
  Map<String, dynamic>? _college;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final college = await CollegeApi.instance
          .me()
          .catchError((_) => <String, dynamic>{});
      if (!mounted) return;
      setState(() {
        _college = college;
      });
    } catch (_) {
      // keep defaults; sidebar still renders
    }
  }

  String get _collegeId => _college?['id']?.toString() ?? '';
  String get _name => _college?['name']?.toString() ?? 'College';
  String get _code => _college?['code']?.toString() ?? '';
  String get _status => _college?['status']?.toString() ?? 'ACTIVE';

  bool get _expanded => widget.expanded;

  // ── Menu definitions (same as the College Dashboard) ──
  List<Map<String, dynamic>> _getMenuItems() {
    final user = ref.read(authProvider).user;
    final modules = user?.modules ?? [];
    final cid = _collegeId;
    final isSuperAdmin = (user?.role.toUpperCase() == 'SUPER_ADMIN');
    bool has(String key) => modules.contains(key) || modules.contains('*');

    final allItems = [
      {'title': 'College Dashboard', 'icon': Icons.dashboard_rounded, 'route': null, 'module': null},
      {'title': 'Student Management', 'icon': Icons.school_rounded, 'route': '/students', 'module': 'student_mgmt'},
      {'title': 'Staff Management', 'icon': Icons.person_rounded, 'route': '/staff', 'module': 'staff'},
      {'title': 'Admission Management', 'icon': Icons.assignment_ind_rounded, 'route': "/college/$cid/admissions", 'module': 'admissions'},
      {'title': 'Subjects & Timetable', 'icon': Icons.event_rounded, 'route': null, 'module': 'timetable'},
      {'title': 'Attendance Management', 'icon': Icons.check_circle_rounded, 'route': "/college/$cid/attendance", 'module': 'attendance'},
      {'title': 'Fees & Finance', 'icon': Icons.attach_money_rounded, 'route': "/college/$cid/fees", 'module': 'fees'},
      {'title': 'Examination Management', 'icon': Icons.assignment_rounded, 'route': '/college/$cid/exams', 'module': 'exams'},
      {'title': 'Homework', 'icon': Icons.assignment_rounded, 'route': "/college/$cid/homework", 'module': 'homework'},
      {'title': 'Discipline Management', 'icon': Icons.gavel_rounded, 'route': "/college/$cid/discipline", 'module': 'discipline'},
      {'title': 'Hostel Management', 'icon': Icons.bed_rounded, 'route': "/college/$cid/hostel/dashboard", 'module': 'hostel_management'},
      {'title': 'Notifications & Communication', 'icon': Icons.notifications_rounded, 'route': "/college/$cid/announcements", 'module': 'notifications'},
      {'title': 'Campus Feed', 'icon': Icons.layers, 'route': '/feeds', 'module': 'feed'},
      {'title': 'Fee Heads & Scholarships', 'icon': Icons.request_quote_rounded, 'route': null, 'module': 'fee_heads'},
      {'title': 'Results & Transcripts', 'icon': Icons.grade_rounded, 'route': null, 'module': 'exams'},
      {'title': 'Clinical Management', 'icon': Icons.local_hospital_rounded, 'route': null, 'module': 'clinical'},
      {'title': 'GPS Bus Live Tracking', 'icon': Icons.directions_bus_rounded, 'route': "/college/$cid/transport", 'module': 'transport'},
      {'title': 'Reports & Analytics', 'icon': Icons.bar_chart_rounded, 'route': null, 'module': 'reports'},
      {'title': 'Events', 'icon': Icons.event_available_rounded, 'route': "/college/$cid/events", 'module': 'notifications'},
      {'title': 'Careers', 'icon': Icons.work_outline_rounded, 'route': null, 'module': 'careers'},
      {'title': 'Profile & Settings', 'icon': Icons.settings_rounded, 'route': null, 'module': null},
    ];

    return allItems.where((item) {
      final module = item['module'] as String?;
      if (isSuperAdmin) return true;
      return module == null || has(module);
    }).toList();
  }

  List<Map<String, dynamic>> get _academicItems {
    final cid = _collegeId;
    return [
      {'title': 'Departments', 'icon': Icons.departure_board_rounded, 'route': '/college/$cid/academic/departments'},
      {'title': 'Courses', 'icon': Icons.book_rounded, 'route': '/college/$cid/academic/courses'},
      {'title': 'Subjects', 'icon': Icons.menu_book_rounded, 'route': '/college/$cid/academic/subjects'},
      {'title': 'Academic Years', 'icon': Icons.calendar_today_rounded, 'route': '/college/$cid/academic/years'},
      {'title': 'Course Offerings', 'icon': Icons.folder_rounded, 'route': '/college/$cid/academic/offerings'},
      {'title': 'Curriculum', 'icon': Icons.library_books_rounded, 'route': '/college/$cid/academic/curriculums'},
      {'title': 'Semesters', 'icon': Icons.folder_rounded, 'route': '/college/$cid/academic/semesters'},
      {'title': 'Rollover Year', 'icon': Icons.sync_rounded, 'route': '/college/$cid/academic/rollover'},
    ];
  }

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  void _afterNav() => widget.onNavigate?.call();

  /// Returns to the College Dashboard (pops any pushed module pages) and
  /// optionally selects an embedded bottom-nav tab (0=dashboard,1=feed,
  /// 2=career,3=events) so the side menu opens the SAME module as the bottom nav.
  void _goHome({int tab = 0}) {
    ref.read(collegeHomeTabProvider.notifier).state = tab;
    final router = GoRouter.of(context);
    // Replace the current College module route directly. Popping the root
    // Navigator first can remove the router's current page and land on the
    // School campus route instead of the College dashboard.
    _afterNav();
    router.go('/college/dashboard');
  }

  void _select(int i) {
    final items = _getMenuItems();
    if (i < 0 || i >= items.length) return;
    final item = items[i];
    final route = item['route'] as String?;
    final title = item['title'] as String;
    final cid = _collegeId;

    if (title == 'College Dashboard') {
      _goHome(tab: 0);
      return;
    }
    if (title == 'Campus Feed') {
      _goHome(tab: 1);
      return;
    }
    if (title == 'Careers') {
      _goHome(tab: 2);
      return;
    }
    if (title == 'Events') {
      _goHome(tab: 3);
      return;
    }
    if (title == 'Staff Management') {
      _afterNav();
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => const StaffListPage()));
      return;
    }
    if (title == 'Student Management') {
      _afterNav();
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => const StudentListPage()));
      return;
    }
    if (title == 'Attendance Management') {
      _afterNav();
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => AttendancePage(collegeId: cid)));
      return;
    }
    if (title == 'Subjects & Timetable') {
      _afterNav();
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => TimetablePage(collegeId: cid)));
      return;
    }
    if (title == 'Fees & Finance') {
      _afterNav();
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => FeesDashboardPage(collegeId: cid)));
      return;
    }
    if (title == 'Fee Heads & Scholarships') {
      _afterNav();
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => FeeHeadsPage(collegeId: cid)));
      return;
    }
    if (title == 'Results & Transcripts') {
      _afterNav();
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => ResultsAdminPage(collegeId: cid)));
      return;
    }
    if (title == 'Clinical Management') {
      _afterNav();
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => ClinicalPage(collegeId: cid)));
      return;
    }
    if (route != null && route.isNotEmpty) {
      _afterNav();
      context.push(route);
      return;
    }
    if (title == 'Profile & Settings') {
      _afterNav();
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CollegeProfilePage(collegeId: cid),
        ),
      );
      return;
    }
    // Reports & Analytics (and any other route-less item) → back to dashboard.
    _goHome(tab: 0);
  }

  @override
  Widget build(BuildContext context) {
    final items = _getMenuItems();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: widget.inDrawer
            ? null
            : const Border(right: BorderSide(color: _surfaceLine)),
      ),
      child: Column(
        children: [
          _sidebarHeader(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 10),
              children: [
                if (items.isNotEmpty) _menuTile(items, 0),
                _academicSection(),
                ...List.generate(items.length - 1, (i) => _menuTile(items, i + 1)),
              ],
            ),
          ),
          const Divider(height: 1, color: _surfaceLine),
          _logoutTile(),
          SizedBox(
              height: widget.inDrawer
                  ? MediaQuery.of(context).padding.bottom
                  : 0),
        ],
      ),
    );
  }

  Widget _sidebarHeader() {
    final topInset = widget.inDrawer ? MediaQuery.of(context).padding.top : 0.0;
    if (!_expanded) {
      return Container(
        height: 68,
        width: double.infinity,
        decoration:
            const BoxDecoration(gradient: CollegeColors.maroonGradient),
        child: Center(
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withOpacity(0.25)),
            ),
            child: const Icon(Icons.account_balance_rounded,
                color: Colors.white, size: 24),
          ),
        ),
      );
    }
    return Container(
      width: double.infinity,
      decoration:
          const BoxDecoration(gradient: CollegeColors.maroonGradient),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            top: -40,
            right: -30,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.07),
              ),
            ),
          ),
          Positioned(
            bottom: -50,
            left: -40,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _gold.withOpacity(0.10),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 22 + topInset, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_gold, _goldDeep],
                    ),
                  ),
                  child: Container(
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle),
                    child: Icon(Icons.account_balance_rounded,
                        color: AppColors.primary, size: 26),
                  ),
                ),
                const SizedBox(height: 14),
                Text(_name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        height: 1.25)),
                const SizedBox(height: 2),
                Text(_code,
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.85), fontSize: 11)),
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withOpacity(0.22)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: CollegeColors.statusColor(_status),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(_status,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _menuIconTile(IconData icon, bool selected, {double size = 36}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: selected
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.primary,
                  Color.lerp(AppColors.primary, Colors.black, 0.3)!,
                ],
              )
            : null,
        color: selected ? null : AppColors.textMuted.withOpacity(0.08),
        borderRadius: BorderRadius.circular(11),
        boxShadow: selected
            ? [
                BoxShadow(
                    color: AppColors.primary.withOpacity(0.30),
                    blurRadius: 10,
                    offset: const Offset(0, 4)),
              ]
            : null,
      ),
      child: Icon(icon,
          color: selected ? Colors.white : AppColors.textMuted, size: 19),
    );
  }

  Widget _menuTile(List<Map<String, dynamic>> items, int i) {
    final item = items[i];
    final selected = false; // module pages don't track a selected index
    final tile = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _select(i),
          child: Padding(
            padding:
                EdgeInsets.symmetric(horizontal: _expanded ? 8 : 0, vertical: 7),
            child: _expanded
                ? Row(
                    children: [
                      _menuIconTile(item['icon'] as IconData, selected),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          item['title'] as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: _menuIconTile(item['icon'] as IconData, selected,
                        size: 38)),
          ),
        ),
      ),
    );
    return _expanded
        ? tile
        : Tooltip(message: item['title'] as String, child: tile);
  }

  Widget _academicSection() {
    final academicItems = _academicItems;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.04),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary.withOpacity(0.08)),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            leading: _menuIconTile(Icons.school_rounded, false),
            title: const Text(
              'Academic Management',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
                color: AppColors.textPrimary,
              ),
            ),
            iconColor: AppColors.textMuted,
            collapsedIconColor: AppColors.textMuted,
            tilePadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 4, 8),
            initiallyExpanded: false,
            children:
                academicItems.map((item) => _academicTile(item)).toList(),
          ),
        ),
      ),
    );
  }

  Widget _academicTile(Map<String, dynamic> item) {
    final route = item['route'] as String?;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            if (route != null) {
              _afterNav();
              context.push(route);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: AppColors.textMuted.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(item['icon'] as IconData,
                      color: AppColors.textMuted, size: 16),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item['title'] as String,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded,
                    size: 16, color: AppColors.textMuted.withOpacity(0.6)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _logoutTile() {
    final tile = Padding(
      padding: const EdgeInsets.all(12),
      child: Material(
        color: AppColors.danger.withOpacity(0.07),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _logout,
          child: Padding(
            padding: EdgeInsets.symmetric(
                horizontal: _expanded ? 14 : 0, vertical: 12),
            child: _expanded
                ? Row(
                    children: [
                      Icon(Icons.logout_rounded,
                          color: AppColors.danger, size: 20),
                      const SizedBox(width: 12),
                      const Text('Logout',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.danger)),
                    ],
                  )
                : const Center(
                    child: Icon(Icons.logout_rounded,
                        color: AppColors.danger, size: 22)),
          ),
        ),
      ),
    );
    return _expanded ? tile : Tooltip(message: 'Logout', child: tile);
  }
}
