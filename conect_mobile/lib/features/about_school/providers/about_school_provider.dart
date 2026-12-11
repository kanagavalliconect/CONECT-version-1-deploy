
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/about_school_repository.dart';

final aboutSchoolRepositoryProvider =
    Provider<AboutSchoolRepository>((ref) {
  return AboutSchoolRepository();
});

final aboutSchoolProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final repository = ref.watch(aboutSchoolRepositoryProvider);

  return repository.getAboutSchool();
});
