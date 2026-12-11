
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/exam_models.dart';
import '../../data/repositories/exams_repository.dart';

// ==================================================
// REPOSITORY
// ==================================================

final examsRepositoryProvider = Provider<ExamsRepository>((ref) {
  return ExamsRepository();
});

// ==================================================
// EXAM LIST
// ==================================================

final examsListProvider =
    FutureProvider.autoDispose<List<ExamModel>>((ref) async {
  return ref.watch(examsRepositoryProvider).list();
});

// ==================================================
// EXAM CLASSES
// ==================================================

final examClassesProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, examId) async {
  return ref.watch(examsRepositoryProvider).listClasses(examId);
});

// ==================================================
// CLASS PARAMETERS
// ==================================================

class ExamClassParams {
  final String examId;
  final String classRoomId;

  const ExamClassParams({
    required this.examId,
    required this.classRoomId,
  });

  @override
  bool operator ==(Object other) =>
      other is ExamClassParams &&
      other.examId == examId &&
      other.classRoomId == classRoomId;

  @override
  int get hashCode => Object.hash(examId, classRoomId);
}

// ==================================================
// CLASS-WISE EXAM DETAIL
// ==================================================

final examClassDetailProvider = FutureProvider.autoDispose
    .family<ExamDetailModel, ExamClassParams>((ref, params) async {
  return ref.watch(examsRepositoryProvider).classDetail(
        examId: params.examId,
        classRoomId: params.classRoomId,
      );
});

// ==================================================
// LEGACY EXAM DETAIL
// ==================================================

final examDetailProvider =
    FutureProvider.autoDispose.family<ExamDetailModel, String>(
  (ref, examId) async {
    return ref.watch(examsRepositoryProvider).detail(examId);
  },
);

// ==================================================
// ANALYTICS PARAMETERS
// ==================================================

class ExamAnalyticsParams {
  final String examId;
  final String? classRoomId;

  const ExamAnalyticsParams({
    required this.examId,
    this.classRoomId,
  });

  @override
  bool operator ==(Object other) =>
      other is ExamAnalyticsParams &&
      other.examId == examId &&
      other.classRoomId == classRoomId;

  @override
  int get hashCode => Object.hash(examId, classRoomId);
}

// ==================================================
// EXAM-WIDE ANALYTICS
// Existing ExamAnalyticsPage uses String
// ==================================================

final examAnalyticsProvider = FutureProvider.autoDispose
    .family<ExamAnalyticsModel, String>((ref, examId) async {
  return ref.watch(examsRepositoryProvider).analytics(examId);
});

// ==================================================
// CLASS-WISE ANALYTICS
// ExamDetailPage uses ExamAnalyticsParams
// ==================================================

final examClassAnalyticsProvider = FutureProvider.autoDispose
    .family<ExamAnalyticsModel, ExamAnalyticsParams>((ref, params) async {
  return ref.watch(examsRepositoryProvider).analytics(
        params.examId,
        classRoomId: params.classRoomId,
      );
});

// ==================================================
// REPORT CARD PARAMETERS
// ==================================================

class ReportCardParams {
  final String examId;
  final String studentProfileId;

  const ReportCardParams({
    required this.examId,
    required this.studentProfileId,
  });

  @override
  bool operator ==(Object other) =>
      other is ReportCardParams &&
      other.examId == examId &&
      other.studentProfileId == studentProfileId;

  @override
  int get hashCode => Object.hash(examId, studentProfileId);
}

// ==================================================
// REPORT CARD
// ==================================================

final reportCardProvider = FutureProvider.autoDispose
    .family<ReportCardModel, ReportCardParams>((ref, params) async {
  return ref.watch(examsRepositoryProvider).reportCard(
        params.examId,
        params.studentProfileId,
      );
});
