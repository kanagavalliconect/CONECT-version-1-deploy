import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/class_room_model.dart';
import '../../data/models/student_model.dart';
import '../../data/repositories/students_repository.dart';

final studentsRepositoryProvider = Provider<StudentsRepository>((ref) {
  return StudentsRepository();
});

class StudentsFilter {
  final String? search;
  final String? classRoomId;
  final String? status;
  final int page;

  const StudentsFilter({
    this.search,
    this.classRoomId,
    this.status,
    this.page = 1,
  });

  StudentsFilter copyWith({
    String? search,
    String? classRoomId,
    String? status,
    int? page,
    bool clearSearch = false,
    bool clearClass = false,
    bool clearStatus = false,
  }) {
    return StudentsFilter(
      search: clearSearch ? null : (search ?? this.search),
      classRoomId: clearClass ? null : (classRoomId ?? this.classRoomId),
      status: clearStatus ? null : (status ?? this.status),
      page: page ?? this.page,
    );
  }
}

final studentsFilterProvider =
    StateProvider<StudentsFilter>((ref) => const StudentsFilter());

final studentsListProvider =
    FutureProvider.autoDispose<StudentListPageResult>((ref) async {
  final filter = ref.watch(studentsFilterProvider);
  final repo = ref.watch(studentsRepositoryProvider);
  return repo.list(
    search: filter.search,
    classRoomId: filter.classRoomId,
    status: filter.status,
    page: filter.page,
  );
});

final studentDetailProvider =
    FutureProvider.autoDispose.family<StudentModel, String>((ref, id) async {
  final repo = ref.watch(studentsRepositoryProvider);
  return repo.detail(id);
});

final classesProvider =
    FutureProvider.autoDispose<List<ClassRoomModel>>((ref) async {
  final repo = ref.watch(studentsRepositoryProvider);
  return repo.classes();
});
