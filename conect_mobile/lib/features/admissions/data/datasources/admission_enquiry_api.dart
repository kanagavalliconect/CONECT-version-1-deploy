
import '../../../../core/network/dio_client.dart';
import '../models/admission_enquiry_model.dart';

class AdmissionEnquiryApi {
  final _dio = DioClient.instance.client;

  // Extracts list responses from supported API response formats.
  List<dynamic> _extractList(dynamic response) {
    dynamic data = response;

    // Support nested data wrappers.
    while (data is Map) {
      if (data['data'] != null) {
        data = data['data'];
      } else if (data['items'] != null) {
        data = data['items'];
      } else {
        break;
      }
    }

    if (data is List) return data;

    throw const FormatException(
      'Invalid enquiry list response.',
    );
  }

  // Extracts a single object from supported API response formats.
  Map<String, dynamic> _extractMap(dynamic response) {
    dynamic data = response;

    // Support nested data wrappers.
    while (data is Map && data['data'] is Map) {
      data = data['data'];
    }

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    throw const FormatException(
      'Invalid enquiry response.',
    );
  }

  // Fetch all admission enquiries.
  Future<List<AdmissionEnquiryModel>> getEnquiries({
    String? status,
    String? search,
    String? academicYear,
  }) async {
    final response = await _dio.get(
      '/admin/admissions/enquiries',
      queryParameters: {
        if (status != null && status != 'ALL') 'status': status,
        if (search != null && search.trim().isNotEmpty)
          'search': search.trim(),
        if (academicYear != null && academicYear.trim().isNotEmpty)
          'academicYear': academicYear.trim(),
      },
    );

    return _extractList(response.data)
        .map(
          (item) => AdmissionEnquiryModel.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  // Fetch a single enquiry.
  Future<AdmissionEnquiryModel> getEnquiry(String id) async {
    final response = await _dio.get(
      '/admin/admissions/enquiries/$id',
    );

    return AdmissionEnquiryModel.fromJson(
      _extractMap(response.data),
    );
  }

  // Create a new admission enquiry.
  Future<AdmissionEnquiryModel> createEnquiry({
    required String studentName,
    String? parentName,
    String? email,
    required String phone,
    String? interestedClass,
    required String academicYear,
    String? source,
    String? remarks,
  }) async {
    final response = await _dio.post(
      '/admin/admissions/enquiries',
      data: {
        'studentName': studentName.trim(),
        'phone': phone.trim(),
        'academicYear': academicYear.trim(),
        if (parentName != null && parentName.trim().isNotEmpty)
          'parentName': parentName.trim(),
        if (email != null && email.trim().isNotEmpty)
          'email': email.trim(),
        if (interestedClass != null && interestedClass.trim().isNotEmpty)
          'interestedClass': interestedClass.trim(),
        if (source != null && source.trim().isNotEmpty)
          'source': source.trim(),
        if (remarks != null && remarks.trim().isNotEmpty)
          'remarks': remarks.trim(),
      },
    );

    return AdmissionEnquiryModel.fromJson(
      _extractMap(response.data),
    );
  }

  // Update enquiry status and remarks.
  Future<AdmissionEnquiryModel> updateStatus({
    required String id,
    required String status,
    String? remarks,
  }) async {
    final response = await _dio.patch(
      '/admin/admissions/enquiries/$id/status',
      data: {
        'status': status,
        if (remarks != null) 'remarks': remarks.trim(),
      },
    );

    return AdmissionEnquiryModel.fromJson(
      _extractMap(response.data),
    );
  }

  // Schedule an enquiry follow-up.
  Future<AdmissionEnquiryModel> scheduleFollowUp({
    required String id,
    required DateTime followUpAt,
    String? remarks,
  }) async {
    final response = await _dio.patch(
      '/admin/admissions/enquiries/$id/follow-up',
      data: {
        'followUpAt': followUpAt.toIso8601String(),
        if (remarks != null && remarks.trim().isNotEmpty)
          'remarks': remarks.trim(),
      },
    );

    return AdmissionEnquiryModel.fromJson(
      _extractMap(response.data),
    );
  }

  // Assign an enquiry to a staff member.
  Future<AdmissionEnquiryModel> assignStaff({
    required String id,
    required String staffId,
  }) async {
    final response = await _dio.patch(
      '/admin/admissions/enquiries/$id/assign',
      data: {
        'assignedToId': staffId,
      },
    );

    return AdmissionEnquiryModel.fromJson(
      _extractMap(response.data),
    );
  }

  // Fetch staff members available for enquiry assignment.
  Future<List<AdmissionEnquiryStaff>> getStaff() async {
    final response = await _dio.get(
      '/admin/admissions/enquiries/staff',
    );

    return _extractList(response.data)
        .map(
          (item) => AdmissionEnquiryStaff.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  // Convert an enquiry into an admission application.
  Future<Map<String, dynamic>> convertToApplication(String id) async {
    final response = await _dio.post(
      '/admin/admissions/enquiries/$id/convert',
    );

    return _extractMap(response.data);
  }
}
