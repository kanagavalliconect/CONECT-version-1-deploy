import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/homework/presentation/pages/teacher_classes_page.dart';
import '../../features/homework/presentation/pages/teacher_homework_page.dart';
import '../../features/homework/presentation/pages/homework_reviews_page.dart';
import '../../features/admin/presentation/pages/fee_installments_page.dart';
import 'super_admin_router.dart';

import '../../features/homework/presentation/pages/teacher_subjects_page.dart';
import '../../features/homework/presentation/pages/teacher_timetable_page.dart';
import '../../features/homework/presentation/pages/teacher_class_students_page.dart';
import '../../features/admin/presentation/pages/super_admin/moderation_platform_page.dart';
import '../../shared/widgets/admin/admin_scaffold.dart';
import '../../features/admin/presentation/pages/feed_admin/moderation_dashboard_page.dart';
import '../../features/admin/presentation/pages/feed_admin/moderation_report_detail_page.dart';
import '../../features/admin/presentation/pages/alerts_center_page.dart';
import '../../features/admin/presentation/pages/teachers/teachers_list_page.dart';
import '../../features/admin/presentation/pages/teachers/teacher_form_page.dart';
import '../../features/admin/presentation/pages/teachers/teacher_profile_page.dart';
import '../../features/admin/presentation/pages/teachers/teacher_id_card_page.dart';
import '../../features/admin/presentation/pages/students/bulk_import_students_page.dart';
import '../../features/admin/presentation/pages/teachers/bulk_import_teachers_page.dart';
import '../../features/admin/presentation/pages/admin_home_page.dart';
import '../../features/admin/presentation/pages/students/students_list_page.dart';
import '../../features/admin/presentation/pages/students/student_form_page.dart';
import '../../features/admin/presentation/pages/students/student_profile_page.dart';
import '../../features/admin/presentation/pages/students/student_id_card_page.dart';
import '../../features/admin/presentation/pages/attendance/attendance_home_page.dart';
import '../../features/admin/presentation/pages/attendance/daily_attendance_page.dart';
import '../../features/admin/presentation/pages/attendance/monthly_attendance_page.dart';
import '../../features/admin/presentation/pages/attendance/attendance_corrections_page.dart';
import '../../features/admin/presentation/pages/exams/exams_list_page.dart';
import '../../features/admin/presentation/pages/exams/exam_form_page.dart';
import '../../features/admin/presentation/pages/exams/exam_detail_page.dart';
import '../../features/admin/presentation/pages/exams/exam_report_card_page.dart';
import '../../features/admin/presentation/pages/exams/exam_analytics_page.dart';
import '../../features/admin/presentation/pages/fees/fees_home_page.dart';
import '../../features/admin/presentation/pages/fees/fees_list_page.dart';
import '../../features/admin/presentation/pages/fees/fee_receipt_page.dart';
import '../../features/admin/presentation/pages/fees/fees_analytics_page.dart';
import '../../features/admin/presentation/pages/teacher_performance/teacher_performance_home_page.dart';
import '../../features/admin/presentation/pages/teacher_performance/teacher_performance_detail_page.dart';
import '../../features/admin/presentation/pages/teacher_performance/class_result_analysis_page.dart';
import '../../features/admin/presentation/pages/feed_admin/feed_admin_home_page.dart';
import '../../features/admin/presentation/pages/feed_admin/feed_admin_posts_page.dart';
import '../../features/admin/presentation/pages/reports_centre_page.dart';
import '../../features/admin/presentation/pages/feed_admin/feed_admin_notification_page.dart';
import '../../features/admin/presentation/pages/settings/settings_home_page.dart';
import '../../features/admin/presentation/pages/settings/institution_profile_page.dart';
import '../../features/admin/presentation/pages/settings/academic_year_page.dart';
import '../../features/admin/presentation/pages/settings/user_management_page.dart';
import '../../features/admin/presentation/pages/settings/audit_log_page.dart';
import '../../features/admin/presentation/pages/settings/notification_preferences_page.dart';
import '../../features/admin/presentation/pages/admin_analytics_page.dart';
import '../../features/admin/presentation/pages/timetable/timetable_page.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/forgot_password_page.dart';
import '../../features/auth/presentation/pages/public_register_page.dart';
import '../../features/admin/presentation/pages/attendance/class_attendance_detail_page.dart';
import '../../features/campus/presentation/pages/homework_page.dart';
import '../../features/shell/presentation/shell_page.dart';
import '../../features/feeds/presentation/pages/feed_page.dart';
import '../../features/feeds/presentation/pages/create_post_page.dart';
import '../../features/feeds/presentation/pages/saved_posts_page.dart';
import '../../features/careers/presentation/pages/careers_page.dart';
import '../../features/careers/presentation/pages/job_details_page.dart';
import '../../features/careers/presentation/pages/job_application_page.dart';
import '../../features/careers/presentation/pages/create_job_page.dart'
    show CreateJobPage;
import '../../features/campus/presentation/pages/dashboard_page.dart';
import '../../features/campus/presentation/pages/fees_page.dart';
import '../../features/campus/presentation/pages/attendance_page.dart';
import '../../features/campus/presentation/pages/bus_tracking_page.dart';
import '../../features/campus/presentation/pages/report_card_page.dart';
import '../../features/campus/presentation/pages/digital_id_page.dart';
import '../../features/campus/presentation/pages/campus_twin_page.dart';
import '../../features/campus/presentation/pages/principal_radar_page.dart';
import '../../features/events/presentation/pages/events_page.dart';
import '../../features/events/presentation/pages/event_detail_page.dart';
import '../../features/events/presentation/pages/create_event_page.dart';
import '../../features/games/presentation/pages/games_page.dart';
import '../../features/chat/presentation/pages/chat_list_page.dart';
import '../../features/chat/presentation/pages/chat_detail_page.dart';
import '../../features/ai_studio/presentation/pages/ai_studio_page.dart';
import '../../features/admin/presentation/pages/fees/class_fee_detail_page.dart';
import '../../features/admin/presentation/pages/charts_fullscreen_page.dart';
import '../../features/admin/presentation/pages/classes/classes_management_page.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final user = authState.user;
      final path = state.uri.path;

      if (user == null) {
        final publicRoutes = [
          '/splash',
          '/login',
          '/forgot',
          '/public-register',
        ];

        if (!publicRoutes.contains(path)) {
          return '/login';
        }

        return null;
      }

      if (user.role == 'SUPER_ADMIN') {
        final allowedPrefixes = [
          '/admin',
          '/feeds',
          '/events',
          '/careers',
          '/saved',
          '/login',
          '/splash',
          '/forgot',
          '/public-register',
        ];

        final allowed = allowedPrefixes.any(
          (p) => path == p || path.startsWith('$p/'),
        );

        if (!allowed) {
          return '/admin/dashboard';
        }
      }

      return null;
    },
    routes: [
      superAdminRoutes,

      // ==========================================
      // ADMIN SHELL
      // ==========================================

      ShellRoute(
        builder: (_, __, child) => AdminScaffold(child: child),
        routes: [
          GoRoute(
            path: '/admin/homework',
            builder: (_, __) => const HomeworkPage(),
          ),

          GoRoute(
            path: '/admin/timetable',
            builder: (_, __) => const TimetablePage(),
          ),

          GoRoute(
            path: '/admin/home',
            builder: (_, __) => const AdminHomePage(),
          ),

          // STUDENTS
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
                builder: (_, s) => StudentProfilePage(
                  studentId: s.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, s) => StudentFormPage(
                      studentId: s.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'id-card',
                    builder: (_, s) => StudentIdCardPage(
                      studentId: s.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // TEACHERS
          GoRoute(
            path: '/admin/teachers',
            builder: (_, __) => const TeachersListPage(),
            routes: [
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
                builder: (_, s) => TeacherProfilePage(
                  teacherId: s.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, s) => TeacherFormPage(
                      teacherId: s.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'id-card',
                    builder: (_, s) => TeacherIdCardPage(
                      teacherId: s.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // FEES
          GoRoute(
            path: '/admin/fees',
            builder: (_, __) => const FeesHomePage(),
            routes: [
              GoRoute(
                path: 'list',
                builder: (_, __) => const FeesListPage(),
              ),
              GoRoute(
                path: 'analytics',
                builder: (_, __) => const FeesAnalyticsPage(),
              ),
              GoRoute(
                path: 'by-class/:classRoomId',
                builder: (_, s) => ClassFeeDetailPage(
                  classRoomId: s.pathParameters['classRoomId']!,
                  className: s.uri.queryParameters['label'] ?? 'Class',
                ),
              ),
              GoRoute(
                path: ':id',
                builder: (_, s) => FeeReceiptPage(
                  feeId: s.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'installments',
                    builder: (_, s) => FeeInstallmentsPage(
                      feeId: s.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // ATTENDANCE
          GoRoute(
            path: '/admin/attendance',
            builder: (_, __) => const AttendanceHomePage(),
            routes: [
              GoRoute(
                path: 'daily',
                builder: (_, __) => const DailyAttendancePage(),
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
                path: 'class/:classRoomId',
                builder: (_, s) => ClassAttendanceDetailPage(
                  classRoomId: s.pathParameters['classRoomId']!,
                  date: s.uri.queryParameters['date'] ??
                      DateTime.now().toIso8601String().split('T').first,
                  initialFilter: s.uri.queryParameters['filter'] ?? 'ALL',
                ),
              ),
            ],
          ),

          // CLASSES & SECTIONS
          GoRoute(
            path: '/admin/classes',
            builder: (_, __) => const ClassesManagementPage(),
          ),

          // EXAMS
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
                builder: (_, s) => ExamDetailPage(
                  examId: s.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'analytics',
                    builder: (_, s) => ExamAnalyticsPage(
                      examId: s.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'report-card/:studentProfileId',
                    builder: (_, s) => ExamReportCardPage(
                      examId: s.pathParameters['id']!,
                      studentProfileId: s.pathParameters['studentProfileId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // TEACHER PERFORMANCE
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
                builder: (_, s) => TeacherPerformanceDetailPage(
                  teacherId: s.pathParameters['id']!,
                ),
              ),
            ],
          ),

          // MODERATION
          GoRoute(
            path: '/admin/moderation',
            builder: (_, __) => const ModerationDashboardPage(),
          ),

          GoRoute(
            path: '/admin/moderation/reports/:id',
            builder: (_, s) => ModerationReportDetailPage(
              reportId: s.pathParameters['id']!,
            ),
          ),

          // FEED ADMIN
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

          // SETTINGS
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

      // ==========================================
      // SUPER ADMIN
      // ==========================================

      GoRoute(
        path: '/admin/super/moderation',
        builder: (_, __) => const ModerationPlatformPage(),
      ),

      GoRoute(
        path: '/admin/alerts',
        builder: (_, __) => const AlertsCenterPage(),
      ),

      // ==========================================
      // AUTH
      // ==========================================

      GoRoute(
        path: '/splash',
        builder: (_, __) => const SplashPage(),
      ),

      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginPage(),
      ),

      GoRoute(
        path: '/forgot',
        builder: (_, __) => const ForgotPasswordPage(),
      ),

      GoRoute(
        path: '/public-register',
        builder: (_, __) => const PublicRegisterPage(),
      ),

      // ==========================================
      // EVENTS
      // ==========================================

      GoRoute(
        path: '/events/create',
        builder: (_, __) => const CreateEventPage(),
      ),

      GoRoute(
        path: '/events/:id',
        builder: (_, s) => EventDetailPage(
          eventId: s.pathParameters['id']!,
        ),
      ),

      // ==========================================
      // MAIN APP SHELL
      // ==========================================

      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => ShellPage(shell: shell),
        branches: [
// BRANCH 1: TEACHER HOMEWORK + FEEDS
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/teacher/subjects',builder: (_, __) => const TeacherSubjectsPage()),

              GoRoute(path: '/teacher/timetable',builder: (_, __) => const TeacherTimetablePage()),
              // Default route must be a fixed path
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

              GoRoute(
                path: '/teacher/homework',
                builder: (_, __) => const TeacherHomeworkPage(),
                routes: [
                  GoRoute(
                    path: 'reviews',
                    builder: (_, __) => const HomeworkReviewsPage(),
                  ),
                ],
              ),

              GoRoute(
                path: '/feeds',
                builder: (_, __) => const FeedPage(),
              ),

              GoRoute(
                path: '/feeds/create',
                builder: (_, __) => const CreatePostPage(),
              ),
            ],
          ),

          // BRANCH 2: CAREERS
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/careers',
                builder: (_, __) => const CareersPage(),
              ),
            ],
          ),

          // BRANCH 3: CAMPUS
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/campus',
                builder: (_, __) => const DashboardPage(),
              ),
            ],
          ),

          // BRANCH 4: EVENTS
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/events',
                builder: (_, __) => const EventsPage(),
              ),
            ],
          ),

          // BRANCH 5: GAMES
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/games',
                builder: (_, __) => const GamesPage(),
              ),
            ],
          ),
        ],
      ),

      // ==========================================
      // OTHER ROUTES
      // ==========================================

      GoRoute(
        path: '/saved',
        builder: (_, __) => const SavedPostsPage(),
      ),

      GoRoute(
        path: '/careers/create',
        builder: (_, __) => const CreateJobPage(),
      ),

      GoRoute(
        path: '/principal-radar',
        builder: (_, __) => const PrincipalRadarPage(),
      ),

      GoRoute(
        path: '/ai-studio',
        builder: (_, __) => const AiStudioPage(),
      ),

      GoRoute(
        path: '/chat',
        builder: (_, __) => const ChatListPage(),
      ),

      GoRoute(
        path: '/chat/:id',
        builder: (_, s) => ChatDetailPage(
          partnerId: s.pathParameters['id']!,
          partnerName: s.uri.queryParameters['name'] ?? 'Chat',
        ),
      ),

      GoRoute(
        path: '/fees',
        builder: (_, __) => const FeesPage(),
      ),

      GoRoute(
        path: '/admin/analytics',
        builder: (_, __) => const AdminAnalyticsPage(),
      ),

      GoRoute(
        path: '/attendance',
        builder: (_, __) => const AttendancePage(),
      ),

      GoRoute(
        path: '/homework',
        builder: (_, __) => const HomeworkPage(),
      ),

      GoRoute(
        path: '/careers/:id',
        builder: (_, s) => JobDetailsPage(
          jobId: s.pathParameters['id']!,
        ),
      ),

      GoRoute(
        path: '/careers/:id/apply',
        builder: (_, s) => JobApplicationPage(
          jobId: s.pathParameters['id']!,
        ),
      ),

      GoRoute(
        path: '/bus',
        builder: (_, __) => const BusTrackingPage(),
      ),

      GoRoute(
        path: '/report-card',
        builder: (_, __) => const ReportCardPage(),
      ),

      GoRoute(
        path: '/digital-id',
        builder: (_, __) => const DigitalIdPage(),
      ),

      GoRoute(
        path: '/campus-twin',
        builder: (_, __) => const CampusTwinPage(),
      ),

      GoRoute(
        path: '/admin/reports-centre',
        builder: (_, __) => const ReportsCentrePage(),
      ),

      GoRoute(
        path: '/admin/charts',
        builder: (_, s) => ChartsFullscreenPage(
          initial: s.uri.queryParameters['chart'] ?? 'attendance',
        ),
      ),
    ],
  );
});
