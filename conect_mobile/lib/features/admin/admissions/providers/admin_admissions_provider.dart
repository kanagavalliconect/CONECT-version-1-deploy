import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'admissions_payment_provider.dart';

class AdminAdmissionsFilter {
  const AdminAdmissionsFilter({this.status, this.search});

  final String? status;
  final String? search;

  @override
  bool operator ==(Object other) =>
      other is AdminAdmissionsFilter &&
      other.status == status &&
      other.search == search;

  @override
  int get hashCode => Object.hash(status, search);
}

final adminAdmissionsProvider =
    FutureProvider.family<dynamic, AdminAdmissionsFilter>(
  (ref, filters) async {
    final api = ref.read(admissionsPaymentApiProvider);

    return api.getApplications(
      status: filters.status,
      search: filters.search,
    );
  },
);
