
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/admission_reports_api.dart';
import '../../data/models/admission_report_model.dart';

final admissionReportsApiProvider =
    Provider<AdmissionReportsApi>((ref) {
  return AdmissionReportsApi();
});

final admissionReportsProvider =
    FutureProvider.family<AdmissionReportsData, String>(
  (ref, academicYear) {
    return ref
        .read(admissionReportsApiProvider)
        .getReports(academicYear: academicYear);
  },
);
