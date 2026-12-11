
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/admission_enquiry_api.dart';
import '../../data/models/admission_enquiry_model.dart';

/// Provides the Admission Enquiry API client.
final admissionEnquiryApiProvider = Provider<AdmissionEnquiryApi>((ref) {
  return AdmissionEnquiryApi();
});

/// Filters used to fetch admission enquiries.
class AdmissionEnquiryFilter {
  final String status;
  final String search;
  final String academicYear;

  const AdmissionEnquiryFilter({
    this.status = 'ALL',
    this.search = '',
    required this.academicYear,
  });

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AdmissionEnquiryFilter &&
            other.status == status &&
            other.search == search &&
            other.academicYear == academicYear;
  }

  @override
  int get hashCode => Object.hash(
        status,
        search,
        academicYear,
      );
}

/// Fetches admission enquiries using the selected filters.
final admissionEnquiriesProvider =
    FutureProvider.family<List<AdmissionEnquiryModel>,
        AdmissionEnquiryFilter>((ref, filter) {
  final api = ref.watch(admissionEnquiryApiProvider);

  return api.getEnquiries(
    status: filter.status,
    search: filter.search,
    academicYear: filter.academicYear,
  );
});

/// Fetches staff members available for admission enquiry assignment.
final admissionEnquiryStaffProvider =
    FutureProvider<List<AdmissionEnquiryStaff>>((ref) {
  final api = ref.watch(admissionEnquiryApiProvider);

  return api.getStaff();
});
