import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/providers/auth_provider.dart';
import '../data/fees_models.dart';
import '../data/fees_repository.dart';
export '../data/fees_models.dart';

final feesRepositoryProvider = Provider<FeesRepository>((ref) {
  return FeesRepository();
});

typedef DashboardArgs = ({String collegeId, String? academicYear});
typedef ReportsArgs = ({String collegeId, String period, String? academicYear});
typedef StudentsArgs = ({String collegeId, String? search, String? status, String? department, String? academicYear, String? course, int? semester});
typedef ReceiptsArgs = ({String collegeId, String? search, String? status});

// Common report filters
typedef ReportFilters = ({
  String collegeId,
  String? academicYear,
  String? department,
  String? course,
  int? semester,
  String? feeType,
  String? fromDate,
  String? toDate,
  String? status,
  int? page,
  int? limit,
  String? sortBy,
  String? sortOrder,
});

typedef StudentStatementArgs = ({
  String collegeId,
  String? rollNumber,
  String? admissionNo,
  String? name,
  String? student,
  String? academicYear,
  int? semester,
  String? feeType,
  String? department,
  String? course,
});

// Dashboard (keyed by college + optional academic year)
final feesDashboardProvider =
    FutureProvider.family<FeesDashboard, DashboardArgs>((ref, args) {
  return ref.watch(feesRepositoryProvider).getDashboard(
        collegeId: args.collegeId,
        academicYear: args.academicYear,
      );
});

// Students / dues (keyed by filters)
final feesStudentsProvider =
    FutureProvider.family<FeeStudentsResult, StudentsArgs>((ref, args) {
  return ref.watch(feesRepositoryProvider).getStudents(
        collegeId: args.collegeId,
        search: args.search,
        status: args.status,
        department: args.department,
        academicYear: args.academicYear,
        course: args.course,
        semester: args.semester,
      );
});

// Receipts
final feesReceiptsProvider =
    FutureProvider.family<ReceiptsResult, ReceiptsArgs>((ref, args) {
  return ref.watch(feesRepositoryProvider).getReceipts(
        collegeId: args.collegeId,
        search: args.search,
        status: args.status,
      );
});

// Reports (period-keyed)
final feesReportsProvider =
    FutureProvider.family<FeesReport, ReportsArgs>((ref, args) {
  return ref.watch(feesRepositoryProvider).getReports(
        collegeId: args.collegeId,
        period: args.period,
        academicYear: args.academicYear,
      );
});

// 1. Fee Collection Report
final feeCollectionReportProvider =
    FutureProvider.family<FeeCollectionReport, ReportFilters>((ref, args) {
  return ref.watch(feesRepositoryProvider).getFeeCollectionReport(
        collegeId: args.collegeId,
        academicYear: args.academicYear,
        department: args.department,
        course: args.course,
        semester: args.semester,
        feeType: args.feeType,
        fromDate: args.fromDate,
        toDate: args.toDate,
        page: args.page ?? 1,
        limit: args.limit ?? 50,
        sortBy: args.sortBy,
        sortOrder: args.sortOrder,
      );
});

// 2. Pending Fees Report
final pendingFeesReportProvider =
    FutureProvider.family<PendingFeesReport, ReportFilters>((ref, args) {
  return ref.watch(feesRepositoryProvider).getPendingFeesReport(
        collegeId: args.collegeId,
        academicYear: args.academicYear,
        department: args.department,
        course: args.course,
        semester: args.semester,
        feeType: args.feeType,
        page: args.page ?? 1,
        limit: args.limit ?? 50,
      );
});

// 3. Student-wise Fee Report
final studentWiseFeeReportProvider =
    FutureProvider.family<StudentWiseFeeReport, ReportFilters>((ref, args) {
  return ref.watch(feesRepositoryProvider).getStudentWiseFeeReport(
        collegeId: args.collegeId,
        academicYear: args.academicYear,
        department: args.department,
        course: args.course,
        semester: args.semester,
        feeType: args.feeType,
        page: args.page ?? 1,
        limit: args.limit ?? 50,
      );
});

// 4. Individual Student Fee Statement
final individualStudentFeeStatementProvider =
    FutureProvider.family<IndividualStudentFeeStatement, StudentStatementArgs>((ref, args) {
  return ref.watch(feesRepositoryProvider).getIndividualStudentFeeStatement(
        collegeId: args.collegeId,
        rollNumber: args.rollNumber,
        admissionNo: args.admissionNo,
        name: args.name,
        student: args.student,
        academicYear: args.academicYear,
        semester: args.semester,
        feeType: args.feeType,
        department: args.department,
        course: args.course,
      );
});

// 4b. Student Fee Statements (department / course / semester wise report list)
final studentFeeStatementsProvider =
    FutureProvider.family<StudentFeeStatementsResponse, StudentStatementArgs>((ref, args) {
  return ref.watch(feesRepositoryProvider).getStudentFeeStatements(
        collegeId: args.collegeId,
        rollNumber: args.rollNumber,
        admissionNo: args.admissionNo,
        name: args.name,
        student: args.student,
        academicYear: args.academicYear,
        semester: args.semester,
        feeType: args.feeType,
        department: args.department,
        course: args.course,
      );
});

// 5. Date-wise Transaction Report
final dateWiseTransactionReportProvider =
    FutureProvider.family<DateWiseTransactionReport, ReportFilters>((ref, args) {
  return ref.watch(feesRepositoryProvider).getDateWiseTransactionReport(
        collegeId: args.collegeId,
        fromDate: args.fromDate,
        toDate: args.toDate,
        status: args.status,
        page: args.page ?? 1,
        limit: args.limit ?? 50,
      );
});

// 6. Concession & Scholarship Report
final concessionScholarshipReportProvider =
    FutureProvider.family<ConcessionScholarshipReport, ReportFilters>((ref, args) {
  return ref.watch(feesRepositoryProvider).getConcessionScholarshipReport(
        collegeId: args.collegeId,
        academicYear: args.academicYear,
        department: args.department,
        course: args.course,
        semester: args.semester,
        page: args.page ?? 1,
        limit: args.limit ?? 50,
      );
});

// 7. Refund Report
final refundReportProvider =
    FutureProvider.family<RefundReport, ReportFilters>((ref, args) {
  return ref.watch(feesRepositoryProvider).getRefundReport(
        collegeId: args.collegeId,
        fromDate: args.fromDate,
        toDate: args.toDate,
        status: args.status,
        page: args.page ?? 1,
        limit: args.limit ?? 50,
      );
});

// 8. Advance Payment Report
final advancePaymentReportProvider =
    FutureProvider.family<AdvancePaymentReport, ReportFilters>((ref, args) {
  return ref.watch(feesRepositoryProvider).getAdvancePaymentReport(
        collegeId: args.collegeId,
        academicYear: args.academicYear,
        department: args.department,
        course: args.course,
        semester: args.semester,
        page: args.page ?? 1,
        limit: args.limit ?? 50,
      );
});

// Advance Payments list
final advancePaymentsProvider =
    FutureProvider.family<Map<String, dynamic>, ({
      String collegeId,
      String? fromDate,
      String? toDate,
      String? status,
      int page,
      int limit,
    })>((ref, args) {
  return ref.watch(feesRepositoryProvider).listAdvancePayments(
        collegeId: args.collegeId,
        fromDate: args.fromDate,
        toDate: args.toDate,
        status: args.status,
        page: args.page,
        limit: args.limit,
      );
});

// Settings
final feeSettingsProvider =
    FutureProvider.family<FeeSettings, String>((ref, collegeId) {
  return ref.watch(feesRepositoryProvider).getSettings(collegeId);
});

// Filter options (distinct academic years, departments, courses, semesters)
final feesFiltersProvider =
    FutureProvider.family<FeesFilters, String>((ref, collegeId) {
  return ref.watch(feesRepositoryProvider).getFilters(collegeId);
});

// ── Shared academic year across all fees pages ──────────────
// Auto-initializes from fees filters on first read so every page
// (including reports navigated directly) has a valid year.
final feesAcademicYearProvider = StateNotifierProvider<FeesAcademicYearNotifier, String?>((ref) {
  final collegeId = ref.watch(authProvider).user?.collegeId ?? '';
  final repo = ref.read(feesRepositoryProvider);
  final notifier = FeesAcademicYearNotifier(collegeId, repo);
  if (collegeId.isNotEmpty) notifier.initialize();
  return notifier;
});

class FeesAcademicYearNotifier extends StateNotifier<String?> {
  final String collegeId;
  final FeesRepository repo;
  FeesAcademicYearNotifier(this.collegeId, this.repo) : super(null);

  Future<void> initialize() async {
    if (state != null) return;
    try {
      final filters = await repo.getFilters(collegeId);
      if (filters.academicYears.isNotEmpty && mounted) {
        state = filters.academicYears.first;
      }
    } catch (_) {}
  }

  void setYear(String? year) => state = year;
}
