
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/exam_models.dart';
import '../../data/repositories/exams_repository.dart';

final adminExamReviewRepositoryProvider =
    Provider<ExamsRepository>((ref) {
  return ExamsRepository();
});

final adminExamReviewExamsProvider =
    FutureProvider<List<ExamModel>>((ref) async {
  return ref.read(adminExamReviewRepositoryProvider).list();
});

final adminExamReviewProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>(
  (ref, examId) async {
    return ref
        .read(adminExamReviewRepositoryProvider)
        .adminExamReview(examId);
  },
);
