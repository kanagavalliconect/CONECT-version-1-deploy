import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
// ==========================================
// ABOUT SCHOOL
// ==========================================

// ==========================================
// ADMIN - EXAMS
// ==========================================

import '../../features/admin/presentation/pages/exams/admin_class_exam_review_page.dart';
import '../../features/admin/presentation/pages/exams/exams_list_page.dart';
import '../../features/admin/presentation/pages/exams/exam_form_page.dart';
import '../../features/admin/presentation/pages/exams/exam_detail_page.dart';
import '../../features/admin/presentation/pages/exams/exam_report_card_page.dart';
import '../../features/admin/presentation/pages/exams/exam_analytics_page.dart';

// ==========================================
// STUDENT
// ==========================================

import '../../features/student/presentation/pages/student_dashboard_page.dart';
import '../../features/student/presentation/pages/student_timetable_page.dart';
import '../../features/campus/presentation/pages/student_exams_page.dart';

// ==========================================
// ANNOUNCEMENTS
// ==========================================

import '../../features/admin/presentation/pages/announcements/announcements_page.dart';
import '../../features/announcements/presentation/pages/announcements_view_page.dart';

// ========================================
// ABOUT SCHOOL
// ========================================

// ==========================================
// ADMIN - ADMISSIONS
// ==========================================

import '../../features/admissions/presentation/admission_dashboard_page.dart';
import '../../features/admissions/presentation/admission_applications_page.dart';
import '../../features/admissions/presentation/admission_form_page.dart';
import '../../features/admissions/presentation/admission_details_page.dart';
import '../../features/admin/admissions/presentation/pages/admission_application_details_page.dart';
// ==========================================
// PARENT
// ==========================================

import '../../features/parent/presentation/pages/parent_dashboard_page.dart';
import '../../features/store/presentation/pages/store_page.dart';

// ==========================================
// TEACHER ATTENDANCE
// ==========================================

import '../../features/teacher_attendance/presentation/pages/teacher_attendance_page.dart';
import '../../features/teacher_attendance/presentation/pages/teacher_attendance_history_page.dart';
import '../../features/teacher_attendance/presentation/pages/teacher_self_attendance_page.dart';

// ==========================================
// DISCIPLINE
// ==========================================

import '../../features/discipline/presentation/pages/admin_discipline_reports_page.dart';
import '../../features/discipline/presentation/pages/my_discipline_reports_page.dart';
import '../../features/discipline/presentation/pages/teacher_discipline_report_page.dart';
import '../../features/about_school/presentation/pages/about_school_page.dart';
import '../../features/virtual_classroom/presentation/pages/virtual_classroom_page.dart';
import '../../features/virtual_classroom/presentation/pages/virtual_classroom_live_page.dart';
import '../../features/virtual_classroom/presentation/pages/virtual_classroom_waiting_page.dart';
// ==========================================
// TEACHER HOMEWORK AND CLASSES
// ==========================================

import '../../features/teacher/presentation/pages/class_teacher_exam_review_page.dart';
import '../../features/homework/presentation/pages/teacher_classes_page.dart';
import '../../features/homework/presentation/pages/teacher_homework_page.dart';
import '../../features/homework/presentation/pages/teacher_homework_reviews_page.dart';
import '../../features/homework/presentation/pages/teacher_subjects_page.dart';
import '../../features/homework/presentation/pages/teacher_timetable_page.dart';
import '../../features/homework/presentation/pages/teacher_class_students_page.dart';

// ==========================================
// ADMIN - FEES
// ==========================================

import '../../features/admin/presentation/pages/fees/fee_assignment_page.dart';
import '../../features/admin/presentation/pages/fee_installments_page.dart';
import '../../features/admin/presentation/pages/fees/fees_home_page.dart';
import '../../features/admin/presentation/pages/fees/fees_list_page.dart';
import '../../features/admin/presentation/pages/fees/fee_receipt_page.dart';
import '../../features/admin/presentation/pages/fees/fees_analytics_page.dart';
import '../../features/admin/presentation/pages/fees/fee_verification_page.dart';
import '../../features/admin/presentation/pages/fees/class_fee_detail_page.dart';
import '../../features/admin/presentation/pages/fees/transactions_report_page.dart';

// ==========================================
// ADMIN - STUDENTS
// ==========================================

import '../../features/admin/presentation/pages/students/bulk_import_students_page.dart';
import '../../features/admin/presentation/pages/students/students_list_page.dart';
import '../../features/admin/presentation/pages/students/student_form_page.dart';
import '../../features/admin/presentation/pages/students/student_profile_page.dart';
import '../../features/admin/presentation/pages/students/student_id_card_page.dart';

// ==========================================
// ADMIN - TEACHERS
// ==========================================

import '../../features/admin/presentation/pages/teachers/teachers_list_page.dart';
import '../../features/admin/presentation/pages/teachers/teacher_replacement_page.dart';
import '../../features/admin/presentation/pages/teachers/teacher_form_page.dart';
import '../../features/admin/presentation/pages/teachers/teacher_profile_page.dart';
import '../../features/admin/presentation/pages/teachers/teacher_id_card_page.dart';
import '../../features/admin/presentation/pages/teachers/bulk_import_teachers_page.dart';

// ==========================================
// ADMIN - ATTENDANCE AND SUBJECTS
// ==========================================

import '../../features/admin/presentation/pages/subjects/subject_management_page.dart';
import '../../features/admin/presentation/pages/attendance/attendance_home_page.dart';
import '../../features/admin/presentation/pages/attendance/teacher_attendance_dashboard_page.dart';
import '../../features/admin/presentation/pages/attendance/daily_attendance_page.dart';
import '../../features/admin/presentation/pages/attendance/monthly_attendance_page.dart';
import '../../features/admin/presentation/pages/attendance/attendance_corrections_page.dart';
import '../../features/admin/presentation/pages/attendance/class_attendance_detail_page.dart';
import '../../features/admin/presentation/pages/attendance/substitute_assignments_page.dart';

// ==========================================
// ADMIN - TEACHER PERFORMANCE
// ==========================================

import '../../features/admin/presentation/pages/teacher_performance/teacher_performance_home_page.dart';
import '../../features/admin/presentation/pages/teacher_performance/teacher_performance_detail_page.dart';
import '../../features/admin/presentation/pages/teacher_performance/class_result_analysis_page.dart';

// ==========================================
// ADMIN - FEED AND MODERATION
// ==========================================

import '../../features/admin/presentation/pages/super_admin/moderation_platform_page.dart';
import '../../features/admin/presentation/pages/feed_admin/moderation_dashboard_page.dart';
import '../../features/feedback/presentation/pages/school_feedback_page.dart';
import '../../features/school_hostel/presentation/school_hostel_page.dart';
import '../../features/school_leaves/presentation/school_leaves_page.dart';
import '../../features/task_management/presentation/task_management_page.dart';
import '../../features/learning_resources/presentation/previous_year_question_bank_page.dart';
import '../../features/credits/presentation/credits_page.dart';
import '../../features/scholarships/presentation/scholarships_page.dart';
import '../../features/gallery/presentation/school_gallery_page.dart';
import '../../features/gallery/presentation/gallery_album_page.dart';
import '../../features/gallery/presentation/gallery_upload_page.dart';
import '../../features/lost_found/presentation/school_lost_found_page.dart';
import '../../features/visitor_passes/presentation/visitor_passes_page.dart';
import '../../features/digital_forms/presentation/digital_forms_page.dart';
import '../../features/admin/presentation/pages/feed_admin/moderation_report_detail_page.dart';
import '../../features/admin/presentation/pages/feed_admin/feed_admin_home_page.dart';
import '../../features/admin/presentation/pages/feed_admin/feed_admin_posts_page.dart';
import '../../features/admin/presentation/pages/feed_admin/feed_admin_notification_page.dart';

// ==========================================
// ADMIN - SETTINGS
// ==========================================

import '../../features/admin/presentation/pages/settings/settings_home_page.dart';
import '../../features/admin/presentation/pages/settings/institution_profile_page.dart';
import '../../features/admin/presentation/pages/settings/academic_year_page.dart';
import '../../features/admin/presentation/pages/settings/user_management_page.dart';
import '../../features/admin/presentation/pages/settings/audit_log_page.dart';
import '../../features/admin/presentation/pages/settings/notification_preferences_page.dart';

// ==========================================
// ADMIN - OTHER
// ==========================================

import '../../features/admin/presentation/pages/admin_home_page.dart';
import '../../features/admin/presentation/pages/admin_analytics_page.dart';
import '../../features/admin/presentation/pages/timetable/timetable_page.dart';
import '../../features/admin/presentation/pages/charts_fullscreen_page.dart';
import '../../features/admin/presentation/pages/classes/classes_management_page.dart';
import '../../features/admin/presentation/pages/alerts_center_page.dart';
import '../../features/admin/presentation/pages/reports_centre_page.dart';

// ==========================================
// AUTHENTICATION
// ==========================================

import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/forgot_password_page.dart';
import '../../features/auth/presentation/pages/public_register_page.dart';

// ==========================================
// SHARED ADMIN
// ==========================================

import '../../shared/widgets/admin/admin_scaffold.dart';
import 'super_admin_router.dart';
import '../../features/profile/presentation/pages/profile_page.dart'
    as shared_profile;

// ==========================================
// CAMPUS
// ==========================================

import '../../features/campus/presentation/pages/homework_page.dart';
import '../../features/campus/presentation/pages/dashboard_page.dart';
import '../../features/campus/presentation/pages/fees_page.dart';
import '../../features/campus/presentation/pages/attendance_page.dart';
import '../../features/campus/presentation/pages/bus_tracking_page.dart';
import '../../features/campus/presentation/pages/report_card_page.dart';
import '../../features/campus/presentation/pages/digital_id_page.dart';
import '../../features/campus/presentation/pages/campus_twin_page.dart';
import '../../features/campus/presentation/pages/principal_radar_page.dart';

// ==========================================
// SOCIAL CHAT
// ==========================================

import '../../features/social_chat/presentation/pages/social_chat_home_page.dart';
import '../../features/social_chat/presentation/pages/social_user_search_page.dart';
import '../../features/social_chat/presentation/pages/social_conversation_page.dart';

// ==========================================
// SHELL
// ==========================================

import '../../features/shell/presentation/shell_page.dart';

// ==========================================
// FEEDS
// ==========================================

import '../../features/feeds/presentation/pages/feed_page.dart';
import '../../features/feeds/presentation/pages/create_post_page.dart';
import '../../features/feeds/presentation/pages/saved_posts_page.dart';
import '../../features/feeds/presentation/pages/shared_post_page.dart';

// ==========================================
// CAREERS
// ==========================================

import '../../features/careers/presentation/pages/careers_page.dart';
import '../../features/careers/presentation/pages/job_details_page.dart';
import '../../features/careers/presentation/pages/job_application_page.dart';
import '../../features/careers/presentation/pages/saved_jobs_page.dart';
import '../../features/admin/presentation/pages/admin_career_records_page.dart';
import '../../features/careers/presentation/pages/create_job_page.dart'
    show CreateJobPage;

// ==========================================
// EVENTS
// ==========================================

import '../../features/events/presentation/pages/events_page.dart';
import '../../features/events/presentation/pages/event_detail_page.dart';
import '../../features/events/presentation/pages/create_event_page.dart';

// ==========================================
// GAMES
// ==========================================

import '../../features/games/presentation/pages/games_page.dart';

// ==========================================
// CHAT
// ==========================================

import '../../features/chat/presentation/pages/chat_list_page.dart';
import '../../features/chat/presentation/pages/chat_detail_page.dart';

// ==========================================
// AI STUDIO
// ==========================================

import '../../features/ai_studio/presentation/pages/ai_studio_page.dart';

// ==========================================
// TEACHER EXAMS
// ==========================================

import '../../features/teacher_exams/presentation/pages/teacher_exams_page.dart';
import '../../features/teacher_exams/presentation/pages/teacher_exam_detail_page.dart';

// ==========================================
// TEACHER
// ==========================================

import '../../features/teacher/presentation/pages/teacher_dashboard_page.dart';
import '../../features/teacher/presentation/pages/teacher_settings_page.dart';
import '../../features/teacher/presentation/pages/teacher_profile_page.dart'
    as teacher_profile;
import '../../features/teacher_attendance/presentation/pages/teacher_substitute_attendance_page.dart';
import '../../features/lesson_plans/presentation/lesson_plans_page.dart';

String? _requiredSchoolModuleForPath(String path) {
  if (path == '/tasks' || path.startsWith('/tasks/')) {
    return 'task_management';
  }
  if (path == '/events' || path.startsWith('/events/')) return 'events';
  if (path == '/games' || path.startsWith('/games/')) return 'games';
  if (path == '/feeds' || path.startsWith('/feeds/')) return 'feed';
  if (path == '/careers' || path.startsWith('/careers/')) return 'careers';
  if (path == '/chat' ||
      path.startsWith('/chat/') ||
      path == '/social-chat' ||
      path.startsWith('/social-chat/')) {
    return 'chat';
  }
  if (path == '/admin/store' ||
      path == '/parent/store' ||
      path == '/student/store' ||
      path == '/teacher/store') {
    return 'school_store';
  }
  if (path == '/admin/admissions' || path.startsWith('/admin/admissions/')) {
    return 'admission_crm';
  }
  if (path == '/bus' || path.startsWith('/bus/')) return 'transport';
  if (path == '/admin/fees/verification') return 'online_payment';
  if (path == '/admin/fees' ||
      path.startsWith('/admin/fees/') ||
      path == '/fees') {
    return 'fees';
  }
  if (path == '/admin/attendance' ||
      path.startsWith('/admin/attendance/') ||
      path == '/teacher/attendance' ||
      path.startsWith('/teacher/attendance/') ||
      path == '/teacher/my-attendance' ||
      path == '/teacher/substitute-attendance' ||
      path == '/attendance') {
    return 'attendance';
  }
  if (path == '/admin/homework' ||
      path.startsWith('/admin/homework/') ||
      path == '/teacher/homework' ||
      path.startsWith('/teacher/homework/') ||
      path == '/homework') {
    return 'homework';
  }
  if (path == '/admin/timetable' ||
      path == '/teacher/timetable' ||
      path == '/student/timetable') {
    return 'timetable';
  }
  if (path == '/admin/exams' ||
      path.startsWith('/admin/exams/') ||
      path == '/admin/exam-review' ||
      path.startsWith('/admin/exam-review/') ||
      path == '/teacher/exams' ||
      path.startsWith('/teacher/exams/') ||
      path == '/student/exams') {
    return 'exam_results';
  }
  if (path == '/report-card' || path == '/parent/report-card') {
    return 'report_card';
  }
  if (path == '/admin/discipline' ||
      path == '/teacher/discipline' ||
      path == '/student/discipline' ||
      path == '/parent/discipline') {
    return 'discipline';
  }
  if (path == '/admin/teachers' ||
      path.startsWith('/admin/teachers/') ||
      path == '/admin/teacher-performance') {
    return 'employee_manager';
  }
  return null;
}

// ==========================================
// ROUTER PROVIDER
// ==========================================

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',

    // ==========================================
    // ROLE-BASED ROUTING
    // ==========================================

    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final user = authState.user;
      final path = state.uri.path;

      // ------------------------------------------
      // NOT LOGGED IN
      // ------------------------------------------

      if (user == null) {
        const publicRoutes = [
          '/splash',
          '/login',
          '/forgot',
          '/public-register',
        ];

        if (!publicRoutes.contains(path)) {
          return Uri(
            path: '/login',
            queryParameters: {'redirect': state.uri.toString()},
          ).toString();
        }

        return null;
      }

      final role = user.role.toUpperCase();

      if ((path == '/tasks' || path.startsWith('/tasks/')) &&
          !['ADMIN', 'TEACHER', 'STUDENT', 'PARENT', 'STAFF'].contains(role)) {
        return '/campus';
      }

      if (path.startsWith('/feedback') &&
          !['ADMIN', 'SUPER_ADMIN', 'TEACHER', 'STUDENT', 'PARENT']
              .contains(role)) {
        return '/campus';
      }
      if (path.startsWith('/hostel') &&
          !['ADMIN', 'TEACHER', 'STUDENT', 'PARENT'].contains(role)) {
        return '/campus';
      }
      if ((path == '/leaves' || path.startsWith('/leaves/')) &&
          !['ADMIN', 'TEACHER', 'STUDENT', 'PARENT', 'STAFF'].contains(role)) {
        return '/campus';
      }
      if (path == '/gallery' || path.startsWith('/gallery/')) {
        if (!['ADMIN', 'TEACHER', 'STUDENT', 'PARENT'].contains(role)) {
          return '/campus';
        }
      }
      if ((path == '/lost-found' || path.startsWith('/lost-found/')) &&
          !['ADMIN', 'SUPER_ADMIN', 'TEACHER', 'STUDENT', 'PARENT']
              .contains(role)) {
        return '/campus';
      }
      if (path.startsWith('/virtual-classroom') &&
          !['ADMIN', 'SUPER_ADMIN', 'TEACHER', 'STUDENT', 'PARENT']
              .contains(role)) {
        return '/campus';
      }
      if (path.startsWith('/scholarships') &&
          !['ADMIN', 'TEACHER', 'STUDENT', 'PARENT'].contains(role)) {
        return '/campus';
      }
      if ((path == '/visitor-passes' || path.startsWith('/visitor-passes/')) &&
          !['ADMIN', 'SUPER_ADMIN', 'TEACHER', 'STUDENT', 'PARENT', 'STAFF']
              .contains(role)) {
        return '/campus';
      }

      // Lesson planning is implemented for School roles only. Keep all
      // College accounts out of these new School screens.
      if (path.startsWith('/admin/lesson-plans') &&
          !['ADMIN', 'SUPER_ADMIN'].contains(role)) return '/admin/home';
      if (path.startsWith('/teacher/lesson-plans') && role != 'TEACHER')
        return '/teacher/dashboard';
      if (path.startsWith('/student/lesson-plans') && role != 'STUDENT')
        return '/student/dashboard';
      if (path.startsWith('/parent/lesson-plans') && role != 'PARENT')
        return '/parent/dashboard';
      if (path.startsWith('/admin/learning') && role != 'ADMIN')
        return '/admin/home';
      if (path.startsWith('/teacher/learning') && role != 'TEACHER')
        return '/teacher/dashboard';
      if (path.startsWith('/student/learning') && role != 'STUDENT')
        return '/student/dashboard';
      if (path.startsWith('/parent/learning') && role != 'PARENT')
        return '/parent/dashboard';
      if (path == '/credits' &&
          !['ADMIN', 'TEACHER', 'STUDENT', 'PARENT'].contains(role))
        return '/campus';

      // ABOUT SCHOOL — ADMIN, TEACHER AND STUDENT ONLY
      if (path == '/about-school' &&
          !['ADMIN', 'TEACHER', 'STUDENT'].contains(role)) {
        switch (role) {
          case 'SUPER_ADMIN':
            return '/admin/dashboard';
          case 'PARENT':
            return '/parent/dashboard';
          case 'COLLEGE_ADMIN':
            return '/admin/home';
          case 'COLLEGE_FACULTY':
          case 'COLLEGE_STUDENT':
          case 'STAFF':
            return '/campus';
          case 'PUBLIC':
          case 'GUEST':
            return '/feeds';
          default:
            return '/login';
        }
      }

      // ==========================================
// ADMISSION MANAGEMENT - ADMIN ONLY
// ==========================================

// ADMISSION MANAGEMENT - ADMIN ONLY
      if (path.startsWith('/admin/admissions') &&
          role != 'ADMIN' &&
          role != 'COLLEGE_ADMIN') {
        switch (role) {
          case 'SUPER_ADMIN':
            return '/admin/dashboard';
          case 'PARENT':
            return '/parent/dashboard';
          case 'TEACHER':
            return '/teacher/dashboard';
          case 'STUDENT':
          case 'COLLEGE_STUDENT':
            return '/student/dashboard';
          default:
            return '/login';
        }
      }

      const authenticationRoutes = {
        '/splash',
        '/login',
        '/forgot',
        '/public-register',
      };
      if (authenticationRoutes.contains(path)) return null;
      if (role == 'SUPER_ADMIN' && path == '/admin/announcements') {
        return '/admin/dashboard';
      }

      bool matchesAny(List<String> roots) => roots.any(
            (root) => path == root || path.startsWith('$root/'),
          );

      const sharedRoutes = [
        // Feedback has its own role and school scoped backend guards above.
        // Include it here as well so the final allowlist check does not send
        // valid school users back to their dashboard.
        '/feedback',
        '/hostel',
        '/leaves',
        '/gallery',
        '/lost-found',
        '/visitor-passes',
        '/virtual-classroom',
        '/scholarships',
        '/credits',
        '/tasks',
        '/feeds',
        '/careers',
        '/events',
        '/games',
        '/saved',
        '/profile',
        '/posts',
        '/social-chat',
      ];

      final List<String> allowedRoutes;
      final String fallbackRoute;
      switch (role) {
        case 'SUPER_ADMIN':
          allowedRoutes = [...sharedRoutes, '/admin', '/campus', '/chat'];
          fallbackRoute = '/admin/dashboard';
          break;
        case 'ADMIN':
        case 'COLLEGE_ADMIN':
          allowedRoutes = [
            ...sharedRoutes,
            '/admin',
            '/campus',
            '/bus',
            '/chat',
            '/announcements',
            '/about-school',
          ];
          fallbackRoute = '/admin/home';
          break;
        case 'PARENT':
          allowedRoutes = [
            ...sharedRoutes,
            '/parent',
            '/campus',
            '/homework',
            '/report-card',
            '/fees',
            '/attendance',
            '/bus',
            '/digital-id',
            '/chat',
            '/announcements',
          ];
          fallbackRoute = '/parent/dashboard';
          break;
        case 'STUDENT':
        case 'COLLEGE_STUDENT':
          allowedRoutes = [
            ...sharedRoutes,
            '/student',
            '/campus',
            '/homework',
            '/report-card',
            '/fees',
            '/attendance',
            '/bus',
            '/digital-id',
            '/chat',
            '/announcements',
            '/about-school',
          ];
          fallbackRoute = '/student/dashboard';
          break;
        case 'TEACHER':
          allowedRoutes = [
            ...sharedRoutes,
            '/teacher',
            '/campus',
            '/chat',
            '/announcements',
            '/about-school',
            '/digital-id',
          ];
          fallbackRoute = '/teacher/dashboard';
          break;
        case 'COLLEGE_FACULTY':
        case 'STAFF':
          allowedRoutes = [
            ...sharedRoutes,
            '/campus',
            '/chat',
            '/announcements',
            '/digital-id',
          ];
          fallbackRoute = '/campus';
          break;
        case 'PUBLIC':
        case 'GUEST':
          allowedRoutes = [...sharedRoutes, '/announcements'];
          fallbackRoute = '/feeds';
          break;
        default:
          return '/login';
      }

      // Platform-only routes are never available to institution admins.
      const platformAdminRoutes = [
        '/admin/super',
        '/admin/college-dashboard',
        '/admin/institutions',
        '/admin/managers',
        '/admin/schools',
        '/admin/colleges',
        '/admin/users',
        '/admin/modules',
        '/admin/subscriptions',
        '/admin/payments',
        '/admin/reports',
        '/admin/themes',
        '/admin/audit-logs',
        '/admin/settings',
      ];
      if (matchesAny(platformAdminRoutes) && role != 'SUPER_ADMIN') {
        return fallbackRoute;
      }

      if (path == '/careers/create' &&
          !['ADMIN', 'COLLEGE_ADMIN', 'SUPER_ADMIN'].contains(role)) {
        return fallbackRoute;
      }
      if (path == '/events/create' &&
          !['ADMIN', 'COLLEGE_ADMIN', 'SUPER_ADMIN'].contains(role)) {
        return fallbackRoute;
      }

      final requiredModule = _requiredSchoolModuleForPath(path);
      if (requiredModule != null &&
          role != 'SUPER_ADMIN' &&
          !role.startsWith('COLLEGE_') &&
          role != 'PUBLIC' &&
          role != 'GUEST') {
        final moduleKey = requiredModule.toLowerCase();
        final isDisabled = user.disabledModules
            .map((module) => module.toLowerCase())
            .contains(moduleKey);
        final isEnabled = user.modules
                .map((module) => module.toLowerCase())
                .contains(moduleKey) ||
            user.modules.contains('*');
        final legacyDefaultEnabled = const {
          'fees',
          'chat',
          'feed',
          'careers',
          'task_management',
        }.contains(moduleKey);
        if (isDisabled || (!isEnabled && !legacyDefaultEnabled)) {
          return fallbackRoute;
        }
      }

      if (!matchesAny(allowedRoutes)) return fallbackRoute;
      return null;
    },

    // ==========================================
    // APPLICATION ROUTES
    // ==========================================

    routes: [
      // ========================================
      // SUPER ADMIN ROUTES
      // ========================================

      superAdminRoutes,

      // ========================================
      // INSTITUTION ANNOUNCEMENTS - RECEIVING
      // ========================================

      GoRoute(
        path: '/announcements',
        name: 'announcements',
        builder: (_, __) => const AnnouncementsViewPage(),
      ),

      // ========================================
// ABOUT SCHOOL
// ========================================

      GoRoute(
        path: '/about-school',
        name: 'about-school',
        builder: (_, __) => const AboutSchoolPage(),
      ),

      // ========================================
      // ADMIN ROUTES
      // ========================================

      ShellRoute(
        builder: (_, __, child) {
          return AdminScaffold(child: child);
        },
        routes: [
          GoRoute(
            path: '/admin/alerts',
            builder: (_, __) => const AlertsCenterPage(),
          ),
          GoRoute(
            path: '/admin/reports-centre',
            builder: (_, __) => const ReportsCentrePage(),
          ),
          // ====================================
          // ADMIN ANNOUNCEMENTS
          // ====================================

          GoRoute(
            path: '/admin/announcements',
            name: 'admin-announcements',
            builder: (_, __) => const AnnouncementsPage(),
          ),

          // ====================================
          // SUBJECT MANAGEMENT
          // ====================================

          GoRoute(
            path: '/admin/subjects',
            builder: (_, __) => const SubjectManagementPage(),
          ),

          GoRoute(
            path: '/admin/discipline',
            builder: (_, __) => const AdminDisciplineReportsPage(),
          ),

          // ====================================
          // CLASS EXAM REVIEW
          // ====================================

          GoRoute(
            path: '/admin/exam-review',
            builder: (_, __) => const AdminClassExamReviewPage(),
            routes: [
              GoRoute(
                path: ':examId',
                builder: (_, state) => AdminExamReviewDetailPage(
                  examId: state.pathParameters['examId']!,
                ),
              ),
            ],
          ),

          // ====================================
          // ADMIN HOMEWORK
          // ====================================

          GoRoute(
            path: '/admin/homework',
            builder: (_, __) => const HomeworkPage(),
          ),

          GoRoute(
            path: '/admin/lesson-plans',
            builder: (_, __) => const LessonPlansPage(),
          ),
          GoRoute(
              path: '/admin/learning',
              builder: (_, __) =>
                  const PreviousYearQuestionBankPage(role: 'ADMIN')),

          // ====================================
          // ADMIN TIMETABLE
          // ====================================

          GoRoute(
            path: '/admin/timetable',
            builder: (_, __) => const TimetablePage(),
          ),

          // ====================================
          // ADMIN HOME
          // ====================================

          GoRoute(
            path: '/admin/home',
            builder: (_, __) => const AdminHomePage(),
          ),

          GoRoute(
            path: '/admin/store',
            builder: (_, __) => const StorePage(role: 'ADMIN'),
          ),

          // ====================================
          GoRoute(
            path: '/admin/career-applications',
            builder: (_, __) => const AdminCareerRecordsPage(savedJobs: false),
          ),
          GoRoute(
            path: '/admin/career-saved',
            builder: (_, __) => const AdminCareerRecordsPage(savedJobs: true),
          ),
// STUDENTS
          // ====================================

          // ====================================
// ADMISSION MANAGEMENT
// ====================================

          GoRoute(
            path: '/admin/admissions',
            name: 'admission-dashboard',
            builder: (_, __) => const AdmissionDashboardPage(),
            routes: [
              GoRoute(
                path: 'applications',
                name: 'admission-applications',
                builder: (_, __) => const AdmissionApplicationsPage(),
                routes: [
                  GoRoute(
                    path: ':id',
                    name: 'admission-application-details',
                    builder: (_, state) => AdmissionApplicationDetailsPage(
                      applicationId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'form',
                name: 'admission-form',
                builder: (_, __) => const AdmissionFormPage(),
              ),
              GoRoute(
                path: ':id',
                name: 'admission-details',
                builder: (_, state) => AdmissionDetailsPage(
                  admissionId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),

          GoRoute(
            path: '/admin/students',
            builder: (_, __) => const StudentsListPage(),
            routes: [
              GoRoute(
                path: 'create',
                builder: (_, __) => const StudentFormPage(),
              ),
              GoRoute(
                path: 'bulk-import',
                builder: (_, __) => const BulkImportStudentsPage(),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) => StudentProfilePage(
                  studentId: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, state) => StudentFormPage(
                      studentId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'id-card',
                    builder: (_, state) => StudentIdCardPage(
                      studentId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // ====================================
          // TEACHERS
          // ====================================

          GoRoute(
            path: '/admin/teachers',
            builder: (_, __) => const TeachersListPage(),
            routes: [
              GoRoute(
                path: 'replacement',
                builder: (_, __) => const TeacherReplacementPage(),
              ),
              GoRoute(
                path: 'create',
                builder: (_, __) => const TeacherFormPage(),
              ),
              GoRoute(
                path: 'bulk-import',
                builder: (_, __) => const BulkImportTeachersPage(),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) => TeacherProfilePage(
                  teacherId: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, state) => TeacherFormPage(
                      teacherId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'id-card',
                    builder: (_, state) => TeacherIdCardPage(
                      teacherId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // ====================================
          // FEES
          // ====================================

          GoRoute(
            path: '/admin/fees',
            builder: (_, __) => const FeesHomePage(),
            routes: [
              GoRoute(
                path: 'assign',
                builder: (_, __) => const FeeAssignmentPage(),
              ),
              GoRoute(
                path: 'list',
                builder: (_, __) => const FeesListPage(),
              ),
              GoRoute(
                path: 'analytics',
                builder: (_, __) => const FeesAnalyticsPage(),
              ),
              GoRoute(
                path: 'transactions',
                builder: (_, __) => const TransactionsReportPage(),
              ),
              GoRoute(
                path: 'verification',
                builder: (_, __) => const FeeVerificationPage(),
              ),
              GoRoute(
                path: 'by-class/:classRoomId',
                builder: (_, state) => ClassFeeDetailPage(
                  classRoomId: state.pathParameters['classRoomId']!,
                  className: state.uri.queryParameters['label'] ?? 'Class',
                ),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) => FeeReceiptPage(
                  feeId: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'installments',
                    builder: (_, state) => FeeInstallmentsPage(
                      feeId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // ====================================
          // ATTENDANCE
          // ====================================

          GoRoute(
            path: '/admin/attendance',
            builder: (_, __) => const AttendanceHomePage(),
            routes: [
              GoRoute(
                path: 'teachers',
                builder: (_, __) => const TeacherAttendanceDashboardPage(),
              ),
              GoRoute(
                path: 'daily',
                builder: (_, state) => DailyAttendancePage(
                  initialClassRoomId: state.uri.queryParameters['classRoomId'],
                ),
              ),
              GoRoute(
                path: 'monthly',
                builder: (_, __) => const MonthlyAttendancePage(),
              ),
              GoRoute(
                path: 'corrections',
                builder: (_, __) => const AttendanceCorrectionsPage(),
              ),
              GoRoute(
                path: 'substitutes',
                builder: (_, __) => const SubstituteAssignmentsPage(),
              ),
              GoRoute(
                path: 'class/:classRoomId',
                builder: (_, state) => ClassAttendanceDetailPage(
                  classRoomId: state.pathParameters['classRoomId']!,
                  date: state.uri.queryParameters['date'] ??
                      DateTime.now().toIso8601String().split('T').first,
                  initialFilter: state.uri.queryParameters['filter'] ?? 'ALL',
                ),
              ),
            ],
          ),

          // ====================================
          // CLASSES
          // ====================================

          GoRoute(
            path: '/admin/classes',
            builder: (_, __) => const ClassesManagementPage(),
          ),

          // ====================================
          // EXAMS
          // ====================================

          GoRoute(
            path: '/admin/exams',
            builder: (_, __) => const ExamsListPage(),
            routes: [
              GoRoute(
                path: 'create',
                builder: (_, __) => const ExamFormPage(),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) => ExamDetailPage(
                  examId: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'analytics',
                    builder: (_, state) => ExamAnalyticsPage(
                      examId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'report-card/:studentProfileId',
                    builder: (_, state) => ExamReportCardPage(
                      examId: state.pathParameters['id']!,
                      studentProfileId:
                          state.pathParameters['studentProfileId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // ====================================
          // TEACHER PERFORMANCE
          // ====================================

          GoRoute(
            path: '/admin/teacher-performance',
            builder: (_, __) => const TeacherPerformanceHomePage(),
            routes: [
              GoRoute(
                path: 'class-results',
                builder: (_, __) => const ClassResultAnalysisPage(),
              ),
              GoRoute(
                path: 'monthly',
                builder: (_, __) => const ClassResultAnalysisPage(),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) => TeacherPerformanceDetailPage(
                  teacherId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),

          // ====================================
          // MODERATION
          // ====================================

          GoRoute(
            path: '/admin/moderation',
            builder: (_, __) => const ModerationDashboardPage(),
          ),

          GoRoute(
            path: '/admin/moderation/reports/:id',
            builder: (_, state) => ModerationReportDetailPage(
              reportId: state.pathParameters['id']!,
            ),
          ),

          // ====================================
          // FEED ADMIN
          // ==========================================

          GoRoute(
            path: '/admin/feed',
            builder: (_, __) => const FeedAdminHomePage(),
            routes: [
              GoRoute(
                path: 'posts',
                builder: (_, __) => const FeedAdminPostsPage(),
              ),
              GoRoute(
                path: 'reports',
                builder: (_, __) => const FeedAdminNotificationPage(),
              ),
              GoRoute(
                path: 'comments',
                builder: (_, __) => const FeedAdminNotificationPage(),
              ),
              GoRoute(
                path: 'notify',
                builder: (_, __) => const FeedAdminNotificationPage(),
              ),
            ],
          ),

          // ====================================
          // SETTINGS
          // ====================================

          GoRoute(
            path: '/admin/account',
            builder: (_, __) => const SettingsHomePage(),
            routes: [
              GoRoute(
                path: 'institution',
                builder: (_, __) => const InstitutionProfilePage(),
              ),
              GoRoute(
                path: 'academic-year',
                builder: (_, __) => const AcademicYearPage(),
              ),
              GoRoute(
                path: 'users',
                builder: (_, __) => const UserManagementPage(),
              ),
              GoRoute(
                path: 'audit-log',
                builder: (_, __) => const AuditLogPage(),
              ),
              GoRoute(
                path: 'notifications',
                builder: (_, __) => const NotificationPreferencesPage(),
              ),
            ],
          ),
        ],
      ),

      // ========================================
      // SUPER ADMIN ADDITIONAL ROUTES
      // ========================================

      GoRoute(
        path: '/admin/super/moderation',
        builder: (_, __) => const ModerationPlatformPage(),
      ),

      // ========================================
      // AUTH ROUTES
      // ========================================

      GoRoute(
        path: '/splash',
        builder: (_, __) => const SplashPage(),
      ),

      GoRoute(
        path: '/feedback',
        builder: (_, state) => SchoolFeedbackPage(
          role: state.uri.queryParameters['role'] ??
              state.extra?.toString() ??
              'STUDENT',
        ),
      ),

      GoRoute(
        path: '/leaves',
        builder: (_, state) => SchoolLeavesPage(
          role: state.uri.queryParameters['role'] ??
              state.extra?.toString() ??
              'STUDENT',
        ),
      ),
      GoRoute(
        path: '/leaves/calendar',
        builder: (_, state) => SchoolLeavesPage(
          role: state.uri.queryParameters['role'] ?? 'ADMIN',
          calendarOnly: true,
        ),
      ),

      GoRoute(
        path: '/hostel',
        builder: (_, state) => SchoolHostelPage(
          role: state.uri.queryParameters['role'] ??
              state.extra?.toString() ??
              'STUDENT',
        ),
      ),

      GoRoute(
        path: '/gallery',
        builder: (_, state) => SchoolGalleryPage(
          role: state.uri.queryParameters['role'] ??
              state.extra?.toString() ??
              'STUDENT',
        ),
      ),
      GoRoute(
        path: '/lost-found',
        builder: (_, state) => SchoolLostFoundPage(
          role: state.uri.queryParameters['role'] ??
              state.extra?.toString() ??
              'STUDENT',
        ),
      ),
      GoRoute(
        path: '/digital-forms',
        builder: (_, state) => DigitalFormsPage(
          role: ref.read(authProvider).user?.role ??
              state.uri.queryParameters['role'] ??
              'STUDENT',
        ),
      ),
      GoRoute(
        path: '/visitor-passes',
        builder: (_, state) => VisitorPassesPage(
          role: ref.read(authProvider).user?.role ??
              state.uri.queryParameters['role'] ??
              'STUDENT',
        ),
      ),
      GoRoute(
        path: '/virtual-classroom',
        builder: (_, __) => const VirtualClassroomPage(),
      ),
      GoRoute(
        path: '/scholarships',
        builder: (_, state) => ScholarshipsPage(
          role: state.uri.queryParameters['role'] ?? 'STUDENT',
        ),
      ),
      GoRoute(
        path: '/tasks',
        builder: (_, state) => TaskManagementPage(
          role: (ref.read(authProvider).user?.role ??
                  state.uri.queryParameters['role'] ??
                  state.extra?.toString() ??
                  'STUDENT')
              .toUpperCase(),
        ),
      ),
      GoRoute(
          path: '/credits',
          builder: (_, state) => CreditsPage(
              role: (ref.read(authProvider).user?.role ??
                      state.uri.queryParameters['role'] ??
                      'STUDENT')
                  .toUpperCase())),
      GoRoute(
        path: '/virtual-classroom/live',
        builder: (_, state) => VirtualClassroomLivePage(
          session: Map<String, dynamic>.from(state.extra as Map),
        ),
      ),
      GoRoute(
        path: '/virtual-classroom/waiting/:id',
        builder: (_, state) => VirtualClassroomWaitingPage(
          classroomId: state.pathParameters['id']!,
          session: Map<String, dynamic>.from(state.extra as Map),
        ),
      ),
      GoRoute(
        path: '/gallery/upload',
        builder: (_, state) => GalleryUploadPage(
          role: state.uri.queryParameters['role'] ??
              state.extra?.toString() ??
              'TEACHER',
        ),
      ),
      GoRoute(
        path: '/gallery/:id',
        builder: (_, state) => GalleryAlbumPage(
          id: state.pathParameters['id']!,
          role: state.uri.queryParameters['role'] ??
              state.extra?.toString() ??
              'STUDENT',
        ),
      ),

      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginPage(),
      ),

      GoRoute(
        path: '/forgot',
        builder: (_, state) => ForgotPasswordPage(
          role: state.extra?.toString() ?? 'STUDENT',
        ),
      ),

      GoRoute(
        path: '/public-register',
        builder: (_, __) => const PublicRegisterPage(),
      ),

      GoRoute(
        path: '/posts/:postId',
        builder: (_, state) => SharedPostPage(
          postId: state.pathParameters['postId']!,
        ),
      ),

      // ========================================
      // EVENT DETAIL AND CREATE
      // ========================================

      GoRoute(
        path: '/events/create',
        builder: (_, __) => const CreateEventPage(),
      ),

      GoRoute(
        path: '/events/:id',
        builder: (_, state) => EventDetailPage(
          eventId: state.pathParameters['id']!,
        ),
      ),

      // ========================================
      // MAIN APPLICATION SHELL
      // ========================================

      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) {
          return ShellPage(shell: shell);
        },
        branches: [
          // ======================================
          // BRANCH 0: FEEDS
          // ======================================

          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/feeds',
                builder: (_, __) => const FeedPage(),
                routes: [
                  GoRoute(
                    path: 'create',
                    builder: (_, __) => const CreatePostPage(),
                  ),
                ],
              ),
            ],
          ),

          // ======================================
          // BRANCH 1: CAREERS
          // ======================================

          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/careers',
                builder: (_, __) => const CareersPage(),
                routes: [
                  GoRoute(
                    path: 'saved',
                    builder: (_, __) => const SavedJobsPage(),
                  ),
                ],
              ),
            ],
          ),

          // ======================================
          // BRANCH 2: CAMPUS
          // ======================================

          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/campus',
                builder: (_, __) => const DashboardPage(),
              ),
            ],
          ),

          // ======================================
          // BRANCH 3: EVENTS
          // ======================================

          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/events',
                builder: (_, __) => const EventsPage(),
              ),
            ],
          ),

          // ======================================
          // BRANCH 4: GAMES
          // ======================================

          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/games',
                builder: (_, __) => const GamesPage(),
              ),
            ],
          ),

          // ======================================
          // BRANCH 5: STUDENT, PARENT, TEACHER
          // ======================================

          StatefulShellBranch(
            routes: [
              // ----------------------------------
              // STUDENT DASHBOARD
              // ----------------------------------

              GoRoute(
                path: '/student/dashboard',
                builder: (_, __) => const StudentDashboardPage(),
              ),

              GoRoute(
                path: '/student/lesson-plans',
                builder: (_, __) => const LessonPlansPage(),
              ),
              GoRoute(
                  path: '/student/learning',
                  builder: (_, __) =>
                      const PreviousYearQuestionBankPage(role: 'STUDENT')),

              GoRoute(
                path: '/student/store',
                builder: (_, __) => const StorePage(role: 'STUDENT'),
              ),

              GoRoute(
                path: '/student/timetable',
                builder: (_, __) => const StudentTimetablePage(),
              ),

              // ----------------------------------
              // PARENT REPORT CARD
              // ----------------------------------

              GoRoute(
                path: '/parent/report-card',
                name: 'parent-report-card',
                builder: (_, __) => const ReportCardPage(),
              ),

              // ----------------------------------
              // STUDENT DISCIPLINE
              // ----------------------------------

              GoRoute(
                path: '/student/discipline',
                builder: (_, __) => const MyDisciplineReportsPage(),
              ),

              // ----------------------------------
              // PARENT DISCIPLINE
              // ----------------------------------

              GoRoute(
                path: '/parent/discipline',
                builder: (_, __) => const MyDisciplineReportsPage(),
              ),

              // ----------------------------------
              // STUDENT EXAMS
              // ----------------------------------

              GoRoute(
                path: '/student/exams',
                name: 'student-exams',
                builder: (_, __) => const StudentExamsPage(),
              ),

              // ----------------------------------
              // PARENT DASHBOARD
              // ----------------------------------

              GoRoute(
                path: '/parent/dashboard',
                name: 'parent-dashboard',
                builder: (_, __) => const ParentDashboardPage(),
              ),

              GoRoute(
                path: '/parent/lesson-plans',
                builder: (_, __) => const LessonPlansPage(),
              ),
              GoRoute(
                  path: '/parent/learning',
                  builder: (_, __) =>
                      const PreviousYearQuestionBankPage(role: 'PARENT')),

              GoRoute(
                path: '/parent/store',
                builder: (_, __) => const StorePage(role: 'PARENT'),
              ),

              // ----------------------------------
              // TEACHER DISCIPLINE
              // ----------------------------------

              GoRoute(
                path: '/teacher/discipline',
                builder: (_, __) => const TeacherDisciplineReportPage(),
              ),

              // ----------------------------------
              // TEACHER ATTENDANCE
              // ----------------------------------

              GoRoute(
                path: '/teacher/attendance',
                builder: (_, __) => const TeacherAttendancePage(),
                routes: [
                  GoRoute(
                    path: 'history',
                    builder: (_, __) => const TeacherAttendanceHistoryPage(),
                  ),
                ],
              ),
              GoRoute(
                path: '/teacher/my-attendance',
                builder: (_, __) => const TeacherSelfAttendancePage(),
              ),
              GoRoute(
                path: '/teacher/substitute-attendance',
                builder: (_, __) => const TeacherSubstituteAttendancePage(),
                routes: [
                  GoRoute(
                    path: ':assignmentId',
                    builder: (_, state) => TeacherSubstituteClassAttendancePage(
                      assignmentId: state.pathParameters['assignmentId']!,
                    ),
                  ),
                ],
              ),

              // ----------------------------------
              // SHARED PROFILE
              // ----------------------------------

              GoRoute(
                path: '/profile',
                builder: (context, state) => const shared_profile.ProfilePage(),
                routes: [
                  GoRoute(
                    path: ':userId',
                    builder: (context, state) => shared_profile.ProfilePage(
                      userId: state.pathParameters['userId'],
                    ),
                  ),
                ],
              ),

              // ----------------------------------
              // TEACHER PROFILE
              // ----------------------------------

              GoRoute(
                path: '/teacher/profile',
                builder: (_, __) => const teacher_profile.TeacherProfilePage(),
              ),

              // ----------------------------------
              // TEACHER DASHBOARD
              // ----------------------------------

              GoRoute(
                path: '/teacher/dashboard',
                builder: (_, __) => const TeacherDashboardPage(),
              ),

              GoRoute(
                path: '/teacher/lesson-plans',
                builder: (_, __) => const LessonPlansPage(),
              ),
              GoRoute(
                  path: '/teacher/learning',
                  builder: (_, __) =>
                      const PreviousYearQuestionBankPage(role: 'TEACHER')),

              // ----------------------------------
              // TEACHER SETTINGS
              // ----------------------------------

              GoRoute(
                path: '/teacher/settings',
                builder: (_, __) => const TeacherSettingsPage(),
              ),

              // ----------------------------------
              // TEACHER EXAMS
              // ----------------------------------

              GoRoute(
                path: '/teacher/exams',
                builder: (_, __) => const TeacherExamsPage(),
                routes: [
                  GoRoute(
                    path: ':examId',
                    builder: (context, state) {
                      return TeacherExamDetailPage(
                        examId: state.pathParameters['examId']!,
                      );
                    },
                    routes: [
                      GoRoute(
                        path: 'review',
                        builder: (context, state) {
                          return ClassTeacherExamReviewPage(
                            examId: state.pathParameters['examId']!,
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),

              // ----------------------------------
              // TEACHER SUBJECTS
              // ----------------------------------

              GoRoute(
                path: '/teacher/subjects',
                builder: (_, __) => const TeacherSubjectsPage(),
              ),

              // ----------------------------------
              // TEACHER TIMETABLE
              // ----------------------------------

              GoRoute(
                path: '/teacher/timetable',
                builder: (_, __) => const TeacherTimetablePage(),
              ),

              // ----------------------------------
              // TEACHER CLASSES
              // ----------------------------------

              GoRoute(
                path: '/teacher/classes',
                builder: (_, __) => const TeacherClassesPage(),
                routes: [
                  GoRoute(
                    path: ':classRoomId/students',
                    builder: (context, state) {
                      return TeacherClassStudentsPage(
                        classRoomId: state.pathParameters['classRoomId']!,
                      );
                    },
                  ),
                ],
              ),

              // ----------------------------------
              // TEACHER HOMEWORK
              // ----------------------------------

              GoRoute(
                path: '/teacher/homework',
                builder: (_, __) => const TeacherHomeworkPage(),
                routes: [
                  GoRoute(
                    path: 'reviews',
                    builder: (_, __) => const TeacherHomeworkReviewsPage(),
                  ),
                ],
              ),

              GoRoute(
                path: '/teacher/store',
                builder: (_, __) => const StorePage(role: 'TEACHER'),
              ),
            ],
          ),
        ],
      ),

      // ========================================
      // OTHER ROUTES
      // ========================================

      // ----------------------------------------
      // SAVED POSTS
      // ----------------------------------------
      GoRoute(
        path: '/saved',
        builder: (_, __) => const SavedPostsPage(),
      ),

      // ----------------------------------------
      // CREATE JOB
      // ----------------------------------------

      GoRoute(
        path: '/careers/create',
        builder: (_, __) => const CreateJobPage(),
      ),

      // ----------------------------------------
      // PRINCIPAL RADAR
      // ----------------------------------------

      GoRoute(
        path: '/principal-radar',
        builder: (_, __) => const PrincipalRadarPage(),
      ),

      // ----------------------------------------
      // AI STUDIO
      // ----------------------------------------

      GoRoute(
        path: '/ai-studio',
        builder: (_, __) => const AiStudioPage(),
      ),

      // ========================================
      // SOCIAL CHAT
      // ========================================

      GoRoute(
        path: '/social-chat',
        builder: (_, __) => const SocialChatHomePage(),
      ),

      GoRoute(
        path: '/social-chat/search',
        builder: (_, __) => const SocialUserSearchPage(),
      ),

      GoRoute(
        path: '/social-chat/:partnerId',
        builder: (_, state) => SocialConversationPage(
          partnerId: state.pathParameters['partnerId']!,
        ),
      ),

      // ========================================
      // CHAT
      // ========================================

      GoRoute(
        path: '/chat',
        builder: (_, __) => const ChatListPage(),
      ),

      GoRoute(
        path: '/chat/:id',
        builder: (_, state) => ChatDetailPage(
          partnerId: state.pathParameters['id']!,
          partnerName: state.uri.queryParameters['name'] ?? 'Chat',
          partnerDetails: state.uri.queryParameters['details'] ?? '',
        ),
      ),

      // ========================================
      // FEES
      // ========================================

      GoRoute(
        path: '/fees',
        builder: (_, __) => const FeesPage(),
      ),

      // ========================================
      // ADMIN ANALYTICS
      // ========================================

      GoRoute(
        path: '/admin/analytics',
        builder: (_, __) => const AdminAnalyticsPage(),
      ),

      // ========================================
      // STUDENT ATTENDANCE
      // ========================================

      GoRoute(
        path: '/attendance',
        builder: (_, __) => const AttendancePage(),
      ),

      // ========================================
      // HOMEWORK
      // ========================================

      GoRoute(
        path: '/homework',
        builder: (_, __) => const HomeworkPage(),
      ),

      // ========================================
      // CAREER DETAILS
      // ========================================

      GoRoute(
        path: '/careers/:id',
        builder: (_, state) => JobDetailsPage(
          jobId: state.pathParameters['id']!,
        ),
      ),

      // ========================================
      // CAREER APPLICATION
      // ========================================

      GoRoute(
        path: '/careers/:id/apply',
        builder: (_, state) => JobApplicationPage(
          jobId: state.pathParameters['id']!,
        ),
      ),

      // ========================================
      // BUS TRACKING
      // ========================================

      GoRoute(
        path: '/bus',
        builder: (_, __) => const BusTrackingPage(),
      ),

      // ========================================
      // REPORT CARD
      // ========================================

      GoRoute(
        path: '/report-card',
        builder: (_, __) => const ReportCardPage(),
      ),

      // ========================================
      // DIGITAL ID
      // ========================================

      GoRoute(
        path: '/digital-id',
        builder: (_, __) => const DigitalIdPage(),
      ),

      // ========================================
      // CAMPUS TWIN
      // ========================================

      GoRoute(
        path: '/campus-twin',
        builder: (_, __) => const CampusTwinPage(),
      ),

      // ========================================
      // FULLSCREEN CHARTS
      // ========================================

      GoRoute(
        path: '/admin/charts',
        builder: (_, state) => ChartsFullscreenPage(
          initial: state.uri.queryParameters['chart'] ?? 'attendance',
        ),
      ),
    ],
  );
});
