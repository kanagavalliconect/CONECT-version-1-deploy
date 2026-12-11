import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../data/models/chart_models.dart';

// Chart 1
final attendanceDonutProvider =
    FutureProvider.autoDispose<List<NamedValue>>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/charts/attendance-donut');
  return (res.data as List)
      .map((e) => NamedValue.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

// Chart 2
final classStrengthBarProvider =
    FutureProvider.autoDispose<List<ClassStrengthRow>>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/charts/class-strength');
  return (res.data as List)
      .map((e) => ClassStrengthRow.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

// Chart 3
final classAttendanceStackedProvider =
    FutureProvider.autoDispose<List<ClassAttendanceRow>>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/charts/class-attendance');
  return (res.data as List)
      .map((e) => ClassAttendanceRow.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

// Chart 4
final feeStatusDonutProvider =
    FutureProvider.autoDispose<List<NamedValue>>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/charts/fee-status-donut');
  return (res.data as List)
      .map((e) => NamedValue.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

// Chart 5
final feeProgressRingProvider =
    FutureProvider.autoDispose<FeeProgress>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/charts/fee-progress-ring');
  return FeeProgress.fromJson(Map<String, dynamic>.from(res.data as Map));
});

// Chart 6
final attendanceTrendProvider =
    FutureProvider.autoDispose<List<TrendPoint>>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/charts/attendance-trend');
  return (res.data as List)
      .map((e) => TrendPoint.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

// Chart 7
final feeMonthlyProvider =
    FutureProvider.autoDispose<List<MonthlyPoint>>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/charts/fee-monthly');
  return (res.data as List)
      .map((e) => MonthlyPoint.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

// Chart 8
final teacherAttendanceBarProvider =
    FutureProvider.autoDispose<List<NamedValue>>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/charts/teacher-attendance');
  return (res.data as List)
      .map((e) => NamedValue.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

// Chart 9
final academicResultsBarProvider =
    FutureProvider.autoDispose<List<AcademicBar>>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/charts/academic-results');
  return (res.data as List)
      .map((e) => AcademicBar.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

// Chart 10
final admissionsFunnelProvider =
    FutureProvider.autoDispose<List<FunnelStage>>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/charts/admissions-funnel');
  return (res.data as List)
      .map((e) => FunnelStage.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

// Operations panel (§6)
final operationsPanelProvider =
    FutureProvider.autoDispose<OperationsPanel>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/operations/panel');
  return OperationsPanel.fromJson(Map<String, dynamic>.from(res.data as Map));
});

// Heatmap (§15.3)
final attendanceHeatmapProvider =
    FutureProvider.autoDispose<HeatmapData>((ref) async {
  final res = await DioClient.instance.client
      .get('/admin/analytics/v3/heatmap/attendance');
  return HeatmapData.fromJson(Map<String, dynamic>.from(res.data as Map));
});

// Class comparison (§15.2)
final classComparisonProvider = FutureProvider.autoDispose
    .family<List<ClassComparisonRow>, List<String>>((ref, ids) async {
  final res = await DioClient.instance.client.get(
    '/admin/analytics/v3/comparison/classes',
    queryParameters: {'ids': ids.join(',')},
  );
  return (res.data as List)
      .map((e) => ClassComparisonRow.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});
