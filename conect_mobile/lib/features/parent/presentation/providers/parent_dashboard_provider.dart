
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/parent_dashboard_model.dart';
import '../../data/repositories/parent_dashboard_repository.dart';

final parentDashboardRepositoryProvider =
    Provider<ParentDashboardRepository>((ref) {
  return ParentDashboardRepository();
});

// Parent dashboard.
final parentDashboardProvider =
    FutureProvider.family<ParentDashboardModel, String>((ref, studentId) async {
  final repository = ref.watch(parentDashboardRepositoryProvider);
  return repository.getDashboard(studentId: studentId);
});

// Children linked to the logged-in parent.
final parentChildrenProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repository = ref.watch(parentDashboardRepositoryProvider);
  return repository.getChildren();
});

// Currently selected child.
final selectedParentChildIdProvider =
    StateProvider<String?>((ref) => null);

// Selected child's homework and submissions.
final parentHomeworkProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>(
  (ref, studentId) async {
    final repository = ref.watch(parentDashboardRepositoryProvider);
    return repository.getHomework(studentId);
  },
);

// Selected child's report card and exam results.
final parentReportCardProvider =
    FutureProvider.family<Map<String, dynamic>, String>(
  (ref, studentId) async {
    final repository = ref.watch(parentDashboardRepositoryProvider);
    return repository.getReportCard(studentId);
  },
);

// Selected child's timetable.
final parentTimetableProvider =
    FutureProvider.family<Map<String, dynamic>, String>(
  (ref, studentId) async {
    final repository = ref.watch(parentDashboardRepositoryProvider);
    return repository.getTimetable(studentId, weekly: true);
  },
);

final parentDailyTimetableProvider = FutureProvider.family<
    Map<String, dynamic>, ({String studentId, int dayOfWeek})>((ref, query) async {
  final repository = ref.watch(parentDashboardRepositoryProvider);
  return repository.getTimetable(
    query.studentId,
    dayOfWeek: query.dayOfWeek,
  );
});
