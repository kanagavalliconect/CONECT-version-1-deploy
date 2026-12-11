import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/admission_evaluation_api.dart';
import '../../data/models/admission_evaluation_model.dart';

final admissionEvaluationApiProvider =
    Provider<AdmissionEvaluationApi>((ref) {
  return AdmissionEvaluationApi();
});

final applicationEvaluationsProvider = FutureProvider.family<
    List<AdmissionEvaluationModel>, String>((ref, applicationId) async {
  return ref
      .read(admissionEvaluationApiProvider)
      .getApplicationEvaluations(applicationId);
});

final myAdmissionEvaluationsProvider =
    FutureProvider<List<AdmissionEvaluationModel>>((ref) async {
  return ref
      .read(admissionEvaluationApiProvider)
      .getMyEvaluations();
});