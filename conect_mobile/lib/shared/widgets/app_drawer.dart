import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/navigation/school_back_navigation.dart';
import '../../core/theme/theme_tokens.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/institution/providers/school_admin_provider.dart';
import '../../features/parent/presentation/providers/parent_dashboard_provider.dart';

final GlobalKey<ScaffoldState> shellScaffoldKey = GlobalKey<ScaffoldState>();

class AppDrawer extends ConsumerStatefulWidget {
  const AppDrawer({super.key});

  @override
  ConsumerState<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends ConsumerState<AppDrawer>
    with WidgetsBindingObserver {
  bool _isLoggingOut = false;
  bool _refreshingSchoolModules = false;
  final TextEditingController _searchController = TextEditingController();
  String _drawerSearchQuery = '';
  int _visibleSearchMatches = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchController.addListener(_handleSearchChanged);
  }

  void _handleSearchChanged() {
    setState(() => _drawerSearchQuery = _searchController.text.trim());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController
      ..removeListener(_handleSearchChanged)
      ..dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshSchoolModules());
    }
  }

  Future<void> _refreshSchoolModules() async {
    if (_refreshingSchoolModules) return;
    final user = ref.read(authProvider).user;
    if (user == null ||
        user.role.toUpperCase() == 'SUPER_ADMIN' ||
        user.role.toUpperCase().startsWith('COLLEGE_')) {
      return;
    }

    _refreshingSchoolModules = true;
    try {
      await ref.read(authProvider.notifier).refreshUser();
    } finally {
      _refreshingSchoolModules = false;
    }
  }

  String _currentPath(BuildContext context) {
    try {
      return GoRouterState.of(context).uri.path;
    } catch (_) {
      return '';
    }
  }

  bool _isSelected(String currentPath, String route) {
    return currentPath == route ||
        (route != '/' && currentPath.startsWith('$route/'));
  }

  bool _isModuleEnabled(String? moduleKey) {
    if (moduleKey == null) return true;
    final user = ref.read(authProvider).user;
    if (user == null || user.role.toUpperCase() == 'SUPER_ADMIN') return true;
    if (user.role.toUpperCase().startsWith('COLLEGE_')) return true;

    final key = moduleKey.toLowerCase();
    final disabled = user.disabledModules
        .map((module) => module.toLowerCase())
        .contains(key);
    if (disabled) return false;

    final enabled =
        user.modules.map((module) => module.toLowerCase()).contains(key);
    if (enabled || user.modules.contains('*')) return true;

    // Keep the existing drawer intact for institutions that have not yet
    // received a module configuration. Explicitly disabled modules remain
    // hidden above; configured plans continue to show only assigned modules.
    return user.modules.isEmpty;
  }

  void _navigate(BuildContext context, String route) {
    final currentPath = _currentPath(context);
    final router = GoRouter.of(context);
    final role = ref.read(authProvider).user?.role;
    SchoolNavigationHistory.recordTransition(
      role: role,
      from: currentPath,
      to: route,
    );
    Navigator.of(context).pop();
    if (currentPath == route) return;

    // Drawer destinations are tracked by SchoolNavigationHistory above.
    // Replace the active location instead of stacking duplicate pages across
    // StatefulShellRoute branches; device Back uses that School-only history.
    router.go(route);
  }

  Future<void> _signOut() async {
    if (_isLoggingOut) return;

    setState(() => _isLoggingOut = true);
    SchoolNavigationHistory.clear();
    HapticFeedback.mediumImpact();

    if (mounted) {
      Navigator.of(context).pop();
    }

    try {
      await ref.read(authProvider.notifier).logout();

      if (!mounted) return;

      context.go('/login');
    } catch (_) {
      if (!mounted) return;

      setState(() => _isLoggingOut = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to sign out. Please try again.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final t = ref.watch(themeTokensProvider);

    if (user == null) {
      return const SizedBox.shrink();
    }

    final role = user.role;

    final isSuperAdmin = role == 'SUPER_ADMIN';
    final isRegularAdmin = role == 'ADMIN' || role == 'COLLEGE_ADMIN';
    final isPublic = role == 'PUBLIC';
    final isTeacher = role == 'TEACHER';
    final isStaff = role == 'STAFF';
    final isStudent = role == 'STUDENT' || role == 'COLLEGE_STUDENT';
    final isParent = role == 'PARENT';

    final modules = user.modules;
    final currentPath = _currentPath(context);

    bool hasModule(String key) {
      if (isSuperAdmin) return true;
      final normalizedKey = key.toLowerCase();
      final disabled = user.disabledModules
          .map((module) => module.toLowerCase())
          .contains(normalizedKey);
      if (disabled) return false;
      return modules.map((module) => module.toLowerCase()).contains(
                normalizedKey,
              ) ||
          modules.contains('*');
    }

    bool hasFeedOrCareersModule(String key) {
      if (isSuperAdmin) return true;
      if (hasModule(key)) return true;
      final explicitlyDisabled = user.disabledModules
          .map((module) => module.toLowerCase())
          .contains(key.toLowerCase());
      // These two social modules predate institution module provisioning, so
      // existing institutions keep them enabled until an admin disables one.
      return !explicitlyDisabled;
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    _visibleSearchMatches = 0;

    final drawerWidth = screenWidth >= 1200
        ? 340.0
        : screenWidth >= 600
            ? 320.0
            : screenWidth * 0.86;

    return Drawer(
      width: drawerWidth.clamp(280.0, 360.0),
      backgroundColor: t.surface,
      elevation: 8,
      shadowColor: Colors.black.withOpacity(0.12),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                key: role == 'ADMIN'
                    ? const PageStorageKey<String>('school-admin-drawer-scroll')
                    : null,
                padding: EdgeInsets.zero,
                physics: role == 'ADMIN'
                    ? const ClampingScrollPhysics()
                    : const BouncingScrollPhysics(),
                children: [
                  _buildHeader(
                    ref: ref,
                    user: user,
                    t: t,
                  ),

                  _buildDrawerSearch(t),

                  if (isParent) const _ParentChildrenSwitcher(),

                  const SizedBox(height: 10),

// ABOUT SCHOOL — ADMIN, TEACHER AND STUDENT
                  if (role == 'ADMIN' || role == 'TEACHER' || role == 'STUDENT')
                    _buildItem(
                      t,
                      Icons.account_balance_rounded,
                      'About School',
                      () => _navigate(context, '/about-school'),
                      route: '/about-school',
                      currentPath: currentPath,
                    ),

// COMMON PROFILE
                  _buildItem(
                    t,
                    Icons.person_rounded,
                    'My Profile',
                    () => _navigate(context, '/profile'),
                    route: '/profile',
                    currentPath: currentPath,
                  ),

                  _buildItem(
                    t,
                    Icons.bookmark_rounded,
                    'Saved Posts',
                    () => _navigate(
                      context,
                      isSuperAdmin ? '/admin/super/saved-posts' : '/saved',
                    ),
                    route: isSuperAdmin ? '/admin/super/saved-posts' : '/saved',
                    currentPath: currentPath,
                  ),

                  _buildItem(
                    t,
                    Icons.work_outline_rounded,
                    'Saved Jobs',
                    () => _navigate(context, '/careers/saved'),
                    route: '/careers/saved',
                    currentPath: currentPath,
                  ),
                  if (!isRegularAdmin) ...[
                    // SOCIAL COMMUNICATION
                    _sectionLabel(t, 'SOCIAL COMMUNICATION'),
                    _buildItem(
                      t,
                      Icons.forum_rounded,
                      'Social Chat',
                      () => _navigate(context, '/social-chat'),
                      route: '/social-chat',
                      currentPath: currentPath,
                      moduleKey: 'chat',
                    ),
                  ],

                  // GENERAL MODULES
                  if (!isSuperAdmin) ...[
                    _sectionLabel(t, 'MAIN MENU'),
                    if (hasFeedOrCareersModule('feed'))
                      _buildItem(
                        t,
                        Icons.dynamic_feed_rounded,
                        'Campus Feed',
                        () => _navigate(context, '/feeds'),
                        route: '/feeds',
                        currentPath: currentPath,
                      ),
                    if (hasFeedOrCareersModule('careers'))
                      _buildItem(
                        t,
                        Icons.work_rounded,
                        'Careers',
                        () => _navigate(context, '/careers'),
                        route: '/careers',
                        currentPath: currentPath,
                      ),
                    if (hasModule('events'))
                      _buildItem(
                        t,
                        Icons.event_rounded,
                        'Events',
                        () => _navigate(context, '/events'),
                        route: '/events',
                        currentPath: currentPath,
                      ),
                    if (hasModule('games'))
                      _buildItem(
                        t,
                        Icons.sports_esports_rounded,
                        'Games',
                        () => _navigate(context, '/games'),
                        route: '/games',
                        currentPath: currentPath,
                      ),
                    if (!isPublic && !isParent && !isRegularAdmin) ...[
                      _sectionLabel(t, 'CAMPUS'),
                      if (hasModule('campus'))
                        _buildItem(
                          t,
                          Icons.school_rounded,
                          'My Campus',
                          () => _navigate(context, '/campus'),
                          route: '/campus',
                          currentPath: currentPath,
                        ),
                      if (hasModule('chat'))
                        _buildItem(
                          t,
                          Icons.chat_bubble_rounded,
                          'Messages',
                          () => _navigate(
                            context,
                            '/chat',
                          ),
                          route: '/chat',
                          currentPath: currentPath,
                          moduleKey: 'chat',
                        ),
                    ],
                  ],

                  // ==================================================
                  // ADMIN MENU
                  // ==================================================

                  if (isRegularAdmin) ...[
                    _sectionLabel(t, 'ADMINISTRATION'),
                    if (role == 'ADMIN')
                      _buildItem(
                        t,
                        Icons.checklist_rounded,
                        'Task Management',
                        () => _navigate(context, '/tasks?role=ADMIN'),
                        route: '/tasks',
                        currentPath: currentPath,
                        moduleKey: 'task_management',
                      ),
                    if (role == 'ADMIN')
                      _buildItem(
                          t,
                          Icons.emoji_events_outlined,
                          'Credits & Achievements',
                          () => _navigate(context, '/credits?role=ADMIN'),
                          route: '/credits',
                          currentPath: currentPath),
                    if (role == 'ADMIN')
                      _buildItem(
                        t,
                        Icons.forum_outlined,
                        'Feedback',
                        () => _navigate(context, '/feedback?role=ADMIN'),
                        route: '/feedback',
                        currentPath: currentPath,
                      ),
                    if (role == 'ADMIN')
                      _buildItem(t, Icons.hotel_outlined, 'Hostel Management',
                          () => _navigate(context, '/hostel?role=ADMIN'),
                          route: '/hostel', currentPath: currentPath),
                    if (role == 'ADMIN')
                      _buildItem(
                          t,
                          Icons.event_busy_outlined,
                          'Leave Management',
                          () => _navigate(context, '/leaves?role=ADMIN'),
                          route: '/leaves',
                          currentPath: currentPath,
                          moduleKey: 'leave_management'),
                    if (role == 'ADMIN')
                      _buildItem(
                        t,
                        Icons.video_camera_front_rounded,
                        'Virtual Classroom',
                        () => _navigate(context, '/virtual-classroom'),
                        route: '/virtual-classroom',
                        currentPath: currentPath,
                      ),
                    if (role == 'ADMIN')
                      _buildItem(t, Icons.photo_library_outlined, 'Gallery',
                          () => _navigate(context, '/gallery?role=ADMIN'),
                          route: '/gallery',
                          currentPath: currentPath,
                          moduleKey: 'gallery'),
                    if (role == 'ADMIN')
                      _buildItem(t, Icons.find_in_page_outlined, 'Lost & Found',
                          () => _navigate(context, '/lost-found?role=ADMIN'),
                          route: '/lost-found',
                          currentPath: currentPath,
                          moduleKey: 'lost_found'),
                    if (role == 'ADMIN')
                      _buildItem(
                          t,
                          Icons.dynamic_form_outlined,
                          'Digital Forms',
                          () => _navigate(context, '/digital-forms?role=ADMIN'),
                          route: '/digital-forms',
                          currentPath: currentPath,
                          moduleKey: 'form_builder'),
                    if (role == 'ADMIN')
                      _buildItem(
                          t,
                          Icons.badge_outlined,
                          'Visitor Passes',
                          () =>
                              _navigate(context, '/visitor-passes?role=ADMIN'),
                          route: '/visitor-passes',
                          currentPath: currentPath),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Admission Management',
                      icon: Icons.how_to_reg_rounded,
                      children: [
                        _entry(
                          Icons.dashboard_rounded,
                          'Admission Dashboard',
                          '/admin/admissions',
                          moduleKey: 'admission_crm',
                        ),
                        _entry(
                          Icons.person_add_alt_1_rounded,
                          'New Admission Form',
                          '/admin/admissions/form',
                          moduleKey: 'admission_crm',
                        ),
                      ],
                    ),
                    _buildItem(
                      t,
                      Icons.space_dashboard_rounded,
                      'Overview',
                      () => _navigate(context, '/admin/home'),
                      route: '/admin/home',
                      currentPath: currentPath,
                    ),
                    _buildItem(
                      t,
                      Icons.storefront_rounded,
                      'School Store',
                      () => _navigate(context, '/admin/store'),
                      route: '/admin/store',
                      currentPath: currentPath,
                      moduleKey: 'school_store',
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Career Review',
                      icon: Icons.work_history_rounded,
                      children: [
                        _entry(
                          Icons.assignment_ind_outlined,
                          'Job Applications',
                          '/admin/career-applications',
                        ),
                        _entry(
                          Icons.bookmarks_outlined,
                          'Saved by Users',
                          '/admin/career-saved',
                        ),
                      ],
                    ),
                    _buildItem(
                      t,
                      Icons.gavel_rounded,
                      'Discipline Reports',
                      () => _navigate(context, '/admin/discipline'),
                      route: '/admin/discipline',
                      currentPath: currentPath,
                      moduleKey: 'discipline',
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Academic Management',
                      icon: Icons.school_rounded,
                      children: [
                        if (role == 'ADMIN')
                          _entry(
                            Icons.auto_stories_rounded,
                            'Lesson Plan Management',
                            '/admin/lesson-plans',
                          ),
                        if (role == 'ADMIN')
                          _entry(Icons.quiz_outlined,
                              'Previous Year Question Bank', '/admin/learning'),
                        _entry(
                          Icons.class_rounded,
                          'Classes & Sections',
                          '/admin/classes',
                        ),
                        _entry(
                          Icons.groups_rounded,
                          'Students',
                          '/admin/students',
                        ),
                        _entry(
                          Icons.menu_book_rounded,
                          'Subject Management',
                          '/admin/subjects',
                        ),
                        _entry(
                          Icons.assignment_rounded,
                          'Examinations',
                          '/admin/exams',
                          moduleKey: 'exam_results',
                        ),
                        _entry(
                          Icons.fact_check_rounded,
                          'Class Exam Review',
                          '/admin/exam-review',
                          moduleKey: 'exam_results',
                        ),
                        _entry(
                          Icons.calendar_month_rounded,
                          'Timetable Management',
                          '/admin/timetable',
                          moduleKey: 'timetable',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Attendance Management',
                      icon: Icons.fact_check_rounded,
                      children: [
                        _entry(
                          Icons.dashboard_rounded,
                          'Attendance Overview',
                          '/admin/attendance',
                          moduleKey: 'attendance',
                        ),
                        _entry(
                          Icons.today_rounded,
                          'Daily Attendance',
                          '/admin/attendance/daily',
                          moduleKey: 'attendance',
                        ),
                        _entry(
                          Icons.calendar_month_rounded,
                          'Monthly Attendance',
                          '/admin/attendance/monthly',
                          moduleKey: 'attendance',
                        ),
                        _entry(
                          Icons.edit_calendar_rounded,
                          'Attendance Corrections',
                          '/admin/attendance/corrections',
                          moduleKey: 'attendance',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Finance Management',
                      icon: Icons.account_balance_wallet_rounded,
                      children: [
                        _entry(
                          Icons.receipt_long_rounded,
                          'Fees Overview',
                          '/admin/fees',
                          moduleKey: 'fees',
                        ),
                        _entry(
                          Icons.add_card_rounded,
                          'Assign Fees',
                          '/admin/fees/assign',
                          moduleKey: 'fees',
                        ),
                        _entry(
                          Icons.payments_rounded,
                          'Fee Collection',
                          '/admin/fees/list',
                          moduleKey: 'fees',
                        ),
                        _entry(
                          Icons.fact_check_outlined,
                          'Payment Verification',
                          '/admin/fees/verification',
                          moduleKey: 'online_payment',
                        ),
                        _entry(
                          Icons.bar_chart_rounded,
                          'Fee Analytics',
                          '/admin/fees/analytics',
                          moduleKey: 'fees',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Staff Management',
                      icon: Icons.badge_rounded,
                      expandByDefault: true,
                      children: [
                        _entry(
                          Icons.person_rounded,
                          'Teachers',
                          '/admin/teachers',
                          moduleKey: 'employee_manager',
                        ),
                        _entry(
                          Icons.trending_up_rounded,
                          'Teacher Performance',
                          '/admin/teacher-performance',
                          moduleKey: 'employee_manager',
                        ),
                        _entry(
                          Icons.co_present_rounded,
                          'Teacher Attendance',
                          '/admin/attendance/teachers',
                          moduleKey: 'attendance',
                        ),
                        _entry(
                          Icons.switch_account_rounded,
                          'Substitute Teachers',
                          '/admin/attendance/substitutes',
                          moduleKey: 'attendance',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Communications',
                      icon: Icons.forum_rounded,
                      children: [
                        _entry(
                          Icons.people_alt_rounded,
                          'Social Chat',
                          '/social-chat',
                          moduleKey: 'chat',
                        ),
                        _entry(
                          Icons.chat_rounded,
                          'Messages',
                          '/chat',
                          moduleKey: 'chat',
                        ),
                        _entry(
                          Icons.campaign_rounded,
                          'Announcements',
                          '/admin/announcements',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Campus Management',
                      icon: Icons.apartment_rounded,
                      children: [
                        _entry(
                          Icons.dynamic_feed_rounded,
                          'Campus Feed Admin',
                          '/admin/feed',
                          moduleKey: 'feed',
                        ),
                        if (role == 'ADMIN')
                          _entry(
                            Icons.directions_bus_rounded,
                            'Transport',
                            '/bus',
                            moduleKey: 'transport',
                          ),
                        if (role == 'ADMIN')
                          _entry(
                            Icons.card_giftcard_rounded,
                            'Scholarships',
                            '/scholarships?role=ADMIN',
                          ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Reports & Analytics',
                      icon: Icons.analytics_rounded,
                      children: [
                        _entry(
                          Icons.analytics_rounded,
                          'Reports & Analytics',
                          '/admin/analytics',
                        ),
                        _entry(
                          Icons.description_rounded,
                          'Reports Centre',
                          '/admin/reports-centre',
                        ),
                        _entry(
                          Icons.notifications_active_rounded,
                          'Alerts Centre',
                          '/admin/alerts',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Institution Settings',
                      icon: Icons.settings_rounded,
                      children: [
                        _entry(
                          Icons.settings_rounded,
                          'Settings Home',
                          '/admin/account',
                        ),
                        _entry(
                          Icons.apartment_rounded,
                          'Institution Profile',
                          '/admin/account/institution',
                        ),
                        _entry(
                          Icons.calendar_today_rounded,
                          'Academic Year',
                          '/admin/account/academic-year',
                        ),
                        _entry(
                          Icons.people_outline_rounded,
                          'User Management',
                          '/admin/account/users',
                        ),
                        _entry(
                          Icons.notifications_outlined,
                          'Notification Settings',
                          '/admin/account/notifications',
                        ),
                      ],
                    ),
                  ],

                  // ==================================================
                  // TEACHER MENU
                  // ==================================================

                  if (isTeacher) ...[
                    _sectionLabel(t, 'TEACHER PORTAL'),
                    _buildItem(
                      t,
                      Icons.checklist_rounded,
                      'Task Management',
                      () => _navigate(context, '/tasks?role=TEACHER'),
                      route: '/tasks',
                      currentPath: currentPath,
                      moduleKey: 'task_management',
                    ),
                    _buildItem(
                        t,
                        Icons.emoji_events_outlined,
                        'Credits & Achievements',
                        () => _navigate(context, '/credits?role=TEACHER'),
                        route: '/credits',
                        currentPath: currentPath),
                    _buildItem(
                      t,
                      Icons.card_giftcard_rounded,
                      'Scholarships',
                      () => _navigate(context, '/scholarships?role=TEACHER'),
                      route: '/scholarships',
                      currentPath: currentPath,
                      moduleKey: 'scholarship',
                    ),
                    _buildItem(
                      t,
                      Icons.chat_bubble_outline_rounded,
                      'Messages',
                      () => _navigate(context, '/chat'),
                      route: '/chat',
                      currentPath: currentPath,
                      moduleKey: 'chat',
                    ),
                    _buildItem(t, Icons.hotel_outlined, 'Hostel Management',
                        () => _navigate(context, '/hostel?role=TEACHER'),
                        route: '/hostel', currentPath: currentPath),
                    _buildItem(t, Icons.event_busy_outlined, 'My Leave',
                        () => _navigate(context, '/leaves?role=TEACHER'),
                        route: '/leaves',
                        currentPath: currentPath,
                        moduleKey: 'leave_management'),
                    _buildItem(t, Icons.photo_library_outlined, 'Gallery',
                        () => _navigate(context, '/gallery?role=TEACHER'),
                        route: '/gallery',
                        currentPath: currentPath,
                        moduleKey: 'gallery'),
                    _buildItem(t, Icons.find_in_page_outlined, 'Lost & Found',
                        () => _navigate(context, '/lost-found?role=TEACHER'),
                        route: '/lost-found',
                        currentPath: currentPath,
                        moduleKey: 'lost_found'),
                    _buildItem(t, Icons.dynamic_form_outlined, 'Digital Forms',
                        () => _navigate(context, '/digital-forms?role=TEACHER'),
                        route: '/digital-forms',
                        currentPath: currentPath,
                        moduleKey: 'form_builder'),
                    _buildItem(
                        t,
                        Icons.badge_outlined,
                        'Visitor Passes',
                        () =>
                            _navigate(context, '/visitor-passes?role=TEACHER'),
                        route: '/visitor-passes',
                        currentPath: currentPath),
                    _buildItem(
                      t,
                      Icons.forum_outlined,
                      'Feedback',
                      () => _navigate(context, '/feedback?role=TEACHER'),
                      route: '/feedback',
                      currentPath: currentPath,
                    ),
                    _buildItem(
                      t,
                      Icons.video_camera_front_rounded,
                      'Virtual Classroom',
                      () => _navigate(context, '/virtual-classroom'),
                      route: '/virtual-classroom',
                      currentPath: currentPath,
                    ),
                    _buildItem(
                      t,
                      Icons.space_dashboard_rounded,
                      'My Dashboard',
                      () => _navigate(context, '/teacher/dashboard'),
                      route: '/teacher/dashboard',
                      currentPath: currentPath,
                    ),
                    _buildItem(
                      t,
                      Icons.storefront_rounded,
                      'School Store',
                      () => _navigate(context, '/teacher/store'),
                      route: '/teacher/store',
                      currentPath: currentPath,
                      moduleKey: 'school_store',
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'My Campus',
                      icon: Icons.apartment_rounded,
                      children: [
                        _entry(
                          Icons.directions_bus_rounded,
                          'Transport',
                          '/bus',
                          moduleKey: 'transport',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Academic Management',
                      icon: Icons.school_rounded,
                      children: [
                        _entry(
                          Icons.auto_stories_rounded,
                          'My Lesson Plans',
                          '/teacher/lesson-plans',
                        ),
                        _entry(Icons.quiz_outlined,
                            'Previous Year Question Bank', '/teacher/learning'),
                        _entry(
                          Icons.groups_rounded,
                          'My Classes',
                          '/teacher/classes',
                        ),
                        _entry(
                          Icons.menu_book_rounded,
                          'My Subjects',
                          '/teacher/subjects',
                        ),
                        _entry(
                          Icons.calendar_month_rounded,
                          'My Timetable',
                          '/teacher/timetable',
                          moduleKey: 'timetable',
                        ),
                        _entry(
                          Icons.assignment_rounded,
                          'My Homework',
                          '/teacher/homework',
                          moduleKey: 'homework',
                        ),
                        _entry(
                          Icons.rate_review_rounded,
                          'Review Submissions',
                          '/teacher/homework/reviews',
                          moduleKey: 'homework',
                        ),
                        _entry(
                          Icons.quiz_rounded,
                          'Examinations',
                          '/teacher/exams',
                          moduleKey: 'exam_results',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Attendance Management',
                      icon: Icons.fact_check_rounded,
                      children: [
                        _entry(
                          Icons.fact_check_rounded,
                          'My Attendance',
                          '/teacher/my-attendance',
                          moduleKey: 'attendance',
                        ),
                        _entry(
                          Icons.fact_check_rounded,
                          'Student Attendance',
                          '/teacher/attendance',
                          moduleKey: 'attendance',
                        ),
                        _entry(
                          Icons.switch_account_rounded,
                          'Substitute Attendance',
                          '/teacher/substitute-attendance',
                          moduleKey: 'attendance',
                        ),
                        _entry(
                          Icons.history_rounded,
                          'Attendance History',
                          '/teacher/attendance/history',
                          moduleKey: 'attendance',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Communication',
                      icon: Icons.forum_rounded,
                      children: [
                        _entry(
                          Icons.campaign_rounded,
                          'Announcements',
                          '/announcements',
                        ),
                        _entry(
                          Icons.gavel_rounded,
                          'Student Discipline',
                          '/teacher/discipline',
                          moduleKey: 'discipline',
                        ),
                        _entry(
                          Icons.badge_rounded,
                          'Digital ID',
                          '/digital-id',
                        ),
                        _entry(
                          Icons.person_rounded,
                          'My Profile',
                          '/teacher/profile',
                        ),
                        _entry(
                          Icons.settings_rounded,
                          'My Settings',
                          '/teacher/settings',
                        ),
                      ],
                    ),
                  ],

                  if (isStaff) ...[
                    _sectionLabel(t, 'STAFF PORTAL'),
                    _buildItem(
                      t,
                      Icons.checklist_rounded,
                      'My Tasks',
                      () => _navigate(context, '/tasks?role=STAFF'),
                      route: '/tasks',
                      currentPath: currentPath,
                      moduleKey: 'task_management',
                    ),
                    _buildItem(t, Icons.event_busy_outlined, 'My Leave',
                        () => _navigate(context, '/leaves?role=STAFF'),
                        route: '/leaves',
                        currentPath: currentPath,
                        moduleKey: 'leave_management'),
                    _buildItem(t, Icons.badge_outlined, 'Visitor Reception',
                        () => _navigate(context, '/visitor-passes?role=STAFF'),
                        route: '/visitor-passes', currentPath: currentPath),
                  ],

                  // ==================================================
                  // STUDENT MENU
                  // ==================================================

                  if (isStudent) ...[
                    _sectionLabel(t, 'STUDENT PORTAL'),
                    if (role == 'STUDENT')
                      _buildItem(
                        t,
                        Icons.checklist_rounded,
                        'My Tasks',
                        () => _navigate(context, '/tasks?role=STUDENT'),
                        route: '/tasks',
                        currentPath: currentPath,
                        moduleKey: 'task_management',
                      ),
                    if (role == 'STUDENT')
                      _buildItem(
                          t,
                          Icons.emoji_events_outlined,
                          'My Credits & Achievements',
                          () => _navigate(context, '/credits?role=STUDENT'),
                          route: '/credits',
                          currentPath: currentPath),
                    if (role == 'STUDENT')
                      _buildItem(
                        t,
                        Icons.card_giftcard_rounded,
                        'Scholarships',
                        () => _navigate(context, '/scholarships?role=STUDENT'),
                        route: '/scholarships',
                        currentPath: currentPath,
                        moduleKey: 'scholarship',
                      ),
                    if (role == 'STUDENT')
                      _buildItem(t, Icons.hotel_outlined, 'Hostel Services',
                          () => _navigate(context, '/hostel?role=STUDENT'),
                          route: '/hostel', currentPath: currentPath),
                    if (role == 'STUDENT')
                      _buildItem(t, Icons.event_busy_outlined, 'My Leave',
                          () => _navigate(context, '/leaves?role=STUDENT'),
                          route: '/leaves',
                          currentPath: currentPath,
                          moduleKey: 'leave_management'),
                    if (role == 'STUDENT')
                      _buildItem(t, Icons.photo_library_outlined, 'Gallery',
                          () => _navigate(context, '/gallery?role=STUDENT'),
                          route: '/gallery',
                          currentPath: currentPath,
                          moduleKey: 'gallery'),
                    if (role == 'STUDENT')
                      _buildItem(t, Icons.find_in_page_outlined, 'Lost & Found',
                          () => _navigate(context, '/lost-found?role=STUDENT'),
                          route: '/lost-found',
                          currentPath: currentPath,
                          moduleKey: 'lost_found'),
                    if (role == 'STUDENT')
                      _buildItem(
                          t,
                          Icons.dynamic_form_outlined,
                          'Digital Forms',
                          () =>
                              _navigate(context, '/digital-forms?role=STUDENT'),
                          route: '/digital-forms',
                          currentPath: currentPath,
                          moduleKey: 'form_builder'),
                    if (role == 'STUDENT')
                      _buildItem(
                          t,
                          Icons.badge_outlined,
                          'Visitor Passes',
                          () => _navigate(
                              context, '/visitor-passes?role=STUDENT'),
                          route: '/visitor-passes',
                          currentPath: currentPath),
                    if (role == 'STUDENT')
                      _buildItem(
                        t,
                        Icons.forum_outlined,
                        'Feedback',
                        () => _navigate(context, '/feedback?role=STUDENT'),
                        route: '/feedback',
                        currentPath: currentPath,
                      ),
                    if (role == 'STUDENT')
                      _buildItem(
                        t,
                        Icons.video_camera_front_rounded,
                        'Virtual Classroom',
                        () => _navigate(context, '/virtual-classroom'),
                        route: '/virtual-classroom',
                        currentPath: currentPath,
                      ),
                    _buildItem(
                      t,
                      Icons.space_dashboard_rounded,
                      'My Dashboard',
                      () => _navigate(context, '/student/dashboard'),
                      route: '/student/dashboard',
                      currentPath: currentPath,
                    ),
                    _buildItem(
                      t,
                      Icons.storefront_rounded,
                      'School Store',
                      () => _navigate(context, '/student/store'),
                      route: '/student/store',
                      currentPath: currentPath,
                      moduleKey: 'school_store',
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Academics',
                      icon: Icons.menu_book_rounded,
                      children: [
                        if (role == 'STUDENT')
                          _entry(
                            Icons.auto_stories_rounded,
                            'My Learning Plan',
                            '/student/lesson-plans',
                          ),
                        if (role == 'STUDENT')
                          _entry(
                              Icons.quiz_outlined,
                              'Previous Year Question Bank',
                              '/student/learning'),
                        _entry(
                          Icons.calendar_month_rounded,
                          'My Timetable',
                          '/student/timetable',
                          moduleKey: 'timetable',
                        ),
                        _entry(
                          Icons.assignment_rounded,
                          'My Homework',
                          '/homework',
                          moduleKey: 'homework',
                        ),
                        _entry(
                          Icons.quiz_rounded,
                          'Examinations',
                          '/student/exams',
                          moduleKey: 'exam_results',
                        ),
                        _entry(
                          Icons.assessment_rounded,
                          'Report Card',
                          '/report-card',
                          moduleKey: 'report_card',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'My Campus',
                      icon: Icons.apartment_rounded,
                      children: [
                        _entry(
                          Icons.directions_bus_rounded,
                          'Transport',
                          '/bus',
                          moduleKey: 'transport',
                        ),
                        _entry(
                          Icons.fact_check_rounded,
                          'My Attendance',
                          '/attendance',
                          moduleKey: 'attendance',
                        ),
                        _entry(
                          Icons.receipt_long_rounded,
                          'My Fees',
                          '/fees',
                          moduleKey: 'fees',
                        ),
                        _entry(
                          Icons.badge_rounded,
                          'Digital ID',
                          '/digital-id',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Communication',
                      icon: Icons.forum_rounded,
                      children: [
                        _entry(
                          Icons.campaign_rounded,
                          'Announcements',
                          '/announcements',
                        ),
                        _entry(
                          Icons.gavel_rounded,
                          'My Discipline',
                          '/student/discipline',
                          moduleKey: 'discipline',
                        ),
                      ],
                    ),
                  ],

                  // ==================================================
                  // PARENT MENU
                  // ==================================================

                  if (isParent) ...[
                    _sectionLabel(t, 'PARENT PORTAL'),
                    _buildItem(
                      t,
                      Icons.checklist_rounded,
                      'Child Tasks',
                      () => _navigate(context, '/tasks?role=PARENT'),
                      route: '/tasks',
                      currentPath: currentPath,
                      moduleKey: 'task_management',
                    ),
                    _buildItem(
                        t,
                        Icons.emoji_events_outlined,
                        "Child's Credits & Achievements",
                        () => _navigate(context, '/credits?role=PARENT'),
                        route: '/credits',
                        currentPath: currentPath),
                    _buildItem(
                      t,
                      Icons.card_giftcard_rounded,
                      'Scholarships',
                      () => _navigate(context, '/scholarships?role=PARENT'),
                      route: '/scholarships',
                      currentPath: currentPath,
                      moduleKey: 'scholarship',
                    ),
                    _buildItem(t, Icons.hotel_outlined, 'Hostel Services',
                        () => _navigate(context, '/hostel?role=PARENT'),
                        route: '/hostel', currentPath: currentPath),
                    _buildItem(t, Icons.event_busy_outlined, 'Child Leave',
                        () => _navigate(context, '/leaves?role=PARENT'),
                        route: '/leaves',
                        currentPath: currentPath,
                        moduleKey: 'leave_management'),
                    _buildItem(t, Icons.photo_library_outlined, 'Gallery',
                        () => _navigate(context, '/gallery?role=PARENT'),
                        route: '/gallery',
                        currentPath: currentPath,
                        moduleKey: 'gallery'),
                    _buildItem(t, Icons.find_in_page_outlined, 'Lost & Found',
                        () => _navigate(context, '/lost-found?role=PARENT'),
                        route: '/lost-found',
                        currentPath: currentPath,
                        moduleKey: 'lost_found'),
                    _buildItem(t, Icons.dynamic_form_outlined, 'Digital Forms',
                        () => _navigate(context, '/digital-forms?role=PARENT'),
                        route: '/digital-forms',
                        currentPath: currentPath,
                        moduleKey: 'form_builder'),
                    _buildItem(t, Icons.badge_outlined, 'Visitor Passes',
                        () => _navigate(context, '/visitor-passes?role=PARENT'),
                        route: '/visitor-passes', currentPath: currentPath),
                    _buildItem(
                      t,
                      Icons.forum_outlined,
                      'Feedback',
                      () => _navigate(context, '/feedback?role=PARENT'),
                      route: '/feedback',
                      currentPath: currentPath,
                    ),
                    _buildItem(
                      t,
                      Icons.video_camera_front_rounded,
                      'Virtual Classroom',
                      () => _navigate(context, '/virtual-classroom'),
                      route: '/virtual-classroom',
                      currentPath: currentPath,
                    ),
                    _buildItem(
                      t,
                      Icons.space_dashboard_rounded,
                      'My Dashboard',
                      () => _navigate(context, '/parent/dashboard'),
                      route: '/parent/dashboard',
                      currentPath: currentPath,
                    ),
                    _buildItem(
                      t,
                      Icons.storefront_rounded,
                      'School Store',
                      () => _navigate(context, '/parent/store'),
                      route: '/parent/store',
                      currentPath: currentPath,
                      moduleKey: 'school_store',
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Child Academics',
                      icon: Icons.school_rounded,
                      children: [
                        _entry(
                          Icons.auto_stories_rounded,
                          "Child's Learning Plan",
                          '/parent/lesson-plans',
                        ),
                        _entry(
                            Icons.quiz_outlined,
                            "Child's Previous Year Question Bank",
                            '/parent/learning'),
                        _entry(
                          Icons.assignment_rounded,
                          'Child Homework',
                          '/homework',
                          moduleKey: 'homework',
                        ),
                        _entry(
                          Icons.assessment_rounded,
                          'Child Report Card & Results',
                          '/parent/report-card',
                          moduleKey: 'report_card',
                        ),
                        _entry(
                          Icons.fact_check_rounded,
                          'Child Attendance',
                          '/attendance',
                          moduleKey: 'attendance',
                        ),
                        _entry(
                          Icons.gavel_rounded,
                          'Child Discipline',
                          '/parent/discipline',
                          moduleKey: 'discipline',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Fees & Payments',
                      icon: Icons.account_balance_wallet_rounded,
                      children: [
                        _entry(
                          Icons.receipt_long_rounded,
                          'Child Fees',
                          '/fees',
                          moduleKey: 'fees',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Campus Life & Facilities',
                      icon: Icons.apartment_rounded,
                      children: [
                        _entry(
                          Icons.directions_bus_rounded,
                          'Transport',
                          '/bus',
                          moduleKey: 'transport',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Communication',
                      icon: Icons.forum_rounded,
                      children: [
                        _entry(
                          Icons.campaign_rounded,
                          'Announcements',
                          '/announcements',
                        ),
                        _entry(
                          Icons.chat_rounded,
                          'Messages',
                          '/chat',
                          moduleKey: 'chat',
                        ),
                      ],
                    ),
                  ],

                  // ==================================================
                  // SUPER ADMIN MENU
                  // ==================================================

                  if (isSuperAdmin) ...[
                    _sectionLabel(t, 'PLATFORM MANAGEMENT'),
                    _buildItem(
                      t,
                      Icons.dashboard_rounded,
                      'Dashboard',
                      () => _navigate(context, '/admin/dashboard'),
                      route: '/admin/dashboard',
                      currentPath: currentPath,
                    ),
                    _buildItem(
                      t,
                      Icons.account_balance_rounded,
                      'College Management',
                      () => _navigate(context, '/admin/college-dashboard'),
                      route: '/admin/college-dashboard',
                      currentPath: currentPath,
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Institution Management',
                      icon: Icons.apartment_rounded,
                      children: [
                        _entry(
                          Icons.directions_bus_rounded,
                          'School Transport',
                          '/bus',
                          moduleKey: 'transport',
                        ),
                        _entry(
                          Icons.school_outlined,
                          'Institutions',
                          '/admin/institutions',
                        ),
                      ],
                    ),
                    _buildItem(
                      t,
                      Icons.find_in_page_outlined,
                      'Lost & Found',
                      () => _navigate(context, '/lost-found?role=SUPER_ADMIN'),
                      route: '/lost-found',
                      currentPath: currentPath,
                      moduleKey: 'lost_found',
                    ),
                    _buildItem(
                      t,
                      Icons.badge_outlined,
                      'Visitor Passes',
                      () => _navigate(
                          context, '/visitor-passes?role=SUPER_ADMIN'),
                      route: '/visitor-passes',
                      currentPath: currentPath,
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Platform Administration',
                      icon: Icons.admin_panel_settings_rounded,
                      children: [
                        _entry(
                          Icons.people_outline,
                          'User Management',
                          '/admin/users',
                        ),
                        _entry(
                          Icons.insights_outlined,
                          'Reports & Analytics',
                          '/admin/reports',
                        ),
                        _entry(
                          Icons.shield_outlined,
                          'Platform Moderation',
                          '/admin/super/moderation',
                        ),
                        _entry(
                          Icons.dynamic_feed_outlined,
                          'Platform Feed Admin',
                          '/admin/super/feed-admin',
                        ),
                        _entry(
                          Icons.settings_outlined,
                          'Settings',
                          '/admin/settings',
                        ),
                      ],
                    ),
                    _buildGroup(
                      t: t,
                      currentPath: currentPath,
                      title: 'Career Review',
                      icon: Icons.work_history_rounded,
                      children: [
                        _entry(
                          Icons.assignment_ind_outlined,
                          'Job Applications',
                          '/admin/career-applications',
                        ),
                        _entry(
                          Icons.bookmarks_outlined,
                          'Saved by Users',
                          '/admin/career-saved',
                        ),
                      ],
                    ),
                    _buildItem(
                      t,
                      Icons.dynamic_feed_rounded,
                      'Campus Feed',
                      () => _navigate(context, '/feeds'),
                      route: '/feeds',
                      currentPath: currentPath,
                    ),
                    _buildItem(
                      t,
                      Icons.work_rounded,
                      'Careers',
                      () => _navigate(context, '/careers'),
                      route: '/careers',
                      currentPath: currentPath,
                    ),
                  ],

                  if (_drawerSearchQuery.isNotEmpty &&
                      _visibleSearchMatches == 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 18, 18, 18),
                      child: Text(
                        'No menu items found',
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: 13,
                        ),
                      ),
                    ),

                  const SizedBox(height: 18),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: t.border,
                    ),
                  ),

                  const SizedBox(height: 10),

                  _buildSignOutItem(t),

                  const SizedBox(height: 24),
                ],
              ),
            ),

            // FOOTER
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: t.surface,
                border: Border(
                  top: BorderSide(
                    color: t.border,
                    width: 0.7,
                  ),
                ),
              ),
              child: Text(
                'Conect • Education Management',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==============================================================
  // MENU ENTRY HELPER
  // ==============================================================

  _DrawerEntry _entry(
    IconData icon,
    String title,
    String route, {
    String? moduleKey,
  }) {
    return _DrawerEntry(
      icon: icon,
      title: title,
      route: route,
      moduleKey: moduleKey,
    );
  }

  Widget _buildDrawerSearch(ThemeTokens t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        style: TextStyle(color: t.textPrimary, fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Search menu',
          hintStyle: TextStyle(color: t.textMuted, fontSize: 14),
          prefixIcon: Icon(Icons.search_rounded, color: t.textMuted, size: 21),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: _searchController.clear,
                  icon: Icon(Icons.close_rounded, color: t.textMuted, size: 19),
                ),
          filled: true,
          fillColor: t.background,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(color: t.border.withOpacity(0.75)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(color: t.primary, width: 1.4),
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // DROPDOWN GROUP
  // ==============================================================

  Widget _buildGroup({
    required ThemeTokens t,
    required String currentPath,
    required String title,
    required IconData icon,
    required List<_DrawerEntry> children,
    bool expandByDefault = false,
  }) {
    final visibleChildren =
        children.where((entry) => _isModuleEnabled(entry.moduleKey)).toList();
    final query = _drawerSearchQuery.toLowerCase();
    final groupMatches =
        query.isNotEmpty && title.toLowerCase().contains(query);
    final matchingChildren = query.isEmpty || groupMatches
        ? visibleChildren
        : visibleChildren
            .where((entry) => entry.title.toLowerCase().contains(query))
            .toList();
    if (matchingChildren.isEmpty) {
      return const SizedBox.shrink();
    }
    if (query.isNotEmpty) _visibleSearchMatches += matchingChildren.length;

    final isActive = children.any(
      (entry) =>
          _isModuleEnabled(entry.moduleKey) &&
          _isSelected(currentPath, entry.route),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 3,
      ),
      child: Material(
        color: isActive ? t.primary.withOpacity(0.055) : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(
            color: isActive
                ? t.primary.withOpacity(0.13)
                : t.border.withOpacity(0.35),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor: Colors.transparent,
            splashColor: t.primary.withOpacity(0.07),
            highlightColor: t.primary.withOpacity(0.04),
          ),
          child: ExpansionTile(
            key: PageStorageKey<String>('drawer-$title-$query'),
            initiallyExpanded: isActive || query.isNotEmpty || expandByDefault,
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 11,
            ),
            childrenPadding: const EdgeInsets.only(
              left: 12,
              right: 8,
              bottom: 8,
            ),
            leading: Container(
              width: 35,
              height: 35,
              decoration: BoxDecoration(
                color: isActive ? t.primary : t.primary.withOpacity(0.09),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 19,
                color: isActive ? Colors.white : t.primary,
              ),
            ),
            title: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isActive ? t.primary : t.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            trailing: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: isActive ? t.primary : t.textMuted,
              size: 22,
            ),
            children: matchingChildren.map((entry) {
              return _buildSubItem(
                t,
                entry,
                currentPath,
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // DROPDOWN SUBMENU ITEM
  // ==============================================================

  Widget _buildSubItem(
    ThemeTokens t,
    _DrawerEntry entry,
    String currentPath,
  ) {
    final selected = _isSelected(
      currentPath,
      entry.route,
    );

    return Padding(
      padding: const EdgeInsets.only(
        left: 8,
        top: 2,
        bottom: 2,
      ),
      child: Material(
        color: selected ? t.primary.withOpacity(0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: () {
            _navigate(
              context,
              entry.route,
            );
          },
          child: Container(
            constraints: const BoxConstraints(
              minHeight: 42,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
            child: Row(
              children: [
                Icon(
                  entry.icon,
                  size: 17,
                  color: selected ? t.primary : t.textMuted,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? t.primary : t.textPrimary,
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ),
                if (selected)
                  Icon(
                    Icons.circle,
                    size: 7,
                    color: t.primary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // PROFILE HEADER
  // ==============================================================

  Widget _buildHeader({
    required WidgetRef ref,
    required dynamic user,
    required ThemeTokens t,
  }) {
    final role = user?.role ?? 'STUDENT';

    final isAdmin = role == 'ADMIN' || role == 'COLLEGE_ADMIN';

    final info = isAdmin
        ? ref
            .watch(
              schoolAdminProvider(user?.schoolId ?? ''),
            )
            .valueOrNull
        : null;

    final userName = (user?.displayName ?? '').toString().trim();
    final displayName = userName.isEmpty ? 'User' : userName;
    final email = (user?.email ?? '').toString();

    final schoolName = (info?.schoolName ??
            user?.schoolName ??
            (role == 'SUPER_ADMIN' ? 'Conect Platform' : 'Your Institution'))
        .toString();

    final schoolLogo = user?.schoolLogoUrl;
    final userAvatar = user?.avatarUrl;

    final avatarUrl = isAdmin
        ? ((schoolLogo != null && schoolLogo.toString().isNotEmpty)
            ? schoolLogo
            : (userAvatar ?? info?.adminAvatarUrl))
        : userAvatar;

    final avatarProvider = _imageProvider(avatarUrl);

    final initials =
        displayName.isNotEmpty ? displayName.trim()[0].toUpperCase() : 'U';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 52, 22, 22),
      decoration: BoxDecoration(
        gradient: t.primaryGradient,
        borderRadius: const BorderRadius.only(
          bottomRight: Radius.circular(22),
        ),
        boxShadow: [
          BoxShadow(
            color: t.primary.withOpacity(0.18),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withOpacity(0.75),
                    width: 1.8,
                  ),
                ),
                child: CircleAvatar(
                  radius: 29,
                  backgroundColor: Colors.white.withOpacity(0.18),
                  backgroundImage: avatarProvider,
                  child: avatarProvider == null
                      ? Text(
                          initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      email.isEmpty ? 'No email available' : email,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.82),
                        fontSize: 11.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              _headerBadge(
                role.replaceAll('_', ' '),
                icon: Icons.verified_user_rounded,
              ),
              _headerBadge(
                schoolName,
                icon: Icons.apartment_rounded,
              ),
            ],
          ),
        ],
      ),
    );
  }

  ImageProvider? _imageProvider(dynamic imageValue) {
    if (imageValue == null) return null;

    final image = imageValue.toString().trim();

    if (image.isEmpty) return null;

    try {
      if (image.startsWith('data:image')) {
        final parts = image.split(',');

        if (parts.length < 2) return null;

        return MemoryImage(
          base64Decode(parts.last),
        );
      }

      if (image.startsWith('http://') || image.startsWith('https://')) {
        return NetworkImage(image);
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  Widget _headerBadge(
    String label, {
    required IconData icon,
  }) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 245),
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        border: Border.all(
          color: Colors.white.withOpacity(0.16),
        ),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: Colors.white,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // SECTION LABEL
  // ==============================================================

  Widget _sectionLabel(
    ThemeTokens t,
    String label,
  ) {
    final query = _drawerSearchQuery.toLowerCase();
    if (query.isNotEmpty && !label.toLowerCase().contains(query)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 18, 7),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 13,
            decoration: BoxDecoration(
              color: t.primary,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textMuted,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // NORMAL NAVIGATION ITEM
  // ==============================================================

  Widget _buildItem(
    ThemeTokens t,
    IconData icon,
    String label,
    VoidCallback onTap, {
    String? route,
    String currentPath = '',
    Color? color,
    bool isQuickAction = false,
    String? moduleKey,
  }) {
    if (!_isModuleEnabled(moduleKey)) return const SizedBox.shrink();
    final query = _drawerSearchQuery.toLowerCase();
    if (query.isNotEmpty && !label.toLowerCase().contains(query)) {
      return const SizedBox.shrink();
    }
    if (query.isNotEmpty) _visibleSearchMatches++;
    final selected = route != null && _isSelected(currentPath, route);

    final foreground = color ?? (selected ? t.primary : t.textPrimary);

    final background =
        selected ? t.primary.withOpacity(0.10) : Colors.transparent;

    final iconBackground =
        selected ? t.primary : (color ?? t.primary).withOpacity(0.09);

    final iconColor = selected ? Colors.white : (color ?? t.primary);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 2,
      ),
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          splashColor: t.primary.withOpacity(0.10),
          highlightColor: t.primary.withOpacity(0.05),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeInOut,
            constraints: const BoxConstraints(
              minHeight: 46,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 11,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: selected
                  ? Border.all(
                      color: t.primary.withOpacity(0.16),
                    )
                  : null,
            ),
            child: Row(
              children: [
                Container(
                  width: 33,
                  height: 33,
                  decoration: BoxDecoration(
                    color: iconBackground,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: iconColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  isQuickAction
                      ? Icons.add_rounded
                      : selected
                          ? Icons.circle
                          : Icons.chevron_right_rounded,
                  size: isQuickAction
                      ? 18
                      : selected
                          ? 7
                          : 19,
                  color: selected ? t.primary : t.textMuted.withOpacity(0.55),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // SIGN OUT
  // ==============================================================

  Widget _buildSignOutItem(ThemeTokens t) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 3,
      ),
      child: Material(
        color: t.danger.withOpacity(0.055),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: _isLoggingOut ? null : _signOut,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: 48,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            child: Row(
              children: [
                Container(
                  width: 33,
                  height: 33,
                  decoration: BoxDecoration(
                    color: t.danger.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    Icons.logout_rounded,
                    color: t.danger,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _isLoggingOut ? 'Signing Out...' : 'Sign Out',
                    style: TextStyle(
                      color: t.danger,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_isLoggingOut)
                  SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: t.danger,
                    ),
                  )
                else
                  Icon(
                    Icons.chevron_right_rounded,
                    color: t.danger.withOpacity(0.65),
                    size: 19,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ================================================================
// DRAWER ENTRY MODEL
// ================================================================

class _DrawerEntry {
  final IconData icon;
  final String title;
  final String route;
  final String? moduleKey;

  const _DrawerEntry({
    required this.icon,
    required this.title,
    required this.route,
    this.moduleKey,
  });
}

class _ParentChildrenSwitcher extends ConsumerWidget {
  const _ParentChildrenSwitcher();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final childrenAsync = ref.watch(parentChildrenProvider);
    final selectedId = ref.watch(selectedParentChildIdProvider);
    final t = ref.watch(themeTokensProvider);

    return childrenAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: LinearProgressIndicator(minHeight: 2),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (children) {
        if (children.isEmpty) return const SizedBox.shrink();
        final selected = children.firstWhere(
          (child) => child['id']?.toString() == selectedId,
          orElse: () => children.first,
        );
        final childId = selected['id']?.toString() ?? '';
        final name = selected['name']?.toString() ?? 'Student';
        final room = selected['classRoom'];
        final classLabel = room is Map
            ? [room['name'], room['section']]
                .where((value) => value != null && value.toString().isNotEmpty)
                .join(' · ')
            : '';

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Material(
            color: t.primary.withOpacity(0.07),
            borderRadius: BorderRadius.circular(14),
            child: ListTile(
              dense: true,
              leading: Icon(Icons.child_care_rounded, color: t.primary),
              title: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                children.length > 1
                    ? classLabel.isEmpty
                        ? 'Child ${children.indexOf(selected) + 1} of ${children.length}'
                        : classLabel
                    : classLabel.isEmpty
                        ? 'Parent account'
                        : classLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: children.length > 1
                  ? PopupMenuButton<String>(
                      tooltip: 'Switch child',
                      onSelected: (id) => ref
                          .read(selectedParentChildIdProvider.notifier)
                          .state = id,
                      itemBuilder: (context) => children.map((child) {
                        final id = child['id']?.toString() ?? '';
                        final label = child['name']?.toString() ?? 'Student';
                        return PopupMenuItem<String>(
                          value: id,
                          child: Row(
                            children: [
                              Icon(
                                id == childId
                                    ? Icons.check_circle_rounded
                                    : Icons.person_outline_rounded,
                                size: 18,
                                color: id == childId ? t.primary : t.textMuted,
                              ),
                              const SizedBox(width: 9),
                              Flexible(child: Text(label)),
                            ],
                          ),
                        );
                      }).toList(),
                      child: Icon(Icons.swap_horiz_rounded, color: t.primary),
                    )
                  : null,
            ),
          ),
        );
      },
    );
  }
}
