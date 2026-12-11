import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/records_models.dart';
import '../../data/records_repository.dart';

/// Fee heads + scholarships for a college (null collegeId → token college).
final feeHeadsProvider = FutureProvider.family<
    ({List<FeeHead> heads, List<Scholarship> scholarships}), String?>(
  (ref, collegeId) =>
      recordsRepositoryProvider.feeHeads(overrideCollegeId: collegeId),
);

/// SGPA/CGPA summaries for one student.
final resultsProvider =
    FutureProvider.family<List<ResultSummary>, ({String studentId, String? collegeId})>(
  (ref, key) => recordsRepositoryProvider.results(
    key.studentId,
    overrideCollegeId: key.collegeId,
  ),
);

/// Full transcript for one student.
final transcriptProvider = FutureProvider.family<Transcript,
    ({String studentId, String? collegeId})>(
  (ref, key) => recordsRepositoryProvider.transcript(
    key.studentId,
    overrideCollegeId: key.collegeId,
  ),
);

/// Clinical rotations for a college (optionally filtered by student).
final rotationsProvider = FutureProvider.family<List<ClinicalRotation>,
    ({String? studentId, String? collegeId})>(
  (ref, key) => recordsRepositoryProvider.rotations(
    studentId: key.studentId,
    overrideCollegeId: key.collegeId,
  ),
);

/// Clinical assessments for a college (optionally filtered by student).
final assessmentsProvider = FutureProvider.family<List<ClinicalAssessment>,
    ({String? studentId, String? collegeId})>(
  (ref, key) => recordsRepositoryProvider.assessments(
    studentId: key.studentId,
    overrideCollegeId: key.collegeId,
  ),
);

/// Logbook entries for one rotation.
final logbookProvider = FutureProvider.family<List<LogbookEntry>,
    ({String rotationId, String? collegeId})>(
  (ref, key) => recordsRepositoryProvider.logbook(
    key.rotationId,
    overrideCollegeId: key.collegeId,
  ),
);