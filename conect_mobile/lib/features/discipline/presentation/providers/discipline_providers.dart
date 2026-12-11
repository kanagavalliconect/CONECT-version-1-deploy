
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/discipline_repository.dart';

final disciplineRepositoryProvider =
    Provider<DisciplineRepository>((ref) {
  return DisciplineRepository();
});

final disciplineStudentsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repository = ref.watch(disciplineRepositoryProvider);
  return repository.getTeacherStudents();
});

final teacherDisciplineReportsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repository = ref.watch(disciplineRepositoryProvider);
  return repository.getTeacherReports();
});
