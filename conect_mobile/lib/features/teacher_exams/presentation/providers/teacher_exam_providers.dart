import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/teacher_exam_repository.dart';
import '../../../admin/data/repositories/exams_repository.dart';

// =======================================================
// SUBJECT TEACHER EXAM REPOSITORY
// =======================================================

final teacherExamRepositoryProvider =
    Provider<TeacherExamRepository>((ref) {
  return TeacherExamRepository();
});

// =======================================================
// SUBJECT TEACHER EXAM LIST
// =======================================================

final teacherExamsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return ref.read(teacherExamRepositoryProvider).getExams();
});

// =======================================================
// CLASS TEACHER REVIEW REPOSITORY
// =======================================================

final classTeacherReviewRepositoryProvider =
    Provider<ExamsRepository>((ref) {
  return ExamsRepository();
});

// =======================================================
// CLASS TEACHER CONSOLIDATED EXAM REVIEW
// =======================================================

final classTeacherExamReviewProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>(
  (ref, examId) async {
    return ref
        .read(classTeacherReviewRepositoryProvider)
        .classTeacherReview(examId);
  },
);

// =======================================================
// SUBJECT TEACHER EXAM DETAIL
// =======================================================

final teacherExamDetailProvider =
    FutureProvider.family<Map<String, dynamic>, String>(
  (ref, examId) async {
    return ref
        .read(teacherExamRepositoryProvider)
        .getExamDetail(examId);
  },
);