import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/homework_models.dart';
import '../../data/repositories/homework_repository.dart';
import '../../../admin/data/models/timetable_model.dart';

final homeworkRepositoryProvider = Provider<HomeworkRepository>((ref) {
  return HomeworkRepository();
});

final homeworkAssignmentsProvider =
    FutureProvider<List<HomeworkAssignment>>((ref) async {
  return ref.read(homeworkRepositoryProvider).getAssignments();
});

final homeworkSubmissionsProvider =
    FutureProvider.family<List<HomeworkSubmission>, String>(
        (ref, assignmentId) async {
  return ref.read(homeworkRepositoryProvider).getSubmissions(assignmentId);
});

final homeworkOverviewProvider = FutureProvider<HomeworkOverview>((ref) async {
  return ref.read(homeworkRepositoryProvider).getOverview();
});

// TEACHER: Assigned classes
final teacherClassesProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return ref.read(homeworkRepositoryProvider).getTeacherClasses();
});


final teacherSubjectsProvider =
    FutureProvider<Map<String, dynamic>>((ref) async {
  return ref
      .read(homeworkRepositoryProvider)
      .getTeacherSubjectDetails();
});

final adminHomeworkAssignmentsProvider =
    FutureProvider<List<HomeworkAssignment>>((ref) async {
  return ref.read(homeworkRepositoryProvider).getAdminAssignments();
});

final adminHomeworkSubmissionsProvider =
    FutureProvider.family<List<HomeworkSubmission>, String>(
  (ref, assignmentId) async {
    return ref
        .read(homeworkRepositoryProvider)
        .getAdminSubmissions(assignmentId);
  },
);


final teacherTimetableProvider =
    FutureProvider<List<TimetableModel>>((ref) async {
  return ref
      .read(homeworkRepositoryProvider)
      .getTeacherTimetable();
});


final teacherClassStudentsProvider =
    FutureProvider.family<Map<String, dynamic>, String>(
  (ref, classRoomId) async {
    return ref
        .read(homeworkRepositoryProvider)
        .getTeacherClassStudents(classRoomId);
  },
);

final childHomeworkProvider =
    FutureProvider<List<HomeworkAssignment>>((ref) async {
  return ref.read(homeworkRepositoryProvider).getChildHomework();
});
