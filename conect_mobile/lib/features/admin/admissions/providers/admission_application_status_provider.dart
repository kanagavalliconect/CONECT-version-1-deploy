import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'admissions_payment_provider.dart';

final admissionApplicationStatusProvider =
    FutureProvider.family<dynamic, String>((ref, applicationId) async {
  final api = ref.read(admissionsPaymentApiProvider);

  return api.getApplication(applicationId);
});
