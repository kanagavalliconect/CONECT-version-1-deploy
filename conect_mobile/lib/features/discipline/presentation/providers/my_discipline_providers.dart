import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/discipline_repository.dart';
import 'discipline_providers.dart';

final myDisciplineReportsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repository = ref.watch(disciplineRepositoryProvider);

  return repository.getMyDisciplineReports();
});