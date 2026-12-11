import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/timetable_model.dart';
import '../../data/repositories/timetable_repository.dart';

final timetableRepositoryProvider = Provider<TimetableRepository>((ref) {
  return TimetableRepository();
});

final timetableListProvider =
    FutureProvider.autoDispose.family<List<TimetableModel>, String?>(
  (ref, classRoomId) async {
    final repository = ref.watch(timetableRepositoryProvider);
    return repository.list(classRoomId: classRoomId);
  },
);

final timetableConfigurationProvider =
    FutureProvider.autoDispose.family<TimetableConfigurationModel, String>(
  (ref, classRoomId) async {
    final repository = ref.watch(timetableRepositoryProvider);
    return repository.configuration(classRoomId: classRoomId);
  },
);
