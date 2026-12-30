import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../theme/app_colors.dart';
import '../navigation/auto_refresh.dart';
import '../../features/admin/presentation/pages/admin_management_page.dart';

import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/events/presentation/pages/event_detail_page.dart';
import '../../features/events/presentation/pages/create_event_page.dart';
import '../../features/careers/presentation/pages/create_job_page.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/teacher_login_page.dart';
import '../../features/shell/presentation/shell_page.dart';
import '../../features/feeds/presentation/pages/feeds_page.dart';
import '../../features/careers/presentation/pages/careers_page.dart';
import '../../features/careers/presentation/pages/job_details_page.dart';
import '../../features/careers/presentation/pages/job_application_page.dart';
import '../../features/careers/presentation/pages/job_applicants_page.dart';
import '../../features/campus/presentation/pages/dashboard_page.dart';
import '../../features/fees/presentation/pages/fees_dashboard_page.dart';
import '../../features/fees/presentation/pages/fee_collection_report_page.dart';
import '../../features/fees/presentation/pages/pending_fees_report_page.dart';
import '../../features/fees/presentation/pages/student_wise_fee_report_page.dart';
import '../../features/fees/presentation/pages/individual_student_fee_statement_page.dart';
import '../../features/fees/presentation/pages/date_wise_transaction_report_page.dart';
import '../../features/fees/presentation/pages/concession_scholarship_report_page.dart';
import '../../features/fees/presentation/pages/refund_report_page.dart';
import '../../features/fees/presentation/pages/advance_payment_report_page.dart';
import '../../features/campus/presentation/pages/attendance_page.dart';
import '../../features/campus/presentation/pages/timetable_page.dart';
import '../../features/campus/presentation/pages/daily_attendance_page.dart';
import '../../features/campus/presentation/pages/period_attendance_page.dart';
import '../../features/campus/presentation/pages/student_attendance_page.dart';
import '../../features/campus/presentation/pages/staff_attendance_page.dart';
import '../../features/campus/presentation/pages/attendance_reports_page.dart';
import '../../features/campus/presentation/pages/shortage_alerts_page.dart';
import '../../features/campus/presentation/pages/attendance_settings_page.dart';
import '../../features/campus/presentation/pages/substitute_coverage_page.dart';
import '../../features/reports/presentation/pages/substitute_coverage_report_page.dart';
import '../../features/campus/presentation/pages/bus_tracking_page.dart';
import '../../features/campus/presentation/pages/report_card_page.dart';
import '../../features/campus/presentation/pages/digital_id_page.dart';
import '../../features/campus/presentation/pages/campus_twin_page.dart';
import '../../features/campus/presentation/pages/principal_radar_page.dart';
import '../../features/events/presentation/pages/events_page.dart';
import '../../features/games/presentation/pages/games_page.dart';
import '../../features/chat/presentation/pages/chat_list_page.dart';
import '../../features/chat/presentation/pages/chat_detail_page.dart';
import '../../features/admin/presentation/pages/admin_panel_page.dart';
import '../../features/ai_studio/presentation/pages/ai_studio_page.dart';
import '../../features/auth/presentation/pages/public_register_page.dart';
import '../../features/admin/presentation/pages/super_admin_dashboard_page.dart';
import '../../features/admin/presentation/pages/manage_modules_page.dart';
import '../../features/colleges/presentation/pages/all_colleges_page.dart';
import '../../features/colleges/presentation/pages/add_college_page.dart';
import '../../features/colleges/presentation/pages/college_dashboard_page.dart';
import '../../features/colleges/presentation/pages/college_detail_page.dart';
import '../../features/colleges/presentation/pages/college_modules_page.dart';
import '../../features/colleges/presentation/pages/college_admins_page.dart';
import '../../features/college_academic/presentation/pages/academic_dashboard_page.dart';
import '../../features/college_academic/presentation/pages/department_list_page.dart';
import '../../features/college_academic/presentation/pages/department_form_page.dart';
import '../../features/colleges/presentation/pages/department_bulk_upload_page.dart';
import '../../features/college_academic/presentation/pages/course_list_page.dart';
import '../../features/college_academic/presentation/pages/course_form_page.dart';
import '../../features/college_academic/presentation/pages/academic_year_list_page.dart';
import '../../features/college_academic/presentation/pages/academic_year_form_page.dart';
import '../../features/college_academic/presentation/pages/academic_structure_page.dart';
import '../../features/college_academic/presentation/pages/subject_list_page.dart';
import '../../features/college_academic/presentation/pages/subject_form_page.dart';
import '../../features/college_academic/presentation/pages/bulk_import_subjects_page.dart';
import '../../features/college_academic/presentation/pages/rollover_page.dart';
import '../../features/college_academic/presentation/pages/curriculum_list_page.dart';
import '../../features/college_academic/presentation/pages/curriculum_form_page.dart';
import '../../features/college_academic/presentation/pages/curriculum_version_page.dart';
import '../../features/college_academic/presentation/pages/student_management_page.dart';
import '../../features/staff/presentation/pages/staff_list_page.dart';
import '../../features/staff/presentation/pages/staff_add_page.dart';
import '../../features/staff/presentation/pages/bulk_import_staff_page.dart';
import '../../features/admissions/presentation/pages/admissions_page.dart';
import '../../features/parent_panel/presentation/pages/parent_home_shell.dart';
import '../../features/parent_panel/presentation/pages/parent_change_password_page.dart';
import '../../features/public_panel/presentation/pages/public_home_shell.dart';
import '../../features/public_admin/presentation/pages/public_management_page.dart';
import '../../features/feeds/presentation/pages/profile_page.dart';
import '../../features/notifications/presentation/pages/notifications_page.dart';
import '../../features/notifications/presentation/pages/announcements_page.dart';
import '../../features/notifications/presentation/pages/events_page.dart' as notif;
import '../../features/staff/presentation/pages/staff_detail_page.dart';
import '../../features/staff/presentation/pages/staff_edit_page.dart';
import '../../features/staff/presentation/pages/teacher_assignment_page.dart';
import '../../features/teacher_panel/presentation/pages/teacher_dashboard_page.dart';
import '../../features/teacher_panel/presentation/pages/teacher_home_shell.dart';
import '../../features/student/presentation/pages/student_list_page.dart';
import '../../features/student/presentation/pages/student_add_page.dart';
import '../../features/student/presentation/pages/student_detail_page.dart';
import '../../features/student/presentation/pages/student_edit_page.dart';
import '../../features/student/presentation/pages/student_dashboard_page.dart';
import '../../features/student/presentation/pages/bulk_import_students_page.dart';
import '../../features/student_panel/presentation/pages/student_home_shell.dart';
import '../../features/exams/presentation/pages/exams_page.dart';
import '../../features/exams/presentation/pages/exam_detail_page.dart';
import '../../features/exams/presentation/pages/student_exams_page.dart';
import '../../features/discipline/presentation/pages/discipline_cases_page.dart';
import '../../features/homework/presentation/pages/homework_page.dart' as homework;
import '../../features/hostel/presentation/pages/hostel_dashboard_page.dart';
import '../../features/hostel/presentation/pages/hostel_buildings_page.dart';
import '../../features/hostel/presentation/pages/hostel_rooms_beds_page.dart';
import '../../features/hostel/presentation/pages/hostel_room_beds_page.dart';
import '../../features/hostel/presentation/pages/hostel_allotment_page.dart';
import '../../features/hostel/presentation/pages/hostel_attendance_page.dart';
import '../../features/hostel/presentation/pages/hostel_mark_attendance_page.dart';
import '../../features/college_lesson_plan/pages/lesson_plan_home_page.dart';
import '../../features/college_lesson_plan/pages/faculty_create_edit_page.dart';

final routerProvider = Provider.family<GoRouter, VoidCallback?>(
    (ref, onChangeInstitution) {
  return GoRouter(
    initialLocation: '/splash',
    observers: [appRouteObserver],
    redirect: (context, state) {
      final user = ref.read(authProvider).user;

      // Super Admin must never land on user-facing routes
      if (user?.role == 'SUPER_ADMIN') {
        final path = state.uri.path;

        // Only these routes are allowed for Super Admin
        final allowedPrefixes = [
          '/admin',
          '/login',
          '/splash',
          '/public-register',
          '/feeds',
          '/daily-attendance',
          '/period-attendance',
          '/student-attendance',
          '/staff-attendance',
          '/attendance-reports',
          '/shortage-alerts',
          '/attendance-settings',
          '/attendance',
        ];

        final allowed = allowedPrefixes.any(
          (p) => path == p || path.startsWith('$p/'),
        );

        if (!allowed) {
          return '/admin/dashboard';
        }
      }

      // PUBLIC users are confined to the public panel (no college routes).
      if (user?.role == 'PUBLIC') {
        final path = state.uri.path;
        final allowedPrefixes = [
          '/public',
          '/login',
          '/splash',
          '/feed/profile',
          '/careers',
        ];
        final allowed = allowedPrefixes.any(
          (p) => path == p || path.startsWith('$p/'),
        );
        if (!allowed) {
          return '/public/home';
        }
      }
      return null;
    },
    routes: [
      // ── Public ──
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(
        path: '/login',
        builder: (_, __) =>
            LoginPage(onChangeInstitution: onChangeInstitution),
      ),
      GoRoute(
        path: '/teacher/login',
        builder: (_, __) =>
            TeacherLoginPage(onChangeInstitution: onChangeInstitution),
      ),
      GoRoute(
        path: '/public-register',
        builder: (_, __) => const PublicRegisterPage(),
      ),

      // ── Events ──
      GoRoute(
        path: '/events/create',
        builder: (_, __) => const CreateEventPage(),
      ),
      GoRoute(
        path: '/events/:id',
        builder: (_, s) => EventDetailPage(
          eventId: s.pathParameters['id']!,
          collegeId: s.uri.queryParameters['collegeId'],
        ),
      ),

      // ── Shell (user-facing bottom nav) ──
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => ShellPage(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/careers', builder: (_, __) => const CareersPage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/campus', builder: (_, __) => const DashboardPage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/events', builder: (_, __) => const EventsPage()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/games', builder: (_, __) => const GamesPage()),
          ]),
        ],
      ),

            // ── Platform Management (Real API-driven) ──
      GoRoute(
        path: '/admin/modules',
        builder: (_, __) => const AdminManagementPage(initialTab: 0),
      ),
      GoRoute(
        path: '/admin/subscriptions',
        builder: (_, __) => const AdminManagementPage(initialTab: 0), // Defaults to Modules
      ),
      GoRoute(
        path: '/admin/payments',
        builder: (_, __) => const AdminManagementPage(initialTab: 1),
      ),
      GoRoute(
        path: '/admin/reports',
        builder: (_, __) => const AdminManagementPage(initialTab: 2),
      ),
      GoRoute(
        path: '/admin/settings',
        builder: (_, __) => const AdminManagementPage(initialTab: 3),
      ),

      // ── Super Admin ──
      GoRoute(
        path: '/admin/dashboard',
        builder: (_, __) => const SuperAdminDashboardPage(),
      ),

      // ── Super Admin · Public Management ──
      GoRoute(
        path: '/admin/public',
        builder: (_, __) => const PublicManagementPage(),
      ),

      GoRoute(
        path: '/colleges/:id/modules',
        builder: (_, s) =>
            ManageModulesPage(collegeId: s.pathParameters['id']!),
      ),

      // ── College Admin Dashboard ──
      GoRoute(
        path: '/college/dashboard',
        builder: (_, __) => const CollegeDashboardPage(),
      ),

      // ── Teacher (College Faculty) Home Shell (Feeds-first, 5 tabs) ──
      GoRoute(
        path: '/teacher/home',
        builder: (_, __) => const TeacherHomeShell(),
      ),

      // ── Teacher (College Faculty) Dashboard (standalone / Campus) ──
      GoRoute(
        path: '/teacher/dashboard',
        builder: (_, __) => const TeacherDashboardPage(),
      ),

      // ── Student (College Student) Home Shell (Home-first, 5 tabs) ──
      GoRoute(
        path: '/student/home',
        builder: (_, __) => const StudentHomeShell(),
      ),

      // ── Student (College Student) Dashboard ──
      GoRoute(
        path: '/student/dashboard',
        builder: (_, __) => const StudentDashboardPage(),
      ),

      // ── Parent Home Shell (Feeds-first, 5 tabs) ──
      GoRoute(
        path: '/parent/dashboard',
        builder: (_, __) => const ParentHomeShell(),
      ),

      // ── Parent change password ──
      GoRoute(
        path: '/parent/change-password',
        builder: (_, __) => const ParentChangePasswordPage(),
      ),

      // ── Public Home Shell (Feeds-first, 4 tabs, no college) ──
      GoRoute(
        path: '/public/home',
        builder: (_, __) => const PublicHomeShell(),
      ),

      // ── Feed profile ──
      GoRoute(
        path: '/feed/profile/:id',
        builder: (_, s) => ProfilePage(userId: s.pathParameters['id']!),
      ),

      // ── Colleges ──
      GoRoute(
        path: '/admin/colleges',
        builder: (_, __) => const AllCollegesPage(),
      ),
      GoRoute(
        path: '/admin/colleges/create',
        builder: (_, __) => const AddCollegePage(),
      ),
      GoRoute(
        path: '/admin/colleges/admins',
        builder: (_, __) => const CollegeAdminsListPage(),
      ),
      GoRoute(
        path: '/admin/colleges/modules',
        builder: (_, __) => const CollegeModulesCatalogPage(),
      ),
      GoRoute(
        path: '/admin/colleges/:id',
        builder: (_, s) =>
            CollegeDetailPage(collegeId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/admin/colleges/:id/modules',
        builder: (_, s) =>
            CollegeModulesPage(collegeId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/admin/colleges/:id/admins',
        builder: (_, s) =>
            CollegeAdminsPage(collegeId: s.pathParameters['id']!),
      ),

      // ── College Academic Management ──
      GoRoute(
        path: '/college/:collegeId/academic',
        builder: (_, s) =>
            AcademicDashboardPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/departments',
        builder: (_, s) =>
            DepartmentListPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/departments/add',
        builder: (_, s) =>
            DepartmentFormPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/departments/:deptId/edit',
        builder: (_, s) =>
            DepartmentFormPage(
          collegeId: s.pathParameters['collegeId']!,
          deptId: s.pathParameters['deptId']!,
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/departments/bulk-upload',
        builder: (_, s) =>
            DepartmentBulkUploadPage(
          collegeId: s.pathParameters['collegeId']!,
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/courses',
        builder: (_, s) =>
            CourseListPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/courses/add',
        builder: (_, s) =>
            CourseFormPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/courses/:courseId/edit',
        builder: (_, s) =>
            CourseFormPage(
          collegeId: s.pathParameters['collegeId']!,
          courseId: s.pathParameters['courseId']!,
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/students',
        builder: (_, s) =>
            StudentManagementPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/years',
        builder: (_, s) =>
            AcademicYearListPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/years/add',
        builder: (_, s) =>
            AcademicYearFormPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/years/:yearId/edit',
        builder: (_, s) =>
            AcademicYearFormPage(
          collegeId: s.pathParameters['collegeId']!,
          yearId: s.pathParameters['yearId']!,
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/rollover',
        builder: (_, s) =>
            RolloverPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/offerings',
        builder: (_, s) =>
            CourseStructureManagementPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/semesters',
        builder: (_, s) =>
            CourseStructureManagementPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/subjects',
        builder: (_, s) =>
            SubjectListPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/subjects/add',
        builder: (_, s) =>
            SubjectFormPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/subjects/:subjectId/edit',
        builder: (_, s) =>
            SubjectFormPage(
          collegeId: s.pathParameters['collegeId']!,
          subjectId: s.pathParameters['subjectId']!,
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/subjects/bulk-import',
        builder: (_, s) =>
            BulkImportSubjectsPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/curriculums',
        builder: (_, s) =>
            CurriculumListPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/curriculums/add',
        builder: (_, s) =>
            CurriculumFormPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/curriculums/:curriculumId/edit',
        builder: (_, s) =>
            CurriculumFormPage(
              collegeId: s.pathParameters['collegeId']!,
              curriculumId: s.pathParameters['curriculumId']!,
            ),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/curriculums/:curriculumId/versions',
        builder: (_, s) =>
            CurriculumVersionPage(
              collegeId: s.pathParameters['collegeId']!,
              curriculumId: s.pathParameters['curriculumId']!,
              curriculumName: s.uri.queryParameters['name'] ?? 'Curriculum',
              curriculumVersion: s.uri.queryParameters['version'] ?? '',
              numberOfYears: int.tryParse(s.uri.queryParameters['years'] ?? '1') ?? 1,
              totalSemesters: int.tryParse(s.uri.queryParameters['semesters'] ?? '1') ?? 1,
            ),
      ),
      GoRoute(
        path: '/college/:collegeId/academic/offerings/:offeringId/subjects',
        builder: (_, s) =>
            CourseStructureManagementPage(collegeId: s.pathParameters['collegeId']!),
      ),

      // ── Module-Based Management (Super Admin Enabled) ──
      GoRoute(
        path: '/college/:collegeId/attendance',
        builder: (_, s) => AttendancePage(collegeId: s.pathParameters['collegeId']),
      ),
      GoRoute(
        path: '/college/:collegeId/exams',
        builder: (_, s) =>
            ExamsPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/exams/:id',
        builder: (_, s) => ExamDetailPage(
          examId: s.pathParameters['id']!,
          collegeId: s.uri.queryParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/student/exams',
        builder: (_, __) => const StudentExamsPage(),
      ),
      GoRoute(
        path: '/college/:collegeId/discipline',
        builder: (_, s) => DisciplineCasesPage(
          collegeId: s.pathParameters['collegeId']!,
          canManage: true,
          canApprove: true,
        ),
      ),
      GoRoute(
        path: '/discipline',
        builder: (_, s) => DisciplineCasesPage(
          collegeId: s.uri.queryParameters['collegeId'],
          canManage: false,
          canAppeal: true,
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/homework',
        builder: (_, s) => homework.HomeworkPage(
          collegeId: s.pathParameters['collegeId']!,
          canCreate: false,
          canGrade: false,
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/homework',
        builder: (_, s) => homework.HomeworkPage(
          collegeId: s.pathParameters['collegeId']!,
          canCreate: false,
          canGrade: false,
        ),
      ),
      // ── Hostel Management ──
      GoRoute(
        path: '/college/:collegeId/hostel/dashboard',
        builder: (_, s) => HostelDashboardPage(
          collegeId: s.pathParameters['collegeId']!,
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/hostel/buildings',
        builder: (_, s) => HostelBuildingsPage(
          collegeId: s.pathParameters['collegeId']!,
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/hostel/rooms',
        builder: (_, s) => HostelRoomsBedsPage(
          collegeId: s.pathParameters['collegeId']!,
          hostelId: s.uri.queryParameters['hostelId']!,
          hostelName: s.uri.queryParameters['hostelName'] ?? 'Hostel',
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/hostel/:hostelId/rooms',
        builder: (_, s) => HostelRoomsBedsPage(
          collegeId: s.pathParameters['collegeId']!,
          hostelId: s.pathParameters['hostelId']!,
          hostelName: s.uri.queryParameters['hostelName'] ?? 'Hostel',
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/hostel/:hostelId/room/:roomId/beds',
        builder: (_, s) => HostelRoomBedsPage(
          collegeId: s.pathParameters['collegeId']!,
          hostelId: s.pathParameters['hostelId']!,
          roomId: s.pathParameters['roomId']!,
          roomNumber: s.uri.queryParameters['roomNumber'] ?? 'Room',
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/hostel/allotments',
        builder: (_, s) => HostelAllotmentPage(
          collegeId: s.pathParameters['collegeId']!,
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/hostel/attendance',
        builder: (_, s) => HostelAttendancePage(
          collegeId: s.pathParameters['collegeId']!,
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/hostel/attendance/mark',
        builder: (_, s) => HostelMarkAttendancePage(
          collegeId: s.pathParameters['collegeId']!,
          selectedDate: (s.extra as Map?)?['date'] ?? DateTime.now(),
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/fees',
        builder: (_, s) =>
            FeesDashboardPage(collegeId: s.pathParameters['collegeId']),
      ),
      // ── Lesson Plans ──
      GoRoute(
        path: '/college/:collegeId/lesson-plans',
        builder: (_, s) =>
            LessonPlanHomePage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/lesson-plans/create',
        builder: (_, s) =>
            FacultyCreateEditPage(collegeId: s.pathParameters['collegeId']!),
      ),
      GoRoute(
        path: '/college/:collegeId/lesson-plans/:id/edit',
        builder: (_, s) =>
            FacultyCreateEditPage(
              collegeId: s.pathParameters['collegeId']!,
              planId: s.pathParameters['id']!,
            ),
      ),
      GoRoute(
        path: '/college/:collegeId/lesson-plans/:id/detail',
        builder: (_, s) =>
            LessonPlanDetailPage(id: s.pathParameters['id']!),
      ),
      // Fee Reports
      GoRoute(
        path: '/college/:collegeId/fees/reports/collection',
        builder: (_, s) => FeeCollectionReportPage(
          collegeId: s.pathParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/fees/reports/pending',
        builder: (_, s) => PendingFeesReportPage(
          collegeId: s.pathParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/fees/reports/student-wise',
        builder: (_, s) => StudentWiseFeeReportPage(
          collegeId: s.pathParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/fees/reports/student-statement',
        builder: (_, s) => IndividualStudentFeeStatementPage(
          collegeId: s.pathParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/fees/reports/date-wise',
        builder: (_, s) => DateWiseTransactionReportPage(
          collegeId: s.pathParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/fees/reports/concession-scholarship',
        builder: (_, s) => ConcessionScholarshipReportPage(
          collegeId: s.pathParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/fees/reports/refund',
        builder: (_, s) => RefundReportPage(
          collegeId: s.pathParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/fees/reports/advance-payment',
        builder: (_, s) => AdvancePaymentReportPage(
          collegeId: s.pathParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/transport',
        builder: (_, s) => ModulePlaceholderPage(
          collegeId: s.pathParameters['collegeId']!,
          moduleName: 'GPS Bus Live Tracking',
        ),
      ),

      // ── Staff Management ──
      GoRoute(
        path: '/staff',
        builder: (_, __) => const StaffListPage(),
      ),
      GoRoute(
        path: '/staff/add',
        builder: (_, __) => StaffAddPage(),
      ),
      GoRoute(
        path: '/staff/bulk-import',
        builder: (_, s) => BulkImportStaffPage(
          collegeId: s.uri.queryParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/admissions',
        builder: (_, s) => AdmissionsPage(
          collegeId: s.pathParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/admissions',
        builder: (_, __) => const AdmissionsPage(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (_, __) => const NotificationsPage(),
      ),
      GoRoute(
        path: '/college/:collegeId/announcements',
        builder: (_, s) => AnnouncementsPage(
          collegeId: s.pathParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/college/:collegeId/events',
        builder: (_, s) => notif.EventsPage(
          collegeId: s.pathParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/staff/detail/:id',
        builder: (_, s) => StaffDetailPage(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/staff/edit/:id',
        builder: (_, s) => StaffEditPage(
          id: s.pathParameters['id']!,
          collegeId: s.uri.queryParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/staff/:id/teaching',
        builder: (_, s) => TeacherAssignmentPage(
          staffId: s.pathParameters['id']!,
          staffName: s.uri.queryParameters['name'] ?? 'Staff',
          collegeId: s.uri.queryParameters['collegeId'],
        ),
      ),

      // ── Feed (opened inside college admin shell via overlay) ──
      GoRoute(
        path: '/feeds',
        builder: (_, __) => const FeedsPage(),
      ),

      // ── Student Management ──
      GoRoute(
        path: '/students',
        builder: (_, __) => const StudentListPage(),
      ),
      GoRoute(
        path: '/students/add',
        builder: (_, __) => const StudentAddPage(),
      ),
      GoRoute(
        path: '/students/bulk-import',
        builder: (_, s) => BulkImportStudentsPage(
          collegeId: s.uri.queryParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/students/detail/:id',
        builder: (_, s) => StudentDetailPage(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/students/edit/:id',
        builder: (_, s) => StudentEditPage(id: s.pathParameters['id']!),
      ),

      // ── Misc admin / detail ──
      GoRoute(
        path: '/careers/create',
        builder: (_, __) => const CreateJobPage(),
      ),
      GoRoute(
        path: '/principal-radar',
        builder: (_, __) => const PrincipalRadarPage(),
      ),
      GoRoute(path: '/admin', builder: (_, __) => const AdminPanelPage()),
      GoRoute(path: '/ai-studio', builder: (_, __) => const AiStudioPage()),

      // ── Chat ──
      GoRoute(path: '/chat', builder: (_, __) => const ChatListPage()),
      GoRoute(
        path: '/chat/:id',
        builder: (_, s) => ChatDetailPage(
          partnerId: s.pathParameters['id']!,
          partnerName: s.uri.queryParameters['name'] ?? 'Chat',
        ),
      ),

      // ── Campus detail screens ──
      GoRoute(path: '/fees', builder: (context, state) => FeesDashboardPage(collegeId: state.uri.queryParameters['collegeId'])),
      GoRoute(path: '/attendance', builder: (_, s) => AttendancePage(collegeId: s.uri.queryParameters['collegeId'])),
      GoRoute(
        path: '/college/:collegeId/timetable',
        builder: (_, s) => TimetablePage(collegeId: s.pathParameters['collegeId']),
      ),
      GoRoute(path: '/daily-attendance', builder: (_, s) => DailyAttendancePage(collegeId: s.uri.queryParameters['collegeId'])),
      GoRoute(path: '/period-attendance', builder: (_, s) => PeriodAttendancePage(collegeId: s.uri.queryParameters['collegeId'])),
      GoRoute(path: '/student-attendance', builder: (_, s) => StudentAttendancePage(collegeId: s.uri.queryParameters['collegeId'])),
      GoRoute(path: '/staff-attendance', builder: (_, s) => StaffAttendancePage(collegeId: s.uri.queryParameters['collegeId'])),
      GoRoute(path: '/attendance-reports', builder: (_, s) => AttendanceReportsPage(collegeId: s.uri.queryParameters['collegeId'])),
      GoRoute(path: '/shortage-alerts', builder: (_, s) => ShortageAlertsPage(collegeId: s.uri.queryParameters['collegeId'])),
      GoRoute(path: '/attendance-settings', builder: (_, s) => AttendanceSettingsPage(collegeId: s.uri.queryParameters['collegeId'])),
      GoRoute(path: '/substitute-coverage', builder: (_, s) => SubstituteCoveragePage(collegeId: s.uri.queryParameters['collegeId'])),
      GoRoute(path: '/reports/substitute-coverage', builder: (_, s) => SubstituteCoverageReportPage(collegeId: s.uri.queryParameters['collegeId'])),

      // ── Careers ──
      GoRoute(
        path: '/careers/:id',
        builder: (_, s) => JobDetailsPage(
          jobId: s.pathParameters['id']!,
          collegeId: s.uri.queryParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/careers/:id/apply',
        builder: (_, s) => JobApplicationPage(
          jobId: s.pathParameters['id']!,
          collegeId: s.uri.queryParameters['collegeId'],
        ),
      ),
      GoRoute(
        path: '/careers/:id/applicants',
        builder: (_, s) => JobApplicantsPage(
          jobId: s.pathParameters['id']!,
          collegeId: s.uri.queryParameters['collegeId'],
        ),
      ),

      // ── Other ──
      GoRoute(path: '/bus', builder: (_, __) => const BusTrackingPage()),
      GoRoute(path: '/report-card', builder: (_, __) => const ReportCardPage()),
      GoRoute(path: '/digital-id', builder: (_, __) => const DigitalIdPage()),
      GoRoute(path: '/campus-twin', builder: (_, __) => const CampusTwinPage()),
    ],
  );
});

// ═══════════════════════════════════════════════════════════════════════════
// PLACEHOLDER PAGES (for staff add/edit/detail - implement as needed)
// ═══════════════════════════════════════════════════════════════════════════

class StaffEditPagePlaceholder extends ConsumerWidget {
  final String id;
  const StaffEditPagePlaceholder({super.key, required this.id});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,title: const Text('Edit Staff'), backgroundColor: AppColors.primary,),
      body: Center(child: Text('Staff Edit Page - ID: $id')),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// MODULE PLACEHOLDER PAGE (Super Admin enabled modules)
// ════════════════════════════════════════════════════════════════════════════

class ModulePlaceholderPage extends ConsumerWidget {
  final String collegeId;
  final String moduleName;
  const ModulePlaceholderPage({super.key, required this.collegeId, required this.moduleName});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(moduleName),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.construction_rounded, size: 64, color: AppColors.textMuted),
            const SizedBox(height: 16),
            Text(
              '$moduleName',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 8),
            Text(
              'Module under development',
              style: TextStyle(fontSize: 14, color: AppColors.textMuted),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Back to Dashboard'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textWhite,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
