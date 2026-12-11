import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/teacher_performance_models.dart';
import '../../data/repositories/teacher_performance_repository.dart';
import '../../data/models/teacher_performance_models.dart';
import '../../data/repositories/teacher_performance_repository.dart';

final teacherPerformanceRepositoryProvider =
    Provider<TeacherPerformanceRepository>((ref) {
  return TeacherPerformanceRepository();
});

final teacherPerformanceDashboardProvider =
    FutureProvider.autoDispose<TeacherPerformanceDashboardModel>((ref) async {
  return ref.watch(teacherPerformanceRepositoryProvider).dashboard();
});

final teacherPerformanceDetailProvider = FutureProvider.autoDispose
    .family<TeacherPerformanceDetailModel, String>((ref, id) async {
  return ref.watch(teacherPerformanceRepositoryProvider).detail(id);
});

final classResultsProvider =
    FutureProvider.autoDispose<ClassResultsModel>((ref) async {
  return ref.watch(teacherPerformanceRepositoryProvider).classResults();
});

final monthlyPerformanceProvider = FutureProvider.autoDispose
    .family<MonthlyPerformanceModel, String>((ref, month) async {
  return ref.watch(teacherPerformanceRepositoryProvider).monthly(month);
});
