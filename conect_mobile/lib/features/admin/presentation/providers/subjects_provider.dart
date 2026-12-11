
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/subject_model.dart';
import '../../data/repositories/subjects_repository.dart';

final subjectsRepositoryProvider = Provider<SubjectsRepository>((ref) {
  return SubjectsRepository();
});

final subjectsListProvider =
    FutureProvider.autoDispose<List<SubjectModel>>((ref) async {
  final repository = ref.watch(subjectsRepositoryProvider);
  return repository.list();
});

final classSubjectsProvider = FutureProvider.autoDispose
    .family<List<ClassSubjectModel>, String>((ref, classRoomId) async {
  final repository = ref.watch(subjectsRepositoryProvider);
  return repository.getClassSubjects(classRoomId);
});

class EligibleTeachersParams {
  final String classRoomId;
  final String subjectId;

  const EligibleTeachersParams({
    required this.classRoomId,
    required this.subjectId,
  });

  @override
  bool operator ==(Object other) {
    return other is EligibleTeachersParams &&
        other.classRoomId == classRoomId &&
        other.subjectId == subjectId;
  }

  @override
  int get hashCode => Object.hash(classRoomId, subjectId);
}

final eligibleTeachersProvider = FutureProvider.autoDispose
    .family<List<EligibleTeacherModel>, EligibleTeachersParams>(
  (ref, params) async {
    final repository = ref.watch(subjectsRepositoryProvider);

    return repository.getEligibleTeachers(
      classRoomId: params.classRoomId,
      subjectId: params.subjectId,
    );
  },
);
