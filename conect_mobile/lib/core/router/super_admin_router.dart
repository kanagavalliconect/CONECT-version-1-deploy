import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/admin/presentation/pages/feed_admin/feed_admin_home_page.dart';
// â”€â”€â”€ Super Admin Shell â”€â”€â”€
import '../../features/admin/presentation/layouts/super_admin_shell.dart';
import '../../features/admin/presentation/pages/super_admin/moderation_platform_page.dart';
// â”€â”€â”€ Super Admin Pages â”€â”€â”€
import '../../features/admin/presentation/pages/super_admin_dashboard_page.dart';
import '../../features/admin/presentation/pages/super_admin_college_dashboard_page.dart';
import '../../features/admin/presentation/pages/super_admin/institution_management_page.dart';
import '../../features/admin/presentation/pages/super_admin/institution_detail_page.dart';
import '../../features/admin/presentation/pages/super_admin/platform_users_page.dart';
import '../../features/admin/presentation/pages/super_admin/reports_analytics_page.dart';
import '../../features/admin/presentation/pages/super_admin/audit_logs_page.dart';
import '../../shared/widgets/super_admin/theme_library_page.dart';
import '../../features/admin/presentation/pages/super_admin/announcements_page.dart';
import '../../features/admin/presentation/pages/super_admin/platform_settings_page.dart';
import '../../features/admin/presentation/pages/super_admin/super_admin_create_post_page.dart';
// â”€â”€â”€ Manager Management â”€â”€â”€
import '../../features/admin/presentation/pages/super_admin/managers_list_page.dart';
import '../../features/admin/presentation/pages/super_admin/add_manager_page.dart';
import '../../features/admin/presentation/pages/super_admin/edit_manager_page.dart';
import '../../features/admin/presentation/pages/super_admin/manager_profile_page.dart';
import '../../features/admin/presentation/pages/super_admin/manager_activity_page.dart';
import '../../features/admin/presentation/pages/super_admin/assign_institution_page.dart';
import '../../features/admin/presentation/pages/super_admin/manage_permissions_page.dart';
import '../../features/admin/presentation/pages/super_admin/managers_reports_page.dart';
import '../../features/admin/presentation/pages/super_admin/all_assignments_page.dart';
import '../../features/admin/presentation/pages/super_admin/all_permissions_page.dart';
// 👇 ADD THESE IMPORTS 👇
import '../../features/feeds/presentation/pages/feed_page.dart';
import '../../features/events/presentation/pages/events_page.dart';
import '../../features/careers/presentation/pages/careers_page.dart';
// â”€â”€â”€ Reused Admin Pages â”€â”€â”€
import '../../features/admin/presentation/pages/admin_management_page.dart';
import '../../features/admin/presentation/pages/theme_management_page.dart';
import '../../features/admin/presentation/pages/manage_modules_page.dart';
import '../../features/admin/presentation/pages/add_institution_page.dart';
import '../../features/admin/presentation/pages/schools_list_page.dart';
import '../../features/admin/presentation/pages/create_job_page.dart';
import '../../features/admin/presentation/pages/admin_create_event_page.dart';
import '../../features/admin/presentation/pages/admin_create_post_page.dart';
import '../../features/admin/presentation/pages/super_admin/super_admin_events_page.dart';
import '../../features/admin/presentation/pages/super_admin/super_admin_careers_page.dart';
import '../../features/admin/presentation/pages/super_admin/super_admin_saved_posts_page.dart';
// â”€â”€â”€ Colleges â”€â”€â”€
import '../../features/colleges/presentation/pages/all_colleges_page.dart';
import '../../features/colleges/presentation/pages/add_college_page.dart';
import '../../features/colleges/presentation/pages/college_detail_page.dart';
import '../../features/colleges/presentation/pages/college_modules_page.dart';
import '../../features/colleges/presentation/pages/college_admins_page.dart';
import '../../features/admin/presentation/pages/super_admin/content_moderation_page.dart';
import '../../features/admin/presentation/pages/super_admin/subscription_plan_management_page.dart';

final superAdminRoutes = ShellRoute(
  builder: (_, __, child) => SuperAdminShell(child: child),
  routes: [
    // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
    // 1. CORE PLATFORM PAGES
    // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
    GoRoute(
        path: '/admin/dashboard',
        builder: (_, __) => const SuperAdminDashboardPage()),
    GoRoute(
      path: '/admin/college-dashboard',
      builder: (_, __) => const SuperAdminCollegeDashboardPage(),
    ),
    GoRoute(
        path: '/admin/modules',
        builder: (_, __) => const AdminManagementPage(initialTab: 0)),
    GoRoute(
        path: '/admin/subscriptions',
        builder: (_, __) => const SubscriptionPlanManagementPage()),
    GoRoute(
        path: '/admin/payments',
        builder: (_, __) => const AdminManagementPage(initialTab: 1)),
    GoRoute(
        path: '/admin/users', builder: (_, __) => const PlatformUsersPage()),
    GoRoute(
        path: '/admin/reports',
        builder: (_, __) => const ReportsAnalyticsPage()),
    GoRoute(
        path: '/admin/themes', builder: (_, __) => const ThemeLibraryPage()),
    
    GoRoute(
        path: '/admin/audit-logs', builder: (_, __) => const AuditLogsPage()),
    GoRoute(
        path: '/admin/settings',
        builder: (_, __) => const PlatformSettingsPage()),
    GoRoute(
        path: '/admin/super/create-post',
        builder: (_, __) => const SuperAdminCreatePostPage()),
    GoRoute(
        path: '/admin/super/content-moderation',
        builder: (_, __) => const ContentModerationPage()),
    // 👇 ADD THESE ROUTES INSIDE superAdminRoutes 👇
    GoRoute(path: '/admin/super/feed', builder: (_, __) => const FeedPage()),
    GoRoute(
        path: '/admin/super/events', builder: (_, __) => const EventsPage()),
    GoRoute(
        path: '/admin/super/careers', builder: (_, __) => const CareersPage()),
    GoRoute(
        path: '/admin/super/saved-posts',
        builder: (_, __) => const SuperAdminSavedPostsPage()),

    // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
    // 2. INSTITUTION MANAGEMENT
    // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
    GoRoute(
      path: '/admin/institutions',
      builder: (_, __) => const InstitutionManagementPage(),
      routes: [
        GoRoute(path: 'create', builder: (_, __) => const AddInstitutionPage()),
        GoRoute(
          path: ':id',
          builder: (_, s) => SuperAdminInstitutionDetailPage(
              institutionId: s.pathParameters['id']!),
          routes: [
            GoRoute(
                path: 'theme',
                builder: (_, s) =>
                    ThemeManagementPage(schoolId: s.pathParameters['id']!)),
            GoRoute(
                path: 'modules',
                builder: (_, s) =>
                    ManageModulesPage(schoolId: s.pathParameters['id']!)),
          ],
        ),
      ],
    ),

    // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
    // 3. MANAGER MANAGEMENT (All routes properly nested)
    // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
    GoRoute(
      path: '/admin/managers',
      builder: (_, __) => const ManagersListPage(),
      routes: [
        // Static sub-routes MUST come before :id
        GoRoute(path: 'create', builder: (_, __) => const AddManagerPage()),
        GoRoute(
            path: 'assignments',
            builder: (_, __) => const AllAssignmentsPage()),
        GoRoute(
            path: 'permissions',
            builder: (_, __) => const AllPermissionsPage()),
        GoRoute(
            path: 'reports', builder: (_, __) => const ManagersReportsPage()),
        // Dynamic :id route
        GoRoute(
          path: ':id',
          builder: (_, s) =>
              ManagerProfilePage(managerId: s.pathParameters['id']!),
          routes: [
            GoRoute(
                path: 'edit',
                builder: (_, s) =>
                    EditManagerPage(managerId: s.pathParameters['id']!)),
            GoRoute(
                path: 'assign',
                builder: (_, s) =>
                    AssignInstitutionPage(managerId: s.pathParameters['id']!)),
            GoRoute(
                path: 'permissions',
                builder: (_, s) =>
                    ManagePermissionsPage(managerId: s.pathParameters['id']!)),
            GoRoute(
                path: 'activity',
                builder: (_, s) =>
                    ManagerActivityPage(managerId: s.pathParameters['id']!)),
          ],
        ),
      ],
    ),

    // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
    // 4. LEGACY SCHOOL ROUTES
    // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
    GoRoute(
        path: '/admin/schools', builder: (_, __) => const SchoolsListPage()),
    GoRoute(
        path: '/admin/schools/create',
        builder: (_, __) => const AddInstitutionPage()),
    GoRoute(
      path: '/admin/schools/:id',
      builder: (_, s) => SuperAdminInstitutionDetailPage(
          institutionId: s.pathParameters['id']!),
    ),
    GoRoute(
        path: '/admin/schools/:id/theme',
        builder: (_, s) =>
            ThemeManagementPage(schoolId: s.pathParameters['id']!)),
    GoRoute(
        path: '/admin/schools/:id/modules',
        builder: (_, s) =>
            ManageModulesPage(schoolId: s.pathParameters['id']!)),
    GoRoute(
        path: '/admin/super/feed-admin',
        builder: (_, __) => const FeedAdminHomePage(platformWide: true)),

    // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
    // 5. COLLEGES
    // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
    GoRoute(
        path: '/admin/colleges', builder: (_, __) => const AllCollegesPage()),
    GoRoute(
        path: '/admin/colleges/create',
        builder: (_, __) => const AddCollegePage()),
    GoRoute(
        path: '/admin/colleges/admins',
        builder: (_, __) => const CollegeAdminsListPage()),
    GoRoute(
        path: '/admin/colleges/modules',
        builder: (_, __) => const CollegeModulesCatalogPage()),
    GoRoute(
        path: '/admin/colleges/:id',
        builder: (_, s) =>
            CollegeDetailPage(collegeId: s.pathParameters['id']!)),
    GoRoute(
        path: '/admin/colleges/:id/modules',
        builder: (_, s) =>
            CollegeModulesPage(collegeId: s.pathParameters['id']!)),
    GoRoute(
        path: '/admin/colleges/:id/admins',
        builder: (_, s) =>
            CollegeAdminsPage(collegeId: s.pathParameters['id']!)),
    GoRoute(
        path: '/admin/super/moderation',
        builder: (_, __) => const ModerationPlatformPage()),

    // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
    // 6. QUICK ACTIONS
    // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
    GoRoute(
        path: '/admin/reports',
        builder: (_, __) => const ReportsAnalyticsPage()),
    GoRoute(
        path: '/admin/super/jobs/create',
        builder: (_, __) => const AdminCreateJobPage()),
    GoRoute(
        path: '/admin/super/events/create',
        builder: (_, __) => const AdminCreateEventPage()),
    GoRoute(
        path: '/admin/super/feed/create',
        builder: (_, __) => const AdminCreatePostPage()),
  ],
);
