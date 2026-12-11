import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/substitutions/substitution_repository.dart';

final substitutionRepositoryProvider = Provider<SubstitutionRepository>((ref) {
  return SubstitutionRepository();
});

// ────────────────────────────────────────────────────────────────
//  Staff options — keyed by collegeId
// ────────────────────────────────────────────────────────────────
final substitutionStaffOptionsProvider =
    FutureProvider.family<List<StaffOption>, String>((ref, collegeId) {
  return ref.read(substitutionRepositoryProvider).getStaffOptions(collegeId: collegeId);
});

// ────────────────────────────────────────────────────────────────
//  Subject options — keyed by collegeId + offeringId + semesterId
// ────────────────────────────────────────────────────────────────
final substitutionSubjectOptionsProvider =
    FutureProvider.family<List<SubjectOption>, ({
      String collegeId,
      String courseOfferingId,
      String semesterId,
    })>((ref, args) {
  return ref.read(substitutionRepositoryProvider).getSubjectOptions(
        collegeId: args.collegeId,
        courseOfferingId: args.courseOfferingId,
        semesterId: args.semesterId,
      );
});

// ────────────────────────────────────────────────────────────────
//  Timetable slots for a date — keyed by collegeId + date
// ────────────────────────────────────────────────────────────────
final substitutionTimetableSlotsProvider =
    FutureProvider.family<List<TimetableSlot>, ({
      String collegeId,
      String date,
    })>((ref, args) {
  return ref.read(substitutionRepositoryProvider).getTimetableSlots(
        collegeId: args.collegeId,
        date: args.date,
      );
});

// ────────────────────────────────────────────────────────────────
//  Substitutions list (admin)
// ────────────────────────────────────────────────────────────────
final substitutionListProvider =
    FutureProvider.family<SubstitutionsPageResponse, ({
      String collegeId,
      String? fromDate,
      String? toDate,
      String? date,
      String? status,
      String? staffId,
      String? courseOfferingId,
      String? semesterId,
      int page,
      int limit,
    })>((ref, args) {
  return ref.read(substitutionRepositoryProvider).list(
        collegeId: args.collegeId,
        fromDate: args.fromDate,
        toDate: args.toDate,
        date: args.date,
        status: args.status,
        staffId: args.staffId,
        courseOfferingId: args.courseOfferingId,
        semesterId: args.semesterId,
        page: args.page,
        limit: args.limit,
      );
    });

// ────────────────────────────────────────────────────────────────
//  Substitute Coverage Report
// ────────────────────────────────────────────────────────────────
final substituteCoverageReportProvider =
    FutureProvider.family<List<SubstituteCoverageReportItem>, ({
      String collegeId,
      String? fromDate,
      String? toDate,
      String? date,
      String? courseOfferingId,
      String? semesterId,
      String? subjectId,
      String? staffId,
    })>((ref, args) {
  return ref.read(substitutionRepositoryProvider).getSubstituteCoverageReport(
        collegeId: args.collegeId,
        fromDate: args.fromDate,
        toDate: args.toDate,
        date: args.date,
        courseOfferingId: args.courseOfferingId,
        semesterId: args.semesterId,
        subjectId: args.subjectId,
        staffId: args.staffId,
      );
});

// ────────────────────────────────────────────────────────────────
//  My substitutions (faculty)
// ────────────────────────────────────────────────────────────────
final mySubstitutionsListProvider =
    FutureProvider.family<SubstitutionsPageResponse, ({
      String collegeId,
      String? fromDate,
      String? toDate,
      String? date,
      String? status,
      int page,
      int limit,
    })>((ref, args) {
  return ref.read(substitutionRepositoryProvider).mine(
        collegeId: args.collegeId,
        fromDate: args.fromDate,
        toDate: args.toDate,
        date: args.date,
        status: args.status,
        page: args.page,
        limit: args.limit,
      );
});
