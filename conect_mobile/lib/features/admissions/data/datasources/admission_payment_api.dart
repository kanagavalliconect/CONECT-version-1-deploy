import '../models/admission_payment_model.dart';

class AdmissionPaymentApi {
  Future<List<AdmissionPaymentModel>> getMyPayments() async => const [];

  Future<List<AdmissionPaymentModel>> getAllPayments({
    String? academicYear,
    String? status,
  }) async =>
      const [];

  Future<AdmissionPaymentSummary> getSummary(String academicYear) async =>
      const AdmissionPaymentSummary(
        applicationFee: 0,
        totalPaid: 0,
        balance: 0,
        paymentStatus: 'PENDING',
        payments: [],
      );

  Future<AdmissionPaymentSummary> getApplicationPayments(
    String applicationId,
  ) async =>
      const AdmissionPaymentSummary(
        applicationFee: 0,
        totalPaid: 0,
        balance: 0,
        paymentStatus: 'PENDING',
        payments: [],
      );

  Future<List<AdmissionPaymentModel>> getAdminPayments({
    String? status,
    String? academicYear,
  }) async =>
      const [];

  Future<Map<String, dynamic>> initiatePayment({
    required String applicationId,
    required double amount,
  }) async {
    throw UnsupportedError(
      'Admission payment initiation is not available in this API.',
    );
  }
}
