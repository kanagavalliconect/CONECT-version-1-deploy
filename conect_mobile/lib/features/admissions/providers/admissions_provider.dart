
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/admissions_repository.dart';

final admissionsRepositoryProvider = Provider<AdmissionsRepository>((ref) {
  return AdmissionsRepository();
});

/// Admission dashboard data.
final admissionDashboardProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final repository = ref.watch(admissionsRepositoryProvider);
  return repository.getDashboard();
});

/// All admission applications.
final admissionsListProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final repository = ref.watch(admissionsRepositoryProvider);
  return repository.getAdmissions();
});

/// Filtered admission applications.
final filteredAdmissionsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String?>((ref, status) async {
  final repository = ref.watch(admissionsRepositoryProvider);
  return repository.getAdmissions(status: status);
});

/// Individual admission application.
final admissionDetailsProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, id) async {
  final repository = ref.watch(admissionsRepositoryProvider);
  return repository.getAdmissionById(id);
});

/// Create admission application.
final createAdmissionProvider =
    Provider<Future<Map<String, dynamic>> Function(Map<String, dynamic>)>(
        (ref) {
  final repository = ref.watch(admissionsRepositoryProvider);

  return (data) async {
    final result = await repository.createAdmission(data: data);

    ref.invalidate(admissionDashboardProvider);
    ref.invalidate(admissionsListProvider);
    ref.invalidate(filteredAdmissionsProvider);

    return result;
  };
});

/// Update admission application status.
final updateAdmissionStatusProvider = Provider<
    Future<Map<String, dynamic>> Function({
      required String id,
      required String status,
      String? rejectionReason,
    })>((ref) {
  final repository = ref.watch(admissionsRepositoryProvider);

  return ({
    required String id,
    required String status,
    String? rejectionReason,
  }) async {
    final result = await repository.updateAdmissionStatus(
      id: id,
      status: status,
      rejectionReason: rejectionReason,
    );

    ref.invalidate(admissionDashboardProvider);
    ref.invalidate(admissionsListProvider);
    ref.invalidate(filteredAdmissionsProvider);
    ref.invalidate(admissionDetailsProvider(id));

    return result;
  };
});
