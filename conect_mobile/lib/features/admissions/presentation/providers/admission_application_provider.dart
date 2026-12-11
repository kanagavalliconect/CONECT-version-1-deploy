import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/admission_application_api.dart';
import '../../data/models/admission_application_model.dart';

final admissionApplicationApiProvider =
    Provider<AdmissionApplicationApi>((ref) {
  return AdmissionApplicationApi();
});

class ApplicationFilter {
  final String search;
  final String status;

  const ApplicationFilter({
    this.search = '',
    this.status = 'ALL',
  });

  ApplicationFilter copyWith({
    String? search,
    String? status,
  }) {
    return ApplicationFilter(
      search: search ?? this.search,
      status: status ?? this.status,
    );
  }
}

final admissionApplicationFilterProvider =
    StateProvider<ApplicationFilter>((ref) {
  return const ApplicationFilter();
});

final admissionApplicationsProvider =
    FutureProvider.autoDispose<List<AdmissionApplicationModel>>(
  (ref) async {
    final filter = ref.watch(admissionApplicationFilterProvider);
    final api = ref.watch(admissionApplicationApiProvider);

    return api.getApplications(
      search: filter.search,
      status: filter.status,
    );
  },
);

final admissionApplicationDetailsProvider =
    FutureProvider.autoDispose.family<
        AdmissionApplicationModel, String>(
  (ref, id) async {
    final api = ref.watch(admissionApplicationApiProvider);
    return api.getApplication(id);
  },
);