import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/student_repository.dart';
import '../../data/models/student_model.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

final studentRepositoryProvider = Provider<StudentRepository>((ref) {
  return StudentRepository();
});

final studentPageProvider = StateProvider<int>((ref) => 1);

final studentListProvider = FutureProvider<StudentPaginatedResult>((ref) async {
  final auth = ref.watch(authProvider);
  final page = ref.watch(studentPageProvider);
  final repo = ref.watch(studentRepositoryProvider);
  return repo.listStudents(page: page, take: 20);
});

/// Server-side student search (debounced by the caller via [studentSearchProvider]).
/// Holds the current query string; [studentSearchResultsProvider] reacts to it.
final studentSearchProvider = StateProvider<String>((ref) => '');

final studentSearchResultsProvider =
    FutureProvider<StudentPaginatedResult>((ref) async {
  final auth = ref.watch(authProvider);
  final query = ref.watch(studentSearchProvider).trim();
  final repo = ref.watch(studentRepositoryProvider);
  if (query.isEmpty) {
    return const StudentPaginatedResult(
      students: [],
      total: 0,
      page: 1,
      take: 20,
      totalPages: 0,
      hasNext: false,
      hasPrev: false,
    );
  }
  return repo.listStudents(search: query, page: 1, take: 20);
});

final studentStatsProvider = FutureProvider<StudentStatsModel>((ref) async {
  final auth = ref.watch(authProvider);
  final repo = ref.watch(studentRepositoryProvider);
  return repo.getStats();
});

/// Filter key for the class-wise student list (department + course/class +
/// semester). A record is used so the family caches correctly by value.
typedef ClassFilter = ({String department, String course, int semester});

/// Students that belong to a specific department / course (class) / semester.
/// Backed by the existing `GET /students?department=&course=&semester=` endpoint.
final classStudentsProvider =
    FutureProvider.family<StudentPaginatedResult, ClassFilter>(
        (ref, filter) async {
  final auth = ref.watch(authProvider);
  final repo = ref.watch(studentRepositoryProvider);
  return repo.listStudents(
    department: filter.department,
    course: filter.course,
    semester: filter.semester,
    page: 1,
    take: 100,
  );
});

final studentEnrollmentsProvider =
    FutureProvider.family<List<EnrollmentModel>, String>((ref, id) async {
  final auth = ref.watch(authProvider);
  final repo = ref.read(studentRepositoryProvider);
  return repo.listEnrollments(id);
});
