import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/teacher_model.dart';
import '../../data/repositories/teachers_repository.dart';

final teachersRepositoryProvider = Provider<TeachersRepository>((ref) {
  return TeachersRepository();
});

final teachersSearchProvider = StateProvider<String>((ref) => '');

final teachersListProvider =
    FutureProvider.autoDispose<List<TeacherModel>>((ref) async {
  final search = ref.watch(teachersSearchProvider);
  final repo = ref.watch(teachersRepositoryProvider);
  return repo.list(search: search);
});

final teacherReplacementDirectoryProvider =
    FutureProvider.autoDispose<List<TeacherModel>>((ref) async {
  return ref.watch(teachersRepositoryProvider).list();
});

final teacherTransferHistoryProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.watch(teachersRepositoryProvider).transferHistory();
});

final teacherDetailProvider =
    FutureProvider.autoDispose.family<TeacherModel, String>((ref, id) async {
  final repo = ref.watch(teachersRepositoryProvider);
  return repo.detail(id);
});

final teacherPerformanceProvider = FutureProvider.autoDispose
    .family<TeacherPerformanceModel, String>((ref, id) async {
  final repo = ref.watch(teachersRepositoryProvider);
  return repo.performance(id);
});
