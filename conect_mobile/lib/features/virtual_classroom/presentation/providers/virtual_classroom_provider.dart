import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/virtual_classroom_models.dart';
import '../../data/virtual_classroom_repository.dart';

final virtualClassroomRepositoryProvider =
    Provider<VirtualClassroomRepository>((ref) => VirtualClassroomRepository());

final virtualClassroomDashboardProvider =
    FutureProvider.autoDispose<VirtualClassroomDashboard>((ref) {
  return ref.read(virtualClassroomRepositoryProvider).dashboard();
});

final virtualClassroomCatalogProvider =
    FutureProvider.autoDispose<VirtualClassroomCatalog>((ref) {
  return ref.read(virtualClassroomRepositoryProvider).catalog();
});
