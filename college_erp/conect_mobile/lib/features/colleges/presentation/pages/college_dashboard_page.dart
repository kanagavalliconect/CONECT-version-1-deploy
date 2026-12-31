import 'dart:convert';
import 'dart:typed_data';

import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/cached_image.dart';
import '../../../../shared/widgets/college_admin_sidebar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../college_theme.dart';
import '../../data/college_api.dart';
import '../providers/college_home_nav_provider.dart';
import 'college_profile_page.dart';
import 'college_detail_page.dart';
import 'department_bulk_upload_page.dart';
import '../../../staff/presentation/pages/staff_list_page.dart';
import '../../../student/presentation/pages/student_list_page.dart';
import '../../../feeds/presentation/pages/feeds_page.dart';
import '../../../campus/presentation/pages/attendance_page.dart';
import '../../../campus/presentation/pages/timetable_page.dart';
import '../../../fees/presentation/pages/fees_dashboard_page.dart';
import '../../../events/presentation/pages/events_page.dart';
import '../../../careers/presentation/pages/careers_page.dart';
import '../../../notifications/data/notifications_repository.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../../auth/presentation/widgets/welcome_popup.dart';

/// Responsive breakpoints
/// < 700   : phone  -> AppBar + Drawer (side menu) + bottom nav
/// 700-1100: tablet -> collapsible side rail (icons) that can expand
/// >= 1100 : desktop-> expanded side menu that can collapse
const double _kMobileMax = 700;
const double _kDesktopMin = 1100;
const Color _ink = AppColors.primary;

// ── UI-only design tokens ──
const Color _gold = Color(0xFFE9B949);
const Color _goldDeep = Color(0xFFC9932B);
const Color _surfaceLine = Color(0xFFF0E6E9);

class CollegeDashboardPage extends ConsumerStatefulWidget {
  const CollegeDashboardPage({super.key});
  @override
  ConsumerState<CollegeDashboardPage> createState() =>
      _CollegeDashboardPageState();
}

class _CollegeDashboardPageState extends ConsumerState<CollegeDashboardPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  int _selectedIndex = 0;
  bool _loading = true;
  bool? _collapsedOverride; // null = auto by screen width
  String? _error;
  Map<String, dynamic>? _college;
  Map<String, dynamic>? _collegeStats;
  List<Map<String, dynamic>> _admins = [];
  List<Map<String, dynamic>> _academicYears = [];
  bool _ayLoading = false;
  List<Map<String, dynamic>> _menuItems = [];
  int _unread = 0;

  List<Map<String, dynamic>> _getMenuItems(WidgetRef ref) {
    final user = ref.read(authProvider).user;
    final modules = user?.modules ?? [];
    final collegeId = _college?['id']?.toString() ?? '';

    bool isSuperAdmin = (user?.role?.toUpperCase() == 'SUPER_ADMIN');

    bool has(String key) => modules.contains(key) || modules.contains('*');

    final allItems = [
      {'title': 'College Dashboard', 'icon': Icons.dashboard_rounded, 'route': null, 'module': null, 'index': 0},
      {'title': 'Staff Management', 'icon': Icons.person_rounded, 'route': '/staff', 'module': 'staff', 'index': 1},
      {'title': 'Campus Feed', 'icon': Icons.layers, 'route': '/feeds', 'module': 'feed', 'index': 2},
      {'title': 'Student Management', 'icon': Icons.school_rounded, 'route': '/students', 'module': 'student_mgmt', 'index': 3},
      {'title': 'Admission Management', 'icon': Icons.assignment_ind_rounded, 'route': "/college/$collegeId/admissions", 'module': 'admissions', 'index': 16},
      {'title': 'Subjects & Timetable', 'icon': Icons.event_rounded, 'route': null, 'module': 'timetable', 'index': 4},
      {'title': 'Attendance Management', 'icon': Icons.check_circle_rounded, 'route': "/college/$collegeId/attendance", 'module': 'attendance', 'index': 5},
      {'title': 'Examination Management', 'icon': Icons.assignment_rounded, 'route': '/college/$collegeId/exams', 'module': 'exams', 'index': 6},
      {'title': 'Fees & Finance', 'icon': Icons.attach_money_rounded, 'route': '/college/$collegeId/fees', 'module': 'fees', 'index': 7},
      {'title': 'GPS Bus Live Tracking', 'icon': Icons.directions_bus_rounded, 'route': '/college/$collegeId/transport', 'module': 'transport', 'index': 8},
      {'title': 'Discipline Management', 'icon': Icons.gavel_rounded, 'route': '/college/$collegeId/discipline', 'module': 'discipline', 'index': 14},
      {'title': 'Homework', 'icon': Icons.assignment_rounded, 'route': '/college/$collegeId/homework', 'module': 'homework', 'index': 15},
      {'title': 'Lesson Plan', 'icon': Icons.menu_book_rounded, 'route': '/college/$collegeId/lesson-plans', 'module': 'lesson_plan', 'index': 16},
      {'title': 'Notifications & Communication', 'icon': Icons.notifications_rounded, 'route': "/college/$collegeId/announcements", 'module': 'notifications', 'index': 9},
      {'title': 'Reports & Analytics', 'icon': Icons.bar_chart_rounded, 'route': null, 'module': 'reports', 'index': 10},
      {'title': 'Events', 'icon': Icons.event_available_rounded, 'route': "/college/$collegeId/events", 'module': 'notifications', 'index': 11},
      {'title': 'Careers', 'icon': Icons.work_outline_rounded, 'route': null, 'module': 'careers', 'index': 12},
      {'title': 'Profile & Settings', 'icon': Icons.settings_rounded, 'route': null, 'module': null, 'index': 13},
    ];

    return allItems.where((item) {
      final module = item['module'] as String?;
      // Super Admin sees all modules regardless of modules array
      if (isSuperAdmin) return true;
      return module == null || has(module);
    }).toList();
  }

  List<Map<String, dynamic>> get _academicItems {
    final collegeId = _college?['id']?.toString() ?? '';
    return [
      {'title': 'Departments', 'icon': Icons.departure_board_rounded, 'route': '/college/$collegeId/academic/departments'},
      {'title': 'Courses', 'icon': Icons.book_rounded, 'route': '/college/$collegeId/academic/courses'},
      {'title': 'Subjects', 'icon': Icons.menu_book_rounded, 'route': '/college/$collegeId/academic/subjects'},
      {'title': 'Academic Years', 'icon': Icons.calendar_today_rounded, 'route': '/college/$collegeId/academic/years'},
      {'title': 'Course Offerings', 'icon': Icons.folder_rounded, 'route': '/college/$collegeId/academic/offerings'},
      {'title': 'Curriculum', 'icon': Icons.library_books_rounded, 'route': '/college/$collegeId/academic/curriculums'},
      {'title': 'Semesters', 'icon': Icons.folder_rounded, 'route': '/college/$collegeId/academic/semesters'},
      {'title': 'Rollover Year', 'icon': Icons.sync_rounded, 'route': '/college/$collegeId/academic/rollover'},
    ];
  }

  @override
  void initState() {
    super.initState();
    _load();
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

  // ───────────────────────── DATA ─────────────────────────
  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final college = await CollegeApi.instance
          .me()
          .catchError((_) => <String, dynamic>{});
      if (!mounted) return;
      final cid = college['id']?.toString() ?? '';
      final results = await Future.wait([
        CollegeApi.instance.detail(cid).catchError((_) => <String, dynamic>{}),
        CollegeApi.instance
            .adminsFor(cid)
            .catchError((_) => <Map<String, dynamic>>[]),
        CollegeApi.instance
            .paymentsFor(cid)
            .catchError((_) => <Map<String, dynamic>>[]),
        CollegeApi.instance
            .activityFor(cid)
            .catchError((_) => <Map<String, dynamic>>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _college = results[0] as Map<String, dynamic>;
        _admins = results[1] as List<Map<String, dynamic>>;
        _college!['payments'] = results[2] as List<Map<String, dynamic>>;
        _college!['activity'] = results[3] as List<Map<String, dynamic>>;
        _loading = false;

        // Fetch college stats (student count, staff count, attendance, fees)
        _loadCollegeStats();
      });
      _loadAcademicYears();
      _loadUnread();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadUnread() async {
    try {
      final count = await notificationsRepositoryProvider.unreadCount();
      if (mounted) setState(() => _unread = count);
    } catch (_) {}
  }

  Future<void> _loadAcademicYears() async {
    final cid = _college?['id']?.toString() ?? '';
    if (cid.isEmpty) return;
    setState(() => _ayLoading = true);
    try {
      final years = await CollegeApi.instance.academicYears(cid);
      if (!mounted) return;
      setState(() {
        _academicYears = years.cast<Map<String, dynamic>>();
        _ayLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _ayLoading = false);
    }
  }

  /// (Re)loads college stats so the Current Academic Year Analytics section
  /// reflects the currently selected academic year.
  ///
  /// studentCount, staffCount, feesCollected, admissionCount come from
  /// /colleges/:id/stats. todayPresentStudents comes from the same
  /// /colleges/:id/attendance/overall-stats endpoint that the Attendance
  /// Management page already uses (it returns correct present counts for
  /// both daily and period attendance).
  Future<void> _loadCollegeStats() async {
    final cid = _college?['id']?.toString() ?? '';
    if (cid.isEmpty) return;
    final today = _todayStr();
    print('[Dashboard] loading stats for cid=$cid date=$today');

    Map<String, dynamic> stats = {};
    try {
      final collegeStats =
          await CollegeApi.instance.collegeStats(cid, date: today);
      print('[Dashboard] collegeStats OK: $collegeStats');
      stats = Map<String, dynamic>.from(collegeStats);
    } catch (e) {
      print('[Dashboard] collegeStats FAILED: $e');
    }

    // todayPresentStudents from the working overall-stats endpoint
    try {
      final overall =
          await CollegeApi.instance.collegeOverallStats(cid, date: today);
      print('[Dashboard] collegeOverallStats OK: $overall');
      final present = (overall['present'] as num?)?.toInt() ?? 0;
      stats['todayPresentStudents'] = present;
    } catch (e) {
      print('[Dashboard] collegeOverallStats FAILED: $e');
    }

    if (mounted) {
      setState(() => _collegeStats = stats);
    }
  }

  String _todayStr() {
    final d = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  String get _name => _college?['name']?.toString() ?? 'College';
  String get _code => _college?['code']?.toString() ?? '';
  String get _status =>
      (_college?['status']?.toString() ?? 'PENDING').toUpperCase();

  /// Bottom sheet to pick which academic year is the current one.
  Future<void> _showYearPicker() async {
    final cid = _college?['id']?.toString() ?? '';
    if (cid.isEmpty) return;
    if (_academicYears.isEmpty) {
      context.push('/college/$cid/academic/years');
      return;
    }
    final currentId = _academicYears.firstWhere(
      (y) => y['isCurrent'] == true,
      orElse: () => <String, dynamic>{},
    )['id'];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.calendar_month_rounded,
                    size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                const Text(
                  'Select current academic year',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.pop(sheetCtx),
                  child: const Text('Close'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ..._academicYears.map((y) {
              final id = y['id']?.toString() ?? '';
              final selected = id == currentId;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? AppColors.primary : AppColors.textMuted,
                ),
                title: Text(
                  y['name']?.toString() ?? '—',
                  style: TextStyle(
                    fontWeight:
                        selected ? FontWeight.w800 : FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  selected ? 'Current' : (y['status']?.toString() ?? ''),
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textMuted),
                ),
                onTap: selected
                    ? null
                    : () async {
                        Navigator.pop(sheetCtx);
                        await _setCurrentYear(id);
                      },
              );
            }),
          ],
        ),
      ),
    );
  }

  /// Reads a value from the college map, falls back to a design placeholder.
  String _val(String key, String fallback) {
    final v = _college?[key];
    return (v == null || v.toString().isEmpty) ? fallback : v.toString();
  }

  Uint8List? _decodeBase64Image(String dataUri) {
    try {
      final comma = dataUri.indexOf(',');
      if (comma < 0) return null;
      return base64Decode(dataUri.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }

  Widget _bannerImage(String img) {
    if (img.isEmpty) {
      return const SizedBox.shrink();
    }
    if (img.startsWith('data:')) {
      final bytes = _decodeBase64Image(img);
      if (bytes == null) return const SizedBox.shrink();
      return Image.memory(bytes, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink());
    }
    if (img.startsWith('http')) {
      return CachedImage(img, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink());
    }
    return const SizedBox.shrink();
  }

  /// Formats fee amount as Indian currency (₹) with Lakh suffix.
  String _formatMoney(dynamic amount) {
    if (amount == null) return '₹0';
    final num val = num.tryParse(amount.toString()) ?? 0;
    if (val >= 100000) return '₹${(val / 100000).toStringAsFixed(1)}L';
    if (val >= 1000) return '₹${(val / 1000).toStringAsFixed(1)}K';
    return '₹$val';
  }

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  void _select(int i, {bool closeDrawer = false}) {
    final item = _menuItems[i];
    final route = item['route'] as String?;
    final title = item['title'] as String;

    // Staff Management — open directly within college admin panel
    if (title == 'Staff Management') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const StaffListPage(),
        ),
      );
      if (closeDrawer) _scaffoldKey.currentState?.closeDrawer();
      return;
    }

    // Student Management — open directly within college admin panel
    if (title == 'Student Management') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const StudentListPage(),
        ),
      );
      if (closeDrawer) _scaffoldKey.currentState?.closeDrawer();
      return;
    }

    // Attendance Management — open directly within college admin panel
    if (title == 'Attendance Management') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AttendancePage(collegeId: _college?['id']?.toString()),
        ),
      );
      if (closeDrawer) _scaffoldKey.currentState?.closeDrawer();
      return;
    }

    // Subjects & Timetable — open directly within college admin panel
    if (title == 'Subjects & Timetable') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TimetablePage(collegeId: _college?['id']?.toString()),
        ),
      );
      if (closeDrawer) _scaffoldKey.currentState?.closeDrawer();
      return;
    }

    // Fees & Finance — open the premium dashboard within the college admin panel
    if (title == 'Fees & Finance') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              FeesDashboardPage(collegeId: _college?['id']?.toString()),
        ),
      );
      if (closeDrawer) _scaffoldKey.currentState?.closeDrawer();
      return;
    }

    // Navigate to route if the menu item has one
    if (route != null && route.isNotEmpty) {
      context.push(route);
      if (closeDrawer) _scaffoldKey.currentState?.closeDrawer();
      return;
    }

    // Profile & Settings
    if (i == _menuItems.length - 1) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CollegeProfilePage(
            collegeId: _college?['id']?.toString() ?? '',
          ),
        ),
      );
      if (closeDrawer) _scaffoldKey.currentState?.closeDrawer();
      return;
    }

    setState(() => _selectedIndex = i);
    if (closeDrawer) _scaffoldKey.currentState?.closeDrawer();
  }

  // ───────────────────────── BUILD ─────────────────────────
  @override
  Widget build(BuildContext context) {
    _menuItems = _getMenuItems(ref);
    final mobileTab = ref.watch(collegeHomeTabProvider);
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final isMobile = w < _kMobileMax;
      final collapsed = _collapsedOverride ?? (w < _kDesktopMin);

      return Scaffold(
        key: _scaffoldKey,
        backgroundColor: AppColors.surfaceAlt,
        appBar: isMobile ? _mobileAppBar(mobileTab) : null,
        drawer: isMobile
            ? Drawer(
                width: (w * 0.82).clamp(260.0, 320.0),
                backgroundColor: Colors.white,
                shape: const RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.horizontal(right: Radius.circular(28)),
                ),
                child: CollegeAdminSidebar(
                  expanded: true,
                  inDrawer: true,
                  onNavigate: () => _scaffoldKey.currentState?.closeDrawer(),
                ),
              )
            : null,
        bottomNavigationBar: isMobile ? _bottomNav() : null,
        body: (isMobile && mobileTab > 0)
            ? _mobileTabBody(mobileTab)
            : DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.surfaceAlt, AppColors.surfaceAlt, AppColors.surfaceAlt],
            ),
          ),
          child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _errorView()
                : isMobile
                    ? _scrollArea(isMobile: true)
                    : Row(
                        children: [
                          SizedBox(
                            width: collapsed ? 76 : 260,
                            child: CollegeAdminSidebar(expanded: !collapsed),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                _wideTopBar(collapsed),
                                Expanded(child: _scrollArea(isMobile: false)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
          );
    });
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.danger.withOpacity(0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.cloud_off_rounded,
                  size: 40, color: AppColors.danger),
            ),
            const SizedBox(height: 14),
            Text(_error!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _load,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scrollArea({required bool isMobile}) {
    // Events & Careers render inside the admin panel (keep the side menu) and
    // manage their own scrolling, so bypass the outer scroll view for them.
    final selectedTitle =
        _menuItems.isEmpty ? '' : _menuItems[_selectedIndex]['title'] as String;
    final collegeId = _college?['id']?.toString();
    if (selectedTitle == 'Events') return EventsPage(collegeId: collegeId);
    if (selectedTitle == 'Careers') return CareersPage(collegeId: collegeId);
    if (selectedTitle == 'Campus Feed') return const FeedsPage(embedded: true);

    return LayoutBuilder(builder: (context, c) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => _load(silent: true),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: _pageBody(c.maxWidth, isMobile),
            ),
          ),
        ),
      );
    });
  }

  Widget _pageBody(double w, bool isMobile) {
    final pad = isMobile ? 16.0 : 24.0;
    if (_selectedIndex == 0) return _dashboardHome(w, isMobile, pad);
    return Padding(
      padding: EdgeInsets.all(pad),
      child: _buildContent(),
    );
  }

  Widget _buildContent() {
    switch (_selectedIndex) {
      case 0:
        return const SizedBox.shrink(); // Dashboard handled by _dashboardHome
      case 1:
        return _comingSoonTab('Staff Management',
            'Manage faculty and staff records, leave, payroll, attendance', Icons.person_rounded);
      case 2:
        return _comingSoonTab('Student Management',
            'Manage student admissions and records', Icons.school_rounded);
      case 3:
        return _comingSoonTab('Subjects & Timetable',
            'Manage subjects and class timetables', Icons.event_rounded);
      case 4:
        return _comingSoonTab('Attendance Management',
            'Track student and staff attendance', Icons.check_circle_rounded);
      case 5:
        return _comingSoonTab('Examination Management',
            'Manage exams and results', Icons.assignment_rounded);
      case 6:
        return _feesFinanceTab();
      case 7:
        return _comingSoonTab('GPS Bus Live Tracking',
            'Track college buses in real-time', Icons.directions_bus_rounded);
      case 8:
        return _comingSoonTab(
            'Notifications & Communication',
            'Send notices and messages to students and staff',
            Icons.notifications_rounded);
      case 9:
        return _comingSoonTab('Reports & Analytics',
            'View college performance reports', Icons.bar_chart_rounded);
      case 10:
        return const SizedBox.shrink();
      default:
        return const SizedBox.shrink();
    }
  }

  // ───────────────────────── APP BARS ─────────────────────────
  PreferredSizeWidget _mobileAppBar(int mobileTab) {
    const tabTitles = ['College Admin', 'Campus Feed', 'Careers', 'Events'];
    final title = mobileTab > 0
        ? tabTitles[mobileTab.clamp(0, tabTitles.length - 1)]
        : (_selectedIndex == 0
            ? 'College Admin'
            : _menuItems[_selectedIndex]['title'] as String);
    return AppBar(
        foregroundColor: AppColors.textOnPrimary,
      backgroundColor: AppColors.primary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      automaticallyImplyLeading: false,
      leadingWidth: 60,
      flexibleSpace: Container(
        decoration: BoxDecoration(gradient: CollegeColors.maroonGradient),
      ),
      leading: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 0, 8),
        child: InkWell(
          onTap: () => _scaffoldKey.currentState?.openDrawer(),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withOpacity(0.22)),
            ),
            child: const Icon(Icons.menu_rounded,
                color: Colors.white, size: 24),
          ),
        ),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2),
      ),
      actions: [
        _bellButton(Colors.white),
        Padding(
          padding: const EdgeInsets.only(right: 14, left: 6),
          child: InkWell(
            onTap: () {
              final cid = _college?['id']?.toString();
              if (cid != null && cid.isNotEmpty) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CollegeDetailPage(collegeId: cid),
                  ),
                );
              }
            },
            borderRadius: BorderRadius.circular(20),
            child: _avatar(Colors.white, AppColors.primary),
          ),
        ),
      ],
    );
  }

  Widget _wideTopBar(bool collapsed) {
    return Container(
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _surfaceLine)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0A0F172A), blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () => setState(() => _collapsedOverride = !collapsed),
            borderRadius: BorderRadius.circular(14),
            child: Tooltip(
              message: collapsed ? 'Expand menu' : 'Collapse menu',
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                    collapsed ? Icons.menu_rounded : Icons.menu_open_rounded,
                    color: AppColors.primary),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              _menuItems[_selectedIndex]['title'] as String,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                  letterSpacing: -0.2),
            ),
          ),
          _bellButton(AppColors.primary),
          const SizedBox(width: 8),
          InkWell(
            onTap: () {
              final cid = _college?['id']?.toString();
              if (cid != null && cid.isNotEmpty) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CollegeDetailPage(collegeId: cid),
                  ),
                );
              }
            },
            borderRadius: BorderRadius.circular(20),
            child: _avatar(AppColors.primary, Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _bellButton(Color color) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        InkWell(
          onTap: () async {
            await context.push('/notifications');
            _loadUnread();
          },
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withOpacity(0.18)),
            ),
            child: Icon(Icons.notifications_none_rounded,
                color: color, size: 24),
          ),
        ),
        if (_unread > 0)
          Positioned(
            right: -3,
            top: -3,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFE5383B),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text(_unread > 99 ? '99+' : '$_unread',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800)),
            ),
          ),
      ],
    );
  }

  Widget _avatar(Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_gold, _goldDeep],
        ),
      ),
      child: CircleAvatar(
        radius: 18,
        backgroundColor: bg,
        child: Icon(Icons.person_rounded, color: fg, size: 22),
      ),
    );
  }


  // ───────────────────────── BOTTOM NAV ─────────────────────────
  // College admin mobile bottom nav: Dashboard / Feed / Career / Events.
  // Alerts + Profile live in the top AppBar (bell + avatar).
  Widget _mobileTabBody(int tab) {
    final cid = _college?['id']?.toString();
    switch (tab) {
      case 1:
        return const FeedsPage(embedded: true);
      case 2:
        return CareersPage(collegeId: cid);
      case 3:
        return EventsPage(collegeId: cid);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _bottomNav() {
    final items = [
      {'label': 'Dashboard', 'icon': Icons.dashboard_rounded},
      {'label': 'Feed', 'icon': Icons.dynamic_feed_rounded},
      {'label': 'Career', 'icon': Icons.work_outline_rounded},
      {'label': 'Events', 'icon': Icons.event_available_rounded},
    ];

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: _surfaceLine),
          boxShadow: [
            BoxShadow(
                color: AppColors.primary.withOpacity(0.14),
                blurRadius: 24,
                offset: const Offset(0, 10)),
          ],
        ),
        child: Row(
          children: List.generate(items.length, (i) {
            final item = items[i];
            final active = ref.watch(collegeHomeTabProvider) == i;
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => ref
                    .read(collegeHomeTabProvider.notifier)
                    .state = i,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    gradient: active
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.primary,
                              Color.lerp(AppColors.primary, Colors.black, 0.3)!,
                            ],
                          )
                        : null,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: active
                        ? [
                            BoxShadow(
                                color: AppColors.primary.withOpacity(0.32),
                                blurRadius: 12,
                                offset: const Offset(0, 5)),
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(item['icon'] as IconData,
                          color: active ? Colors.white : AppColors.textMuted,
                          size: 23),
                      const SizedBox(height: 3),
                      Text(
                        item['label'] as String,
                        style: TextStyle(
                          color: active ? Colors.white : AppColors.textMuted,
                          fontSize: 11,
                          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // DASHBOARD HOME (matches reference image)
  // ═════════════════════════════════════════════════════════════
  Widget _dashboardHome(double w, bool isMobile, double pad) {
    final statCols = w >= 900 ? 4 : 2;
    final quickCols = w >= 900 ? 6 : 3;
    final twoColumn = w >= 1000;

    final quick = _quickAccessSection(quickCols);
    final analytics = _enrollmentChartSection();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        isMobile
            ? _welcomeBanner(full: true)
            : Padding(
                padding: EdgeInsets.fromLTRB(pad, pad, pad, 0),
                child: _welcomeBanner(full: false),
              ),
        SizedBox(height: isMobile ? 4 : 20),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: pad),
          child: _statGrid(statCols),
        ),
        const SizedBox(height: 24),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: pad),
          child: twoColumn
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: quick),
                    const SizedBox(width: 24),
                    Expanded(flex: 2, child: analytics),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [quick, const SizedBox(height: 24), analytics],
                ),
        ),
        SizedBox(height: pad + 8),
      ],
    );
  }

  // ── Welcome banner ──
  Widget _welcomeBanner({required bool full}) {
    final img =
        (_college?['bannerUrl'] ?? _college?['imageUrl'])?.toString() ?? '';
    final year = _ayCurrentName ?? _val('academicYear', '2026–2027');

    final content = Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: CollegeColors.maroonGradient),
          ),
        ),
        // Soft decorative circles
        Positioned(
          top: -60,
          right: -40,
          child: Container(
            width: 190,
            height: 190,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.06),
            ),
          ),
        ),
        Positioned(
          bottom: -70,
          left: -50,
          child: Container(
            width: 170,
            height: 170,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _gold.withOpacity(0.10),
            ),
          ),
        ),
        // Right side: college photo (if API gives one) else soft icon
        Positioned.fill(
          child: Align(
            alignment: Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.55,
              heightFactor: 1,
              child: img.isNotEmpty
                  ? ShaderMask(
                      shaderCallback: (r) => const LinearGradient(
                        colors: [Colors.transparent, Colors.black],
                        stops: [0, 0.6],
                      ).createShader(r),
                      blendMode: BlendMode.dstIn,
                      child: _bannerImage(img),
                    )
                  : Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 16),
                        child: Icon(Icons.account_balance_rounded,
                            size: 110, color: Colors.white.withOpacity(0.12)),
                      ),
                    ),
            ),
          ),
        ),
        Padding(
          padding: full
              ? const EdgeInsets.fromLTRB(16, 18, 16, 46)
              : const EdgeInsets.fromLTRB(22, 24, 22, 24),
          child: Row(
            children: [
              Container(
                width: 68,
                height: 68,
                padding: const EdgeInsets.all(3),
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
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.school_rounded,
                      color: AppColors.primary, size: 32),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Welcome, Admin!',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: full ? 22 : 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3)),
                    const SizedBox(height: 2),
                    Text(_name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.92),
                            fontSize: full ? 16 : 19,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: Colors.white.withOpacity(0.28)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.calendar_month_rounded,
                              color: _gold, size: 16),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text('Academic Year $year',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return full
        ? ClipPath(clipper: _BannerClipper(), child: content)
        : ClipRRect(borderRadius: BorderRadius.circular(24), child: content);
  }

  // ── Stat cards ──
  Widget _statGrid(int cols) {
    final stats = [
      _StatData(
        Icons.groups_rounded,
        _collegeStats?['studentCount']?.toString() ?? '0',
        'Students',
        const Color(0xFF1E88E5),
      ),
      _StatData(
        Icons.groups_2_rounded,
        _collegeStats?['staffCount']?.toString() ?? '0',
        'Teachers & Staff',
        const Color(0xFF2E9E5B),
      ),
      _StatData(
        Icons.check_rounded,
        _collegeStats?['todayPresentStudents']?.toString() ?? '0',
        'Present Today',
        const Color(0xFF7B3FA0),
      ),
      _StatData(
        Icons.account_balance_wallet_rounded,
        _formatMoney(_collegeStats?['feesCollected']),
        'Fees Collected',
        const Color(0xFFFB9A0B),
      ),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: stats.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        mainAxisExtent: 96,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemBuilder: (_, i) => _statCard(stats[i]),
    );
  }

  Widget _statCard(_StatData s) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _surfaceLine),
        boxShadow: [
          BoxShadow(
              color: s.color.withOpacity(0.12),
              blurRadius: 18,
              offset: const Offset(0, 8)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 38,
              child: CustomPaint(painter: _WavePainter(s.color)),
            ),
            Positioned(
              top: -26,
              right: -22,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: s.color.withOpacity(0.07),
                ),
              ),
            ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            s.color,
                            Color.lerp(s.color, Colors.black, 0.25)!,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                              color: s.color.withOpacity(0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 4)),
                        ],
                      ),
                      child: Icon(s.icon, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(s.value,
                                style: const TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                    color: _ink)),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(s.label,
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: _ink.withOpacity(0.62))),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Section header ──
  Widget _sectionHeader(String title, {VoidCallback? onSeeAll}) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 22,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_gold, _goldDeep],
            ),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(title,
              style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: _ink)),
        ),
        if (onSeeAll != null)
          TextButton(
            onPressed: onSeeAll,
            style: TextButton.styleFrom(
              backgroundColor: AppColors.primary.withOpacity(0.08),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(0, 34),
              shape: const StadiumBorder(),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('See All',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary)),
                const SizedBox(width: 4),
                Icon(Icons.arrow_forward_rounded,
                    size: 16, color: AppColors.primary),
              ],
            ),
          ),
      ],
    );
  }

  // ── Quick access ──
  Widget _quickAccessSection(int cols) {
    final cid = _college?['id']?.toString() ?? '';
    final items = [
      [Icons.person_rounded, 'Staff', '/staff'],
      [Icons.groups_rounded, 'Students', '/students'],
      [Icons.assignment_turned_in_rounded, 'Attendance', '/college/$cid/attendance'],
      [Icons.calendar_month_rounded, 'Timetable', '/college/$cid/timetable'],
      [Icons.description_rounded, 'Exams', '/college/$cid/exams'],
      [Icons.account_balance_wallet_rounded, 'Fees', '/college/$cid/fees'],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeader('Quick Access', onSeeAll: _openMenu),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisExtent: 112,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemBuilder: (_, i) {
            final it = items[i];
            return _quickAccessCard(
                it[0] as IconData, it[1] as String, it[2] as String?);
          },
        ),
      ],
    );
  }

  void _openMenu() {
    final w = MediaQuery.of(context).size.width;
    if (w < _kMobileMax) {
      _scaffoldKey.currentState?.openDrawer();
    } else {
      setState(() => _collapsedOverride = false);
    }
  }

  Widget _quickAccessCard(IconData icon, String label, String? route) {
    final enabled = route != null;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: enabled ? _surfaceLine : AppColors.textMuted.withOpacity(0.15)),
        boxShadow: enabled
            ? [
                BoxShadow(
                    color: AppColors.primary.withOpacity(0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 8)),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: route != null ? () => context.push(route) : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: enabled
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppColors.primary,
                            Color.lerp(AppColors.primary, Colors.black, 0.3)!,
                          ],
                        )
                      : null,
                  color: enabled ? null : AppColors.textMuted.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: enabled
                      ? [
                          BoxShadow(
                              color: AppColors.primary.withOpacity(0.28),
                              blurRadius: 10,
                              offset: const Offset(0, 4)),
                        ]
                      : null,
                ),
                child: Icon(icon,
                    color: enabled ? Colors.white : AppColors.textMuted,
                    size: 24),
              ),
              const SizedBox(height: 10),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: enabled ? _ink : AppColors.textMuted)),
            ],
          ),
        ),
      ),
    );
  }

  // ── Current Academic Year Analytics: Enrollment Pie Chart ──
  Widget _enrollmentChartSection() {
    final studentCount =
        (_collegeStats?['studentCount'] as num?)?.toInt() ?? 0;
    final staffCount = (_collegeStats?['staffCount'] as num?)?.toInt() ?? 0;
    final admissionCount =
        (_collegeStats?['admissionCount'] as num?)?.toInt() ?? 0;
    final total = studentCount + staffCount + admissionCount;

    return _card(
      title: 'Current Academic Year Analytics',
      icon: Icons.pie_chart_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader('Current Academic Year Analytics', onSeeAll: null),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              final pieSize = (c.maxWidth - 96).clamp(200.0, 320.0);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      width: double.infinity,
                      height: pieSize,
                      child: _enrollmentPie(
                        studentCount: studentCount,
                        staffCount: staffCount,
                        admissionCount: admissionCount,
                        size: pieSize,
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _enrollmentLegend(
                          label: 'Student Enrollment',
                          value: studentCount.toString(),
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: 16),
                        _enrollmentLegend(
                          label: 'Total Staff',
                          value: staffCount.toString(),
                          color: const Color(0xFF2E9E5B),
                        ),
                        const SizedBox(height: 16),
                        _enrollmentLegend(
                          label: 'Admissions',
                          value: admissionCount.toString(),
                          color: const Color(0xFFF59E0B),
                        ),
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceAlt,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline,
                                  size: 14, color: AppColors.textMuted),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Total: $total',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF6B7280),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _enrollmentPie({
    required int studentCount,
    required int staffCount,
    required int admissionCount,
    required double size,
  }) {
    final total = studentCount + staffCount + admissionCount;
    if (total == 0) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.pie_chart_outline,
                size: 48, color: AppColors.textMuted),
            const SizedBox(height: 8),
            Text('No data', style: TextStyle(color: AppColors.textMuted)),
          ],
        ),
      );
    }
    final studentSweep = (studentCount / total * 360).clamp(0.0, 360.0);
    final staffSweep = (staffCount / total * 360).clamp(0.0, 360.0);
    return Center(
      child: CustomPaint(
        size: Size(size, size),
        painter: _EnrollmentPiePainter(
          studentSweep: studentSweep,
          staffSweep: staffSweep,
          studentColor: AppColors.primary,
          staffColor: const Color(0xFF2E9E5B),
          admissionColor: const Color(0xFFF59E0B),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                total.toString(),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Total',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6B7280),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _enrollmentLegend({
    required String label,
    required String value,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1F2937),
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6B7280),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ═════════════════════════════════════════════════════════════
  // OTHER MENU PAGES (all responsive, no nested scroll views)
  // ═════════════════════════════════════════════════════════════
  Widget _pageShell(String title, String subtitle, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title,
            style: const TextStyle(
                fontSize: 20, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 4),
        Text(subtitle,
            style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
        const SizedBox(height: 20),
        ...children,
      ],
    );
  }

  Widget _comingSoonTab(String title, String subtitle, IconData icon) {
    return _pageShell(title, subtitle, [
      Container(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _surfaceLine),
          boxShadow: const [
            BoxShadow(
                color: Color(0x0D0F172A),
                blurRadius: 14,
                offset: Offset(0, 6)),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, size: 48, color: AppColors.primary.withOpacity(0.4)),
            const SizedBox(height: 12),
            Text('$title coming soon',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: AppColors.textMuted, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    ]);
  }

  Widget _profileSettingsTab() {
    return _pageShell('Profile & Settings',
        'Manage your college profile and settings', [
      _card(
        title: 'College Information',
        icon: Icons.account_balance,
        child: Column(
          children: [
            _infoRow('Name', _name),
            _infoRow('Code', _code),
            _infoRow('Type', _val('type', '-')),
            _infoRow('Affiliated University', _val('affiliatedUniversity', '-')),
            _infoRow('Accreditation', _val('accreditation', '-')),
            _infoRow('City', _val('city', '-')),
            _infoRow('State', _val('state', '-')),
            _infoRow('Email', _val('email', '-')),
            _infoRow('Phone', _val('phone', '-')),
            _infoRow('Chairman', _val('chairmanName', '-')),
            _infoRow('Principal', _val('principalName', '-')),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _card(
        title: 'Subscription',
        icon: Icons.workspace_premium,
        child: Column(
          children: [
            _infoRow('Plan', _val('subscriptionPlan', '-')),
            _infoRow('Status', _status),
            _infoRow('Academic Year', _val('academicYear', '-')),
            _infoRow('Subscription End', _val('subscriptionEnd', '-')),
          ],
        ),
      ),
    ]);
  }

  Widget _academicYearTab() {
    return _pageShell(
        'Academic Year Management', 'Manage academic sessions and terms', [
      const SizedBox(height: 8),
      // ── Add Year Card ──
      _card(
        title: 'Add New Academic Year',
        icon: Icons.add_circle,
        child: _ayLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  _infoRow('Current Year', _ayCurrentName ?? '-'),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _showAddYearDialog,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add Academic Year'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
      ),
      const SizedBox(height: 20),
      // ── Academic Years List ──
      _card(
        title: 'Academic Years',
        icon: Icons.list,
        child: _ayLoading
            ? const Center(child: CircularProgressIndicator())
            : _academicYears.isEmpty
                ? Column(
                    children: [
                      const SizedBox(height: 20),
                      Text('No academic years configured',
                          style: TextStyle(color: AppColors.textMuted)),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _showAddYearDialog,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add Academic Year'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: BorderSide(color: AppColors.primary),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: _academicYears.map((y) => _yearCard(y)).toList(),
                  ),
        ),
    ]);
  }

  String? get _ayCurrentName {
    final current = _academicYears.firstWhere(
      (y) => y['isCurrent'] == true,
      orElse: () => <String, dynamic>{},
    );
    return current.isEmpty ? null : current['name']?.toString();
  }

  Widget _yearCard(Map<String, dynamic> y) {
    final isCurrent = y['isCurrent'] == true;
    final name = y['name']?.toString() ?? '-';
    final start = y['startDate']?.toString() ?? '-';
    final end = y['endDate']?.toString() ?? '-';
    final status = y['status']?.toString() ?? 'ACTIVE';
    final yearId = y['id']?.toString() ?? '';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isCurrent ? AppColors.primary.withOpacity(0.05) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCurrent ? AppColors.primary : AppColors.border,
          width: isCurrent ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(name,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary)),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isCurrent
                                  ? AppColors.primary.withOpacity(0.1)
                                  : AppColors.surfaceAlt,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isCurrent
                                    ? AppColors.primary
                                    : AppColors.border,
                              ),
                            ),
                            child: Text(
                              isCurrent ? 'CURRENT' : status,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: isCurrent
                                    ? AppColors.primary
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.event, size: 14,
                              color: AppColors.textMuted),
                          const SizedBox(width: 6),
                          Text('$start → $end',
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted)),
                        ],
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    _iconButton(
                      icon: Icons.edit,
                      color: AppColors.primary,
                      onTap: () => _showEditYearDialog(y),
                    ),
                    const SizedBox(width: 6),
                    _iconButton(
                      icon: isCurrent
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: isCurrent ? AppColors.primary : Colors.grey,
                      onTap: isCurrent ? () {} : () => _setCurrentYear(yearId),
                    ),
                    const SizedBox(width: 6),
                    _iconButton(
                      icon: Icons.delete,
                      color: AppColors.danger,
                      onTap: () => _deleteYear(yearId),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _iconButton({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
      ),
    );
  }

  void _showAddYearDialog() {
    final nameCtrl = TextEditingController();
    final startCtrl = TextEditingController();
    final endCtrl = TextEditingController();
    String status = 'ACTIVE';
    bool isCurrent = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Add Academic Year'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Year Name (e.g. 2027-2028)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: startCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Start Date (YYYY-MM-DD)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: endCtrl,
                  decoration: const InputDecoration(
                    labelText: 'End Date (YYYY-MM-DD)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: status,
                  items: const [
                    DropdownMenuItem(
                        value: 'ACTIVE', child: Text('Active')),
                    DropdownMenuItem(
                        value: 'UPCOMING', child: Text('Upcoming')),
                    DropdownMenuItem(
                        value: 'ENDED', child: Text('Ended')),
                  ],
                  onChanged: (v) => setSt(() => status = v!),
                  decoration: const InputDecoration(
                    labelText: 'Status',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  value: isCurrent,
                  title: const Text('Set as Current Year'),
                  onChanged: (v) => setSt(() => isCurrent = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.isEmpty ||
                    startCtrl.text.isEmpty ||
                    endCtrl.text.isEmpty) return;
                Navigator.pop(ctx);
                setState(() => _ayLoading = true);
                try {
                  await CollegeApi.instance.createAcademicYear(
                    _college?['id']?.toString() ?? '',
                    name: nameCtrl.text.trim(),
                    startDate: startCtrl.text.trim(),
                    endDate: endCtrl.text.trim(),
                    isCurrent: isCurrent,
                    status: status,
                  );
                  _loadAcademicYears();
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(
                        content: Text('Failed: $e'),
                        backgroundColor: AppColors.danger),
                  );
                } finally {
                  if (mounted) setState(() => _ayLoading = false);
                }
              },
              child: const Text('Add Year'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditYearDialog(Map<String, dynamic> y) {
    final nameCtrl = TextEditingController(text: y['name']?.toString() ?? '');
    final startCtrl =
        TextEditingController(text: y['startDate']?.toString() ?? '');
    final endCtrl =
        TextEditingController(text: y['endDate']?.toString() ?? '');
    String status = y['status']?.toString() ?? 'ACTIVE';
    bool isCurrent = y['isCurrent'] == true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Edit Academic Year'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Year Name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: startCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Start Date (YYYY-MM-DD)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: endCtrl,
                  decoration: const InputDecoration(
                    labelText: 'End Date (YYYY-MM-DD)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: status,
                  items: const [
                    DropdownMenuItem(
                        value: 'ACTIVE', child: Text('Active')),
                    DropdownMenuItem(
                        value: 'UPCOMING', child: Text('Upcoming')),
                    DropdownMenuItem(
                        value: 'ENDED', child: Text('Ended')),
                  ],
                  onChanged: (v) => setSt(() => status = v!),
                  decoration: const InputDecoration(
                    labelText: 'Status',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  value: isCurrent,
                  title: const Text('Set as Current Year'),
                  onChanged: (v) => setSt(() => isCurrent = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.isEmpty ||
                    startCtrl.text.isEmpty ||
                    endCtrl.text.isEmpty) return;
                Navigator.pop(ctx);
                setState(() => _ayLoading = true);
                try {
                  await CollegeApi.instance.updateAcademicYear(
                    _college?['id']?.toString() ?? '',
                    y['id']?.toString() ?? '',
                    name: nameCtrl.text.trim(),
                    startDate: startCtrl.text.trim(),
                    endDate: endCtrl.text.trim(),
                    isCurrent: isCurrent,
                    status: status,
                  );
                  _loadAcademicYears();
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(
                        content: Text('Failed: $e'),
                        backgroundColor: AppColors.danger),
                  );
                } finally {
                  if (mounted) setState(() => _ayLoading = false);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setCurrentYear(String yearId) async {
    setState(() => _ayLoading = true);
    try {
      await CollegeApi.instance.updateAcademicYear(
        _college?['id']?.toString() ?? '',
        yearId,
        isCurrent: true,
      );
      _loadAcademicYears();
      _loadCollegeStats();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Failed: $e'),
            backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) setState(() => _ayLoading = false);
    }
  }

  Future<void> _deleteYear(String yearId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Academic Year'),
        content: const Text(
            'Are you sure you want to delete this academic year?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _ayLoading = true);
    try {
      await CollegeApi.instance.deleteAcademicYear(
        _college?['id']?.toString() ?? '',
        yearId,
      );
      _loadAcademicYears();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Failed: $e'),
            backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) setState(() => _ayLoading = false);
    }
  }

  Widget _coursesDepartmentsTab() {
    final depts = (_college?['departments'] as List?) ?? [];
    final courses = (_college?['courses'] as List?) ?? [];
    return _pageShell(
        'Courses & Departments', 'Manage college departments and courses', [
      LayoutBuilder(builder: (context, c) {
        final id = _college?['id'];
        final deptCard = _card(
          title: 'Departments',
          icon: Icons.business_center,
          child: Column(children: [
            ...depts.map((d) => _chipRow(d.toString())),
            if (depts.isEmpty)
              Text('No departments configured',
                  style: TextStyle(color: AppColors.textMuted)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: id != null
                    ? () => context.push(
                        '/college/$id/departments/bulk-upload')
                    : null,
                icon: const Icon(Icons.file_upload_rounded, size: 16),
                label: const Text('Bulk Upload Departments'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: BorderSide(color: AppColors.primary),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
          ]),
        );
        final courseCard = _card(
          title: 'Courses',
          icon: Icons.book,
          child: Column(children: [
            ...courses.map((d) => _chipRow(d.toString())),
            if (courses.isEmpty)
              Text('No courses configured',
                  style: TextStyle(color: AppColors.textMuted)),
          ]),
        );
        if (c.maxWidth >= 700) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: deptCard),
              const SizedBox(width: 16),
              Expanded(child: courseCard),
            ],
          );
        }
        return Column(children: [deptCard, const SizedBox(height: 16), courseCard]);
      }),
    ]);
  }

  Widget _teachersStaffStudentsTab() {
    final id = _college?['id'];
    return _pageShell(
        'Teachers & Staff, Students', 'Manage faculty and student records', [
      Row(
        children: [
          Expanded(
              child: _actionCard(Icons.person, 'Add Teacher/Staff',
                  () => context.push('/admin/colleges/$id/admins'))),
          const SizedBox(width: 12),
          Expanded(
              child: _actionCard(Icons.person_outline, 'Add Student',
                  () => context.push('/admin/colleges/$id/admins'))),
        ],
      ),
      const SizedBox(height: 20),
      _sectionHeader('Admins & Staff'),
      const SizedBox(height: 12),
      _adminsList(),
    ]);
  }

  Widget _feesFinanceTab() {
    return _pageShell(
        'Fees & Finance', 'Manage college fees and payments', [_paymentsList()]);
  }

  // ═════════════════════════════════════════════════════════════
  // SHARED WIDGETS
  // ═════════════════════════════════════════════════════════════
  Widget _card(
      {required String title, required IconData icon, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _surfaceLine),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0D0F172A), blurRadius: 14, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 18),
              const SizedBox(width: 8),
              Text(title,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary)),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label,
                style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _chipRow(String text) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(text,
          style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary)),
    );
  }

  Widget _actionCard(IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Icon(icon, size: 24, color: AppColors.primary),
              const SizedBox(height: 8),
              Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _adminsList() {
    if (_admins.isEmpty) return const Center(child: Text('No admins found'));
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _admins.length,
      itemBuilder: (_, i) {
        final a = _admins[i];
        final nm = a['name']?.toString() ?? '';
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border)),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.surfaceAlt,
                child: Text(nm.isEmpty ? 'U' : nm.substring(0, 1).toUpperCase(),
                    style: TextStyle(
                        color: AppColors.primary, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(nm,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800)),
                    Text(a['email']?.toString() ?? '',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textMuted)),
                  ],
                ),
              ),
              Text(a['role']?.toString().replaceAll('_', ' ') ?? '',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary)),
            ],
          ),
        );
      },
    );
  }

  Widget _paymentsList() {
    final payments = (_college?['payments'] as List?) ?? [];
    if (payments.isEmpty) return const Center(child: Text('No payments'));
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: payments.length,
      itemBuilder: (_, i) {
        final p = payments[i];
        final paid = p['status'] == 'PAID';
        final amount = (p['amount'] as num?)?.toInt() ?? 0;
        final c = paid ? AppColors.success : AppColors.warning;
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border)),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: c.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8)),
                child: Icon(Icons.receipt_long, size: 18, color: c),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p['planName']?.toString() ?? '',
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800)),
                    Text(p['razorpayOrderId']?.toString() ?? '',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 10,
                            fontFamily: 'monospace',
                            color: AppColors.textMuted)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('₹${(amount / 100).toStringAsFixed(0)}',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w800)),
                  Text(paid ? 'PAID' : p['status']?.toString() ?? '',
                      style: TextStyle(
                          fontSize: 10, fontWeight: FontWeight.w700, color: c)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

// ═════════════════════════════════════════════════════════════
// HELPERS
// ═════════════════════════════════════════════════════════════
class _StatData {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  const _StatData(this.icon, this.value, this.label, this.color);
}

/// Curved bottom edge for the welcome banner
class _BannerClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) {
    return Path()
      ..lineTo(0, s.height - 30)
      ..quadraticBezierTo(
          s.width * 0.25, s.height + 8, s.width * 0.6, s.height - 14)
      ..quadraticBezierTo(
          s.width * 0.85, s.height - 28, s.width, s.height - 10)
      ..lineTo(s.width, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Soft wave at the bottom of each stat card
class _WavePainter extends CustomPainter {
  final Color color;
  const _WavePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, h * 0.85)
      ..cubicTo(w * 0.2, h * 0.4, w * 0.35, h * 1.0, w * 0.55, h * 0.7)
      ..cubicTo(w * 0.75, h * 0.4, w * 0.88, h * 0.55, w, h * 0.1)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(path, Paint()..color = color.withOpacity(0.14));
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) => old.color != color;
}

class _EnrollmentPiePainter extends CustomPainter {
  final double studentSweep;
  final double staffSweep;
  final Color studentColor;
  final Color staffColor;
  final Color admissionColor;

  _EnrollmentPiePainter({
    required this.studentSweep,
    required this.staffSweep,
    required this.studentColor,
    required this.staffColor,
    required this.admissionColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 4;
    final studentRect = Rect.fromCircle(center: center, radius: radius);
    const degToRad = 3.141592653589793 / 180;

    // Student slice (primary color)
    final studentPaint = Paint()
      ..color = studentColor
      ..style = PaintingStyle.fill;
    canvas.drawArc(studentRect, -90 * degToRad,
        studentSweep * degToRad, true, studentPaint);

    // Staff slice (green color)
    final staffPaint = Paint()
      ..color = staffColor
      ..style = PaintingStyle.fill;
    canvas.drawArc(studentRect,
        (studentSweep - 90) * degToRad, staffSweep * degToRad, true, staffPaint);

    // Admission slice (amber color) — remaining sweep
    final admissionSweep = 360.0 - studentSweep - staffSweep;
    final admissionPaint = Paint()
      ..color = admissionColor
      ..style = PaintingStyle.fill;
    canvas.drawArc(studentRect,
        (studentSweep + staffSweep - 90) * degToRad,
        admissionSweep * degToRad, true, admissionPaint);

    // Center white circle for donut effect
    final centerPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius * 0.55, centerPaint);
  }

  @override
  bool shouldRepaint(covariant _EnrollmentPiePainter old) =>
      old.studentSweep != studentSweep ||
      old.staffSweep != staffSweep ||
      old.studentColor != studentColor ||
      old.staffColor != staffColor ||
      old.admissionColor != admissionColor;
}
