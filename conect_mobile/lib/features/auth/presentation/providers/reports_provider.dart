import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:conect_mobile/features/admin/data/reports_repository.dart';

final reportsRepoProvider = Provider((_) => ReportsRepository());

final overviewProvider = FutureProvider<Map<String, dynamic>>(
  (ref) => ref.watch(reportsRepoProvider).overview(),
);

final registrationTrendProvider = FutureProvider<List<Map<String, dynamic>>>(
  (ref) => ref.watch(reportsRepoProvider).registrationTrend(),
);

final usersByRoleProvider = FutureProvider<List<Map<String, dynamic>>>(
  (ref) => ref.watch(reportsRepoProvider).usersByRole(),
);

final feeCollectionProvider = FutureProvider<List<Map<String, dynamic>>>(
  (ref) => ref.watch(reportsRepoProvider).feeCollection(),
);

final attendanceTrendProvider = FutureProvider<List<Map<String, dynamic>>>(
  (ref) => ref.watch(reportsRepoProvider).attendanceTrend(),
);

final schoolsBreakdownProvider = FutureProvider<List<Map<String, dynamic>>>(
  (ref) => ref.watch(reportsRepoProvider).schools(),
);

final feeStatusProvider = FutureProvider<List<Map<String, dynamic>>>(
  (ref) => ref.watch(reportsRepoProvider).feeStatus(),
);
