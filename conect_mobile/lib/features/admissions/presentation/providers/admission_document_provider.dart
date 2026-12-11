import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/admission_document_api.dart';
import '../../data/models/admission_document_model.dart';

final admissionDocumentApiProvider =
    Provider<AdmissionDocumentApi>((ref) {
  return AdmissionDocumentApi();
});

final admissionDocumentsProvider = FutureProvider.autoDispose.family<
    List<AdmissionDocumentModel>, String>(
  (ref, applicationId) async {
    final api = ref.watch(admissionDocumentApiProvider);
    return api.getDocuments(applicationId);
  },
);