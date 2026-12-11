import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/admission_schedule_api.dart';
import '../../data/models/admission_exam_model.dart';
import '../../data/models/admission_interview_model.dart';

final admissionScheduleApiProvider =
    Provider<AdmissionScheduleApi>((ref) {
  return AdmissionScheduleApi();
});

final applicationExamsProvider = FutureProvider.family<
    List<AdmissionExamModel>, String>((ref, applicationId) {
  return ref
      .read(admissionScheduleApiProvider)
      .getApplicationExams(applicationId);
});

final teacherAdmissionExamsProvider =
    FutureProvider<List<AdmissionExamModel>>((ref) {
  return ref
      .read(admissionScheduleApiProvider)
      .getMyTeacherExams();
});

final studentAdmissionExamsProvider =
    FutureProvider<List<AdmissionExamModel>>((ref) {
  return ref
      .read(admissionScheduleApiProvider)
      .getMyStudentExams();
});

final applicationInterviewsProvider = FutureProvider.family<
    List<AdmissionInterviewModel>, String>((ref, applicationId) {
  return ref
      .read(admissionScheduleApiProvider)
      .getApplicationInterviews(applicationId);
});

final teacherAdmissionInterviewsProvider =
    FutureProvider<List<AdmissionInterviewModel>>((ref) {
  return ref
      .read(admissionScheduleApiProvider)
      .getMyTeacherInterviews();
});

final studentAdmissionInterviewsProvider =
    FutureProvider<List<AdmissionInterviewModel>>((ref) {
  return ref
      .read(admissionScheduleApiProvider)
      .getMyStudentInterviews();
});