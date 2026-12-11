import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/timetable/timetable_repository.dart';

final timetableRepositoryProvider = Provider<TimetableRepository>((ref) {
  return TimetableRepository();
});