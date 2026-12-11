import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../data/models/dashboard_v3_models.dart'; // add at top

final schoolFeeCollectionProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authProvider).user;
  if (user == null) return [];
  final res = await DioClient.instance.client
      .get('/schools/${user.schoolId}/analytics/fee-collection');
  return (res.data as List).map((e) => Map<String, dynamic>.from(e)).toList();
});

final schoolAttendanceTrendProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authProvider).user;
  if (user == null) return [];
  final res = await DioClient.instance.client
      .get('/schools/${user.schoolId}/analytics/attendance-trend');
  return (res.data as List).map((e) => Map<String, dynamic>.from(e)).toList();
});

final schoolFeeStatusProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(authProvider).user;
  if (user == null) return [];
  final res = await DioClient.instance.client
      .get('/schools/${user.schoolId}/analytics/fee-status');
  return (res.data as List).map((e) => Map<String, dynamic>.from(e)).toList();
});

// Class-wise analytics
final classWiseAnalyticsProvider =
    FutureProvider.autoDispose<List<dynamic>>((ref) async {
  final res =
      await DioClient.instance.client.get('/admin/analytics/class-wise');
  return res.data as List;
});

final dashboardV3Provider =
    FutureProvider.autoDispose.family<DashboardV3, String>((ref, range) async {
  final res = await DioClient.instance.client.get(
    '/admin/analytics/v3/dashboard',
    queryParameters: {'range': range},
  );
  return DashboardV3.fromJson(res.data as Map<String, dynamic>);
});

final classWiseV3Provider =
    FutureProvider.autoDispose.family<List<ClassWiseRow>, String>(
  (ref, dateIso) async {
    final res = await DioClient.instance.client.get(
      '/admin/analytics/v3/class-wise',
      queryParameters: {'range': 'today'},
    );
    return (res.data as List)
        .map((e) => ClassWiseRow.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  },
);

final classWiseFeesV3Provider =
    FutureProvider.autoDispose<List<FeeClassRow>>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/fees/class-wise');
  return (res.data as List)
      .map((e) => FeeClassRow.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

final teachersSummaryV3Provider =
    FutureProvider.autoDispose<TeachersSummary>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/teachers/summary');
  return TeachersSummary.fromJson(res.data as Map<String, dynamic>);
});

final academicOverviewV3Provider =
    FutureProvider.autoDispose<AcademicOverview>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/academic/overview');
  return AcademicOverview.fromJson(res.data as Map<String, dynamic>);
});

final admissionsOverviewV3Provider =
    FutureProvider.autoDispose<AdmissionsOverview>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/admissions/overview');
  return AdmissionsOverview.fromJson(res.data as Map<String, dynamic>);
});

// Fee analytics
final feeAnalyticsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final res = await DioClient.instance.client.get('/admin/analytics/fees');
  return res.data as Map<String, dynamic>;
});

// Teacher attendance analytics
final teacherAttendanceAnalyticsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/teacher-attendance');
  return res.data as Map<String, dynamic>;
});

// Academic performance analytics
final academicAnalyticsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final res = await DioClient.instance.client.get('/admin/analytics/academic');
  return res.data as Map<String, dynamic>;
});

// Fee installments for a specific fee
final feeInstallmentsProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, feeId) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/fee-installments/$feeId');
  return res.data as Map<String, dynamic>;
});

// Smart alerts
final smartAlertsProvider =
    FutureProvider.autoDispose<List<dynamic>>((ref) async {
  final res = await DioClient.instance.client.get('/admin/analytics/alerts');
  return res.data as List;
});

// Dashboard V2 with date range support
final dashboardV2Provider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, range) async {
  final res = await DioClient.instance.client.get(
    '/admin/dashboard/v2',
    queryParameters: {'range': range},
  );
  return res.data as Map<String, dynamic>;
});
