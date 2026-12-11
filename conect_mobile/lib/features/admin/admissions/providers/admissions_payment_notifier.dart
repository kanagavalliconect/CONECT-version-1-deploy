
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/admissions_payment_api.dart';
import 'admissions_payment_provider.dart';

final admissionsPaymentNotifierProvider =
    StateNotifierProvider<AdmissionsPaymentNotifier, AsyncValue<void>>(
  (ref) => AdmissionsPaymentNotifier(
    ref.read(admissionsPaymentApiProvider),
  ),
);

class AdmissionsPaymentNotifier
    extends StateNotifier<AsyncValue<void>> {
  final AdmissionsPaymentApi api;

  AdmissionsPaymentNotifier(this.api)
      : super(const AsyncData(null));

  Future<dynamic> enrollStudent(String applicationId) async {
    state = const AsyncLoading();

    try {
      final result = await api.enrollStudent(applicationId);
      state = const AsyncData(null);
      return result;
    } catch (e, stack) {
      state = AsyncError(e, stack);
      rethrow;
    }
  }

  Future<dynamic> generateAdmissionFee({
    required String applicationId,
    required int amount,
  }) async {
    state = const AsyncLoading();

    try {
      final result = await api.generateAdmissionFee(
        applicationId: applicationId,
        amount: amount,
      );
      state = const AsyncData(null);
      return result;
    } catch (e, stack) {
      state = AsyncError(e, stack);
      rethrow;
    }
  }

  Future<dynamic> collectAdmissionFee({
    required String feeId,
    required int amount,
    required String paymentMode,
    String? note,
  }) async {
    state = const AsyncLoading();

    try {
      final result = await api.collectAdmissionFee(
        feeId: feeId,
        amount: amount,
        paymentMode: paymentMode,
        note: note,
      );
      state = const AsyncData(null);
      return result;
    } catch (e, stack) {
      state = AsyncError(e, stack);
      rethrow;
    }
  }

  Future<dynamic> verifyAdmissionPayment(
    String applicationId,
  ) async {
    state = const AsyncLoading();

    try {
      final result =
          await api.verifyAdmissionPayment(applicationId);
      state = const AsyncData(null);
      return result;
    } catch (e, stack) {
      state = AsyncError(e, stack);
      rethrow;
    }
  }
}
