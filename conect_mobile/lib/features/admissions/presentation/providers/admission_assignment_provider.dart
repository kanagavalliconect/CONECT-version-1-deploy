import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/admission_assignment_api.dart';
import '../../data/models/admission_assignment_model.dart';

final admissionAssignmentApiProvider = Provider<AdmissionAssignmentApi>(
  (ref) => AdmissionAssignmentApi(),
);

final myAdmissionAssignmentsProvider =
    FutureProvider<List<AdmissionAssignmentModel>>(
  (ref) => ref.read(admissionAssignmentApiProvider).getMyAssignments(),
);
