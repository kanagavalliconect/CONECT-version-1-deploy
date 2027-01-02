import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/navigation/school_back_navigation.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../../features/auth/presentation/providers/auth_provider.dart';
import '../../../features/notifications/presentation/widgets/notification_bell.dart';
import '../../../shared/widgets/app_drawer.dart';
import 'admin_nav.dart';

class AdminScaffold extends ConsumerWidget {
  static final GlobalKey<ScaffoldState> scaffoldKey =
      GlobalKey<ScaffoldState>();

  final Widget child;

  const AdminScaffold({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final location = GoRouterState.of(context).uri.path;
    final info = _infoFor(location);
    final isSchoolStore = location == '/admin/store';
    final user = ref.watch(authProvider).user;

    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < 600;
    final useSchoolDesktopNavigation = width >= 1024 &&
        user?.role.toUpperCase() == 'ADMIN' &&
        (user?.institutionType ?? 'SCHOOL').toUpperCase() != 'COLLEGE';

    return SchoolBackNavigationScope(
      role: user?.role,
      location: location,
      child: Scaffold(
        key: scaffoldKey,
        onDrawerChanged: SchoolNavigationHistory.isSchoolRole(user?.role)
            ? SchoolBackNavigationScope.setDrawerOpen
            : null,
        backgroundColor: t.background,
        drawer: const AppDrawer(),
        appBar: isSchoolStore
            ? null
            : AppBar(
                automaticallyImplyLeading: false,
                toolbarHeight: isMobile ? 60 : 68,
                backgroundColor: t.primary,
                foregroundColor: Colors.white,
                surfaceTintColor: Colors.transparent,
                elevation: 2,
                scrolledUnderElevation: 0,
                shadowColor: Colors.black.withOpacity(0.15),
                centerTitle: false,
                titleSpacing: 4,
                iconTheme: const IconThemeData(
                  color: Colors.white,
                  size: 24,
                ),
                leadingWidth: 56,
                leading: Builder(
                  builder: (drawerContext) {
                    if (info.isRoot) {
                      return IconButton(
                        tooltip: 'Open navigation menu',
                        icon: const Icon(Icons.menu_rounded),
                        color: Colors.white,
                        onPressed: () {
                          Scaffold.of(drawerContext).openDrawer();
                        },
                      );
                    }

                    return IconButton(
                      tooltip: 'Go back',
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: Colors.white,
                      onPressed: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go(info.parentRoute);
                        }
                      },
                    );
                  },
                ),
                title: Text(
                  info.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isMobile ? 17 : 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
                actions: [
                  const NotificationBell(
                    iconColor: Colors.white,
                    buttonColor: Colors.transparent,
                  ),
                  const SizedBox(width: 8),
                ],
              ),
        body: ColoredBox(
          color: t.background,
          child: useSchoolDesktopNavigation
              ? Row(
                  children: [
                    SizedBox(
                      width: 264,
                      child: ColoredBox(
                        color: t.surface,
                        child: SafeArea(
                          top: false,
                          child: ListView(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 12,
                            ),
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 8, 14, 12),
                                child: Text(
                                  user?.schoolName ?? 'School',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              for (final item in adminNavItems)
                                ListTile(
                                  leading: Icon(
                                    item.icon,
                                    color: adminIsActive(location, item.path)
                                        ? t.primary
                                        : t.textMuted,
                                  ),
                                  title: Text(
                                    item.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: adminIsActive(location, item.path)
                                          ? t.primary
                                          : t.textPrimary,
                                      fontWeight:
                                          adminIsActive(location, item.path)
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                    ),
                                  ),
                                  selected: adminIsActive(location, item.path),
                                  selectedTileColor:
                                      t.primary.withValues(alpha: 0.08),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  onTap: () => context.push(
                                      item.path == '/admin/settings'
                                          ? '/admin/account'
                                          : item.path),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1600),
                          child: child,
                        ),
                      ),
                    ),
                  ],
                )
              : child,
        ),
      ),
    );
  }

  // ============================================================
  // ROUTE INFORMATION
  // ============================================================

  static _ScaffoldInfo _infoFor(String location) {
    if (location == '/credits') {
      return const _ScaffoldInfo(title: 'Credits & Achievements', parentRoute: '/admin/home', isRoot: true);
    }
    if (location == '/admin/learning') {
      return const _ScaffoldInfo(
        title: 'Previous Year Question Bank',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }
    if (location == '/admin/career-applications') {
      return const _ScaffoldInfo(
        title: 'Job Applications',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }
    if (location == '/admin/career-saved') {
      return const _ScaffoldInfo(
        title: 'Saved by Users',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }
    if (location == '/admin/announcements') {
      return const _ScaffoldInfo(
        title: 'Announcements',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    if (location == '/admin/account') {
      return const _ScaffoldInfo(
        title: 'Settings',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    if (location == '/admin/admissions') {
      return const _ScaffoldInfo(
        title: 'Admission Dashboard',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    if (location == '/admin/admissions/form') {
      return const _ScaffoldInfo(
        title: 'New Admission Form',
        parentRoute: '/admin/admissions',
        isRoot: true,
      );
    }

    if (location.startsWith('/admin/admissions/') &&
        location != '/admin/admissions/applications') {
      return const _ScaffoldInfo(
        title: 'Admission Details',
        parentRoute: '/admin/admissions',
        isRoot: true,
      );
    }

    if (location == '/admin/timetable') {
      return const _ScaffoldInfo(
        title: 'Timetable Management',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    if (location == '/admin/classes') {
      return const _ScaffoldInfo(
        title: 'Classes & Sections',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    if (location == '/admin/discipline') {
      return const _ScaffoldInfo(
        title: 'Discipline Reports',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    if (location == '/admin/subjects') {
      return const _ScaffoldInfo(
        title: 'Subject Management',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    if (location == '/admin/reports-centre') {
      return const _ScaffoldInfo(
        title: 'Reports Centre',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    if (location == '/admin/alerts') {
      return const _ScaffoldInfo(
        title: 'Action Center',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    // ----------------------------------------------------------
    // STUDENTS
    // ----------------------------------------------------------

    if (location == '/admin/students/create') {
      return const _ScaffoldInfo(
        title: 'Add Student',
        parentRoute: '/admin/students',
        isRoot: false,
      );
    }

    if (location == '/admin/students/bulk-import') {
      return const _ScaffoldInfo(
        title: 'Bulk Import Students',
        parentRoute: '/admin/students',
        isRoot: false,
      );
    }

    if (location.startsWith('/admin/students/') && location.endsWith('/edit')) {
      return const _ScaffoldInfo(
        title: 'Edit Student',
        parentRoute: '/admin/students',
        isRoot: false,
      );
    }

    if (location.startsWith('/admin/students/') &&
        location.endsWith('/id-card')) {
      return const _ScaffoldInfo(
        title: 'Student ID Card',
        parentRoute: '/admin/students',
        isRoot: false,
      );
    }

    if (location.startsWith('/admin/students/') &&
        location != '/admin/students') {
      return const _ScaffoldInfo(
        title: 'Student Profile',
        parentRoute: '/admin/students',
        isRoot: false,
      );
    }

    // ----------------------------------------------------------
    // TEACHERS
    // ----------------------------------------------------------

    if (location == '/admin/teachers/create') {
      return const _ScaffoldInfo(
        title: 'Add Teacher',
        parentRoute: '/admin/teachers',
        isRoot: false,
      );
    }

    if (location == '/admin/teachers/bulk-import') {
      return const _ScaffoldInfo(
        title: 'Bulk Import Teachers',
        parentRoute: '/admin/teachers',
        isRoot: false,
      );
    }

    if (location.startsWith('/admin/teachers/') && location.endsWith('/edit')) {
      return const _ScaffoldInfo(
        title: 'Edit Teacher',
        parentRoute: '/admin/teachers',
        isRoot: false,
      );
    }

    if (location.startsWith('/admin/teachers/') &&
        location.endsWith('/id-card')) {
      return const _ScaffoldInfo(
        title: 'Teacher ID Card',
        parentRoute: '/admin/teachers',
        isRoot: false,
      );
    }

    if (location.startsWith('/admin/teachers/') &&
        location != '/admin/teachers') {
      return const _ScaffoldInfo(
        title: 'Teacher Profile',
        parentRoute: '/admin/teachers',
        isRoot: false,
      );
    }

    // ----------------------------------------------------------
    // EXAMS
    // ----------------------------------------------------------

    if (location == '/admin/exams/create') {
      return const _ScaffoldInfo(
        title: 'Create Examination',
        parentRoute: '/admin/exams',
        isRoot: true,
      );
    }

    if (location == '/admin/exam-review') {
      return const _ScaffoldInfo(
        title: 'Class Exam Review',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    if (location.startsWith('/admin/exam-review/')) {
      return const _ScaffoldInfo(
        title: 'Examination Review',
        parentRoute: '/admin/exam-review',
        isRoot: true,
      );
    }

    if (location.startsWith('/admin/exams/') &&
        location.endsWith('/analytics')) {
      return const _ScaffoldInfo(
        title: 'Exam Analytics',
        parentRoute: '/admin/exams',
        isRoot: false,
      );
    }

    if (location.startsWith('/admin/exams/') &&
        location.contains('/report-card/')) {
      return const _ScaffoldInfo(
        title: 'Report Card',
        parentRoute: '/admin/exams',
        isRoot: false,
      );
    }

    if (location.startsWith('/admin/exams/') && location != '/admin/exams') {
      return const _ScaffoldInfo(
        title: 'Exam Details',
        parentRoute: '/admin/exams',
        isRoot: false,
      );
    }

    // ----------------------------------------------------------
    // ATTENDANCE
    // ----------------------------------------------------------

    if (location == '/admin/attendance/teachers') {
      return const _ScaffoldInfo(
        title: 'Teacher Attendance',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    if (location == '/admin/attendance/substitutes') {
      return const _ScaffoldInfo(
        title: 'Substitute Teachers',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    if (location == '/admin/attendance/daily') {
      return const _ScaffoldInfo(
        title: 'Daily Attendance',
        parentRoute: '/admin/attendance',
        isRoot: false,
      );
    }

    if (location == '/admin/attendance/monthly') {
      return const _ScaffoldInfo(
        title: 'Monthly Attendance',
        parentRoute: '/admin/attendance',
        isRoot: false,
      );
    }

    if (location == '/admin/attendance/corrections') {
      return const _ScaffoldInfo(
        title: 'Attendance Corrections',
        parentRoute: '/admin/attendance',
        isRoot: false,
      );
    }

    // ----------------------------------------------------------
    // FEES
    // ----------------------------------------------------------

    if (location == '/admin/fees/assign') {
      return const _ScaffoldInfo(
        title: 'Assign Fees',
        parentRoute: '/admin/fees',
        isRoot: false,
      );
    }

    if (location == '/admin/fees/list') {
      return const _ScaffoldInfo(
        title: 'All Fees',
        parentRoute: '/admin/fees',
        isRoot: false,
      );
    }

    if (location == '/admin/fees/analytics') {
      return const _ScaffoldInfo(
        title: 'Fee Analytics',
        parentRoute: '/admin/fees',
        isRoot: false,
      );
    }

    if (location == '/admin/fees/verification') {
      return const _ScaffoldInfo(
        title: 'Payment Verification',
        parentRoute: '/admin/fees',
        isRoot: false,
      );
    }

    if (location == '/admin/fees/transactions') {
      return const _ScaffoldInfo(
        title: 'Date-wise Transaction Report',
        parentRoute: '/admin/fees',
        isRoot: false,
      );
    }

    if (location.startsWith('/admin/fees/') && location != '/admin/fees') {
      return const _ScaffoldInfo(
        title: 'Fee Receipts',
        parentRoute: '/admin/fees',
        isRoot: false,
      );
    }

    // ----------------------------------------------------------
    // TEACHER PERFORMANCE
    // ----------------------------------------------------------

    if (location == '/admin/teacher-performance/class-results') {
      return const _ScaffoldInfo(
        title: 'Class Results',
        parentRoute: '/admin/teacher-performance',
        isRoot: false,
      );
    }

    if (location == '/admin/teacher-performance/monthly') {
      return const _ScaffoldInfo(
        title: 'Monthly Performance',
        parentRoute: '/admin/teacher-performance',
        isRoot: false,
      );
    }

    if (location.startsWith('/admin/teacher-performance/') &&
        location != '/admin/teacher-performance') {
      return const _ScaffoldInfo(
        title: 'Teacher Performance',
        parentRoute: '/admin/teacher-performance',
        isRoot: false,
      );
    }

    // ----------------------------------------------------------
    // CAMPUS FEED
    // ----------------------------------------------------------

    if (location == '/admin/feed') {
      return const _ScaffoldInfo(
        title: 'Campus Feed Admin',
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    if (location == '/admin/feed/posts') {
      return const _ScaffoldInfo(
        title: 'All Posts',
        parentRoute: '/admin/feed',
        isRoot: false,
      );
    }

    if (location == '/admin/feed/approval') {
      return const _ScaffoldInfo(
        title: 'Approval Queue',
        parentRoute: '/admin/feed',
        isRoot: false,
      );
    }

    if (location == '/admin/feed/reports') {
      return const _ScaffoldInfo(
        title: 'Reported Posts',
        parentRoute: '/admin/feed',
        isRoot: false,
      );
    }

    if (location == '/admin/feed/comments') {
      return const _ScaffoldInfo(
        title: 'Comments',
        parentRoute: '/admin/feed',
        isRoot: false,
      );
    }

    if (location == '/admin/feed/notify') {
      return const _ScaffoldInfo(
        title: 'Send Notification',
        parentRoute: '/admin/feed',
        isRoot: false,
      );
    }

    // ----------------------------------------------------------
    // ACCOUNT
    // ----------------------------------------------------------

    if (location == '/admin/account/institution') {
      return const _ScaffoldInfo(
        title: 'Institution Profile',
        parentRoute: '/admin/account',
        isRoot: false,
      );
    }

    if (location == '/admin/account/request-modules') {
      return const _ScaffoldInfo(
        title: 'Request Modules',
        parentRoute: '/admin/account',
        isRoot: false,
      );
    }

    if (location == '/admin/account/academic-year') {
      return const _ScaffoldInfo(
        title: 'Academic Year',
        parentRoute: '/admin/account',
        isRoot: false,
      );
    }

    if (location == '/admin/account/users') {
      return const _ScaffoldInfo(
        title: 'User Management',
        parentRoute: '/admin/account',
        isRoot: false,
      );
    }

    if (location == '/admin/account/audit-log') {
      return const _ScaffoldInfo(
        title: 'Audit Log',
        parentRoute: '/admin/account',
        isRoot: false,
      );
    }

    if (location == '/admin/account/notifications') {
      return const _ScaffoldInfo(
        title: 'Notifications',
        parentRoute: '/admin/account',
        isRoot: false,
      );
    }

    // ----------------------------------------------------------
    // ROOT NAVIGATION
    // ----------------------------------------------------------

    final nav = adminNavFor(location);

    if (nav != null) {
      return _ScaffoldInfo(
        title: nav.label,
        parentRoute: '/admin/home',
        isRoot: true,
      );
    }

    // ----------------------------------------------------------
    // DEFAULT
    // ----------------------------------------------------------

    return const _ScaffoldInfo(
      title: 'Admin',
      parentRoute: '/admin/home',
      isRoot: true,
    );
  }
}

// ============================================================
// SCAFFOLD INFORMATION
// ============================================================

class _ScaffoldInfo {
  final String title;
  final String parentRoute;
  final bool isRoot;

  const _ScaffoldInfo({
    required this.title,
    required this.parentRoute,
    required this.isRoot,
  });
}
