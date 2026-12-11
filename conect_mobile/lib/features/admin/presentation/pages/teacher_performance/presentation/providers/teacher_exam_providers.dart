import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/exams_repository.dart';

final classTeacherReviewRepositoryProvider =
    Provider<ExamsRepository>((ref) {
  return ExamsRepository();
});

final classTeacherExamReviewProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>(
  (ref, examId) async {
    return ref
        .read(classTeacherReviewRepositoryProvider)
        .classTeacherReview(examId);
  },
);