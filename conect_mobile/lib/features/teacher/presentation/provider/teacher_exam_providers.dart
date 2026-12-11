import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/exams_repository.dart';
import '../../../teacher_exams/data/repositories/teacher_exam_repository.dart';

final teacherExamRepositoryProvider =
    Provider<TeacherExamRepository>((ref) {
  return TeacherExamRepository();
});

final teacherExamsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return ref.read(teacherExamRepositoryProvider).getExams();
});

final classTeacherReviewRepositoryProvider =
    Provider<ExamsRepository>((ref) {
  return ExamsRepository();
});

final classTeacherExamReviewProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>(
  (ref, examId) async {
    return ref
        .watch(classTeacherReviewRepositoryProvider)
        .classTeacherReview(examId);
  },
);

final teacherExamDetailProvider =
    FutureProvider.family<Map<String, dynamic>, String>(
  (ref, examId) async {
    return ref
        .read(teacherExamRepositoryProvider)
        .getExamDetail(examId);
  },
);