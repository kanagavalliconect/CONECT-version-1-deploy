import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../data/admissions_payment_api.dart';

final admissionsPaymentApiProvider =
    Provider<AdmissionsPaymentApi>((ref) {
  final dio = DioClient.instance.client;
  return AdmissionsPaymentApi(dio);
});

final admissionFeeProvider =
    FutureProvider.family<dynamic, String>((ref, applicationId) async {
  return ref
      .read(admissionsPaymentApiProvider)
      .getAdmissionFee(applicationId);
});

final admissionPaymentHistoryProvider =
    FutureProvider.family<dynamic, String>((ref, feeId) async {
  return ref
      .read(admissionsPaymentApiProvider)
      .getFeeDetails(feeId);
});

final admissionFeesProvider = FutureProvider<dynamic>((ref) async {
  return ref
      .read(admissionsPaymentApiProvider)
      .getFees();
});