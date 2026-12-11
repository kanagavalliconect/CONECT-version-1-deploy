
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/admission_payment_api.dart';
import '../../data/models/admission_payment_model.dart';

final admissionPaymentApiProvider =
    Provider<AdmissionPaymentApi>((ref) {
  return AdmissionPaymentApi();
});

final myAdmissionPaymentsProvider =
    FutureProvider<List<AdmissionPaymentModel>>((ref) {
  return ref.read(admissionPaymentApiProvider).getMyPayments();
});

final admissionApplicationPaymentsProvider =
    FutureProvider.family<AdmissionPaymentSummary, String>(
  (ref, applicationId) {
    return ref
        .read(admissionPaymentApiProvider)
        .getApplicationPayments(applicationId);
  },
);

class AdminPaymentFilter {
  final String status;
  final String academicYear;

  const AdminPaymentFilter({
    this.status = 'ALL',
    required this.academicYear,
  });

  @override
  bool operator ==(Object other) {
    return other is AdminPaymentFilter &&
        other.status == status &&
        other.academicYear == academicYear;
  }

  @override
  int get hashCode => Object.hash(status, academicYear);
}

final adminAdmissionPaymentsProvider =
    FutureProvider.family<List<AdmissionPaymentModel>, AdminPaymentFilter>(
  (ref, filter) {
    return ref.read(admissionPaymentApiProvider).getAdminPayments(
          status: filter.status,
          academicYear: filter.academicYear,
        );
  },
);
