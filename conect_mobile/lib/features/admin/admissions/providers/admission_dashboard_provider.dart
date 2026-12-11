import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/admission_dashboard_api.dart';

final admissionDashboardApiProvider =
    Provider<AdmissionDashboardApi>((ref) {
  return AdmissionDashboardApi();
});

final admissionDashboardProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final api = ref.watch(admissionDashboardApiProvider);

  return api.getDashboard();
});