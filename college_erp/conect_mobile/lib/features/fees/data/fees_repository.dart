import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import 'fees_models.dart';

class FeesRepository {
  final Dio _dio = DioClient.instance.client;

  String _base(String collegeId) => '/colleges/$collegeId/fees';

  // ── Filter options ───────────────────────────────────────
  Future<FeesFilters> getFilters(String collegeId) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/filters');
      return FeesFilters.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Dashboard ────────────────────────────────────────────
  Future<FeesDashboard> getDashboard({
    required String collegeId,
    String? academicYear,
  }) async {
    try {
      final normalized = (academicYear != null && academicYear.isNotEmpty)
          ? normalizeAcademicYear(academicYear)
          : null;
      final res = await _dio.get('${_base(collegeId)}/dashboard', queryParameters: {
        if (normalized != null) 'academicYear': normalized,
      });
      return FeesDashboard.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Students (collect / due) ─────────────────────────────
  Future<FeeStudentsResult> getStudents({
    required String collegeId,
    String? search,
    String? status,
    String? department,
    String? academicYear,
    String? course,
    int? semester,
  }) async {
    try {
      final normalized = (academicYear != null && academicYear.isNotEmpty)
          ? normalizeAcademicYear(academicYear)
          : null;
      final res = await _dio.get('${_base(collegeId)}/students', queryParameters: {
        if (search != null && search.isNotEmpty) 'search': search,
        if (status != null && status != 'All') 'status': status,
        if (department != null && department != 'All') 'department': department,
        if (course != null && course != 'All') 'course': course,
        if (semester != null) 'semester': semester,
        if (normalized != null) 'academicYear': normalized,
      });
      return FeeStudentsResult.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Assign fees ──────────────────────────────────────────
  Future<Map<String, dynamic>> assignFees({
    required String collegeId,
    required AssignFeesRequest request,
  }) async {
    try {
      final res = await _dio.post('${_base(collegeId)}/assign', data: request.toJson());
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Collect payments ─────────────────────────────────────
  Future<Map<String, dynamic>> collectPayments({
    required String collegeId,
    required CollectPaymentRequest request,
  }) async {
    try {
      final res = await _dio.post('${_base(collegeId)}/collect', data: request.toJson());
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Refund a payment ─────────────────────────────────────
  Future<Map<String, dynamic>> refundPayment({
    required String collegeId,
    required String receiptId,
    required int amount,
    String? reason,
  }) async {
    try {
      final res = await _dio.post('${_base(collegeId)}/refund', data: {
        'receiptId': receiptId,
        'amount': amount,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      });
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Receipts ─────────────────────────────────────────────
  Future<ReceiptsResult> getReceipts({
    required String collegeId,
    String? search,
    String? status,
    String? feeType,
  }) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/receipts', queryParameters: {
        if (search != null && search.isNotEmpty) 'search': search,
        if (status != null && status != 'All') 'status': status,
        if (feeType != null && feeType != 'All') 'feeType': feeType,
      });
      return ReceiptsResult.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<ReceiptDetail> getReceipt({
    required String collegeId,
    required String id,
  }) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/receipts/$id');
      return ReceiptDetail.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Reports ──────────────────────────────────────────────
  Future<FeesReport> getReports({
    required String collegeId,
    String? period,
    String? academicYear,
  }) async {
    try {
      final normalized = (academicYear != null && academicYear.isNotEmpty)
          ? normalizeAcademicYear(academicYear)
          : null;
      final res = await _dio.get('${_base(collegeId)}/reports', queryParameters: {
        if (period != null && period.isNotEmpty) 'period': period,
        if (normalized != null) 'academicYear': normalized,
      });
      return FeesReport.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // 1. Fee Collection Report
  Future<FeeCollectionReport> getFeeCollectionReport({
    required String collegeId,
    String? academicYear,
    String? department,
    String? course,
    int? semester,
    String? feeType,
    String? fromDate,
    String? toDate,
    int page = 1,
    int limit = 50,
    String? sortBy,
    String? sortOrder,
  }) async {
    try {
      final normalized = (academicYear != null && academicYear.isNotEmpty)
          ? normalizeAcademicYear(academicYear)
          : null;
      final res = await _dio.get('${_base(collegeId)}/reports/collection', queryParameters: {
        if (normalized != null) 'academicYear': normalized,
        if (department != null && department != 'All') 'department': department,
        if (course != null && course != 'All') 'course': course,
        if (semester != null) 'semester': semester,
        if (feeType != null && feeType != 'All') 'feeType': feeType,
        if (fromDate != null && fromDate.isNotEmpty) 'fromDate': fromDate,
        if (toDate != null && toDate.isNotEmpty) 'toDate': toDate,
        if (page > 0) 'page': page,
        if (limit > 0) 'limit': limit,
        if (sortBy != null && sortBy.isNotEmpty) 'sortBy': sortBy,
        if (sortOrder != null && sortOrder.isNotEmpty) 'sortOrder': sortOrder,
      });
      return FeeCollectionReport.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // 2. Pending Fees Report
  Future<PendingFeesReport> getPendingFeesReport({
    required String collegeId,
    String? academicYear,
    String? department,
    String? course,
    int? semester,
    String? feeType,
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final normalized = (academicYear != null && academicYear.isNotEmpty)
          ? normalizeAcademicYear(academicYear)
          : null;
      final res = await _dio.get('${_base(collegeId)}/reports/pending', queryParameters: {
        if (normalized != null) 'academicYear': normalized,
        if (department != null && department != 'All') 'department': department,
        if (course != null && course != 'All') 'course': course,
        if (semester != null) 'semester': semester,
        if (feeType != null && feeType != 'All') 'feeType': feeType,
        if (page > 0) 'page': page,
        if (limit > 0) 'limit': limit,
      });
      return PendingFeesReport.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // 3. Student-wise Fee Report
  Future<StudentWiseFeeReport> getStudentWiseFeeReport({
    required String collegeId,
    String? academicYear,
    String? department,
    String? course,
    int? semester,
    String? feeType,
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final normalized = (academicYear != null && academicYear.isNotEmpty)
          ? normalizeAcademicYear(academicYear)
          : null;
      final res = await _dio.get('${_base(collegeId)}/reports/student-wise', queryParameters: {
        if (normalized != null) 'academicYear': normalized,
        if (department != null && department != 'All') 'department': department,
        if (course != null && course != 'All') 'course': course,
        if (semester != null) 'semester': semester,
        if (feeType != null && feeType != 'All') 'feeType': feeType,
        if (page > 0) 'page': page,
        if (limit > 0) 'limit': limit,
      });
      return StudentWiseFeeReport.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // 4. Individual Student Fee Statement
  Future<IndividualStudentFeeStatement> getIndividualStudentFeeStatement({
    required String collegeId,
    String? rollNumber,
    String? admissionNo,
    String? name,
    String? student,
    String? academicYear,
    int? semester,
    String? feeType,
    String? department,
    String? course,
  }) async {
    try {
      final normalized = (academicYear != null && academicYear.isNotEmpty)
          ? normalizeAcademicYear(academicYear)
          : null;
      final res = await _dio.get('${_base(collegeId)}/reports/student-statement', queryParameters: {
        if (rollNumber != null && rollNumber.isNotEmpty) 'rollNumber': rollNumber,
        if (admissionNo != null && admissionNo.isNotEmpty) 'admissionNo': admissionNo,
        if (name != null && name.isNotEmpty) 'name': name,
        if (student != null && student.isNotEmpty) 'student': student,
        if (department != null && department != 'All') 'department': department,
        if (course != null && course != 'All') 'course': course,
        if (normalized != null) 'academicYear': normalized,
        if (semester != null) 'semester': semester,
        if (feeType != null && feeType != 'All') 'feeType': feeType,
      });
      return IndividualStudentFeeStatement.fromJson((res.data as Map<String, dynamic>)['students']?[0] as Map<String, dynamic>? ?? {});
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // Department / course / semester wise student fee statements (report list)
  Future<StudentFeeStatementsResponse> getStudentFeeStatements({
    required String collegeId,
    String? rollNumber,
    String? admissionNo,
    String? name,
    String? student,
    String? academicYear,
    int? semester,
    String? feeType,
    String? department,
    String? course,
  }) async {
    try {
      final normalized = (academicYear != null && academicYear.isNotEmpty)
          ? normalizeAcademicYear(academicYear)
          : null;
      final res = await _dio.get('${_base(collegeId)}/reports/student-statement', queryParameters: {
        if (rollNumber != null && rollNumber.isNotEmpty) 'rollNumber': rollNumber,
        if (admissionNo != null && admissionNo.isNotEmpty) 'admissionNo': admissionNo,
        if (name != null && name.isNotEmpty) 'name': name,
        if (student != null && student.isNotEmpty) 'student': student,
        if (department != null && department != 'All') 'department': department,
        if (course != null && course != 'All') 'course': course,
        if (normalized != null) 'academicYear': normalized,
        if (semester != null) 'semester': semester,
        if (feeType != null && feeType != 'All') 'feeType': feeType,
      });
      return StudentFeeStatementsResponse.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // 5. Date-wise Transaction Report
  Future<DateWiseTransactionReport> getDateWiseTransactionReport({
    required String collegeId,
    String? fromDate,
    String? toDate,
    String? status,
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/reports/date-wise', queryParameters: {
        if (fromDate != null && fromDate.isNotEmpty) 'fromDate': fromDate,
        if (toDate != null && toDate.isNotEmpty) 'toDate': toDate,
        if (status != null && status != 'All') 'status': status,
        if (page > 0) 'page': page,
        if (limit > 0) 'limit': limit,
      });
      return DateWiseTransactionReport.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // 6. Concession & Scholarship Report
  Future<ConcessionScholarshipReport> getConcessionScholarshipReport({
    required String collegeId,
    String? academicYear,
    String? department,
    String? course,
    int? semester,
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final normalized = (academicYear != null && academicYear.isNotEmpty)
          ? normalizeAcademicYear(academicYear)
          : null;
      final res = await _dio.get('${_base(collegeId)}/reports/concession-scholarship', queryParameters: {
        if (normalized != null) 'academicYear': normalized,
        if (department != null && department != 'All') 'department': department,
        if (course != null && course != 'All') 'course': course,
        if (semester != null) 'semester': semester,
        if (page > 0) 'page': page,
        if (limit > 0) 'limit': limit,
      });
      return ConcessionScholarshipReport.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // 7. Refund Report
  Future<RefundReport> getRefundReport({
    required String collegeId,
    String? fromDate,
    String? toDate,
    String? status,
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/reports/refund', queryParameters: {
        if (fromDate != null && fromDate.isNotEmpty) 'fromDate': fromDate,
        if (toDate != null && toDate.isNotEmpty) 'toDate': toDate,
        if (status != null && status != 'All') 'status': status,
        if (page > 0) 'page': page,
        if (limit > 0) 'limit': limit,
      });
      return RefundReport.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // 8. Advance Payment Report
  Future<AdvancePaymentReport> getAdvancePaymentReport({
    required String collegeId,
    String? academicYear,
    String? department,
    String? course,
    int? semester,
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final normalized = (academicYear != null && academicYear.isNotEmpty)
          ? normalizeAcademicYear(academicYear)
          : null;
      final res = await _dio.get('${_base(collegeId)}/reports/advance-payment', queryParameters: {
        if (normalized != null) 'academicYear': normalized,
        if (department != null && department != 'All') 'department': department,
        if (course != null && course != 'All') 'course': course,
        if (semester != null) 'semester': semester,
        if (page > 0) 'page': page,
        if (limit > 0) 'limit': limit,
      });
      return AdvancePaymentReport.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Settings ─────────────────────────────────────────────
  Future<FeeSettings> getSettings(String collegeId) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/settings');
      return FeeSettings.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> saveSettings({
    required String collegeId,
    required FeeSettings settings,
  }) async {
    try {
      await _dio.put('${_base(collegeId)}/settings', data: settings.toJson());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Bulk assign ─────────────────────────────────────────────
  Future<Map<String, dynamic>> bulkAssign({
    required String collegeId,
    required String feeType,
    required String academicYear,
    required int semester,
    required String dueDate,
    required List<Map<String, dynamic>> rows,
  }) async {
    try {
      final res = await _dio.post('${_base(collegeId)}/assign/bulk', data: {
        'feeType': feeType,
        'academicYear': academicYear,
        'semester': semester,
        'dueDate': dueDate,
        'rows': rows,
      });
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Installments ────────────────────────────────────────────
  Future<Map<String, dynamic>> createInstallments({
    required String collegeId,
    required String studentFeeId,
    required int count,
    required String startDate,
    int intervalDays = 30,
  }) async {
    try {
      final res = await _dio.post(
        '${_base(collegeId)}/$studentFeeId/installments',
        data: {
          'count': count,
          'startDate': startDate,
          'intervalDays': intervalDays,
        },
      );
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<dynamic>> listInstallments({
    required String collegeId,
    required String studentFeeId,
  }) async {
    try {
      final res =
          await _dio.get('${_base(collegeId)}/$studentFeeId/installments');
      return (res.data as List?) ?? [];
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Late fees / defaulters / reminders ──────────────────────
  Future<Map<String, dynamic>> applyLateFees(String collegeId) async {
    try {
      final res = await _dio.post('${_base(collegeId)}/apply-late-fees');
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<dynamic>> getDefaulters(String collegeId) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/defaulters');
      return (res.data as List?) ?? [];
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> sendReminders({
    required String collegeId,
    List<String>? studentIds,
    String? message,
  }) async {
    try {
      final res = await _dio.post('${_base(collegeId)}/reminders', data: {
        if (studentIds != null) 'studentIds': studentIds,
        if (message != null) 'message': message,
      });
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Advance Payments ──────────────────────────────────────────
  Future<Map<String, dynamic>> createAdvancePayment({
    required String collegeId,
    required String studentId,
    required int amount,
    String? reason,
    String? receiptId,
  }) async {
    try {
      final res = await _dio.post('${_base(collegeId)}/advance', data: {
        'studentId': studentId,
        'amount': amount,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
        if (receiptId != null && receiptId.isNotEmpty) 'receiptId': receiptId,
      });
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> listAdvancePayments({
    required String collegeId,
    String? fromDate,
    String? toDate,
    String? status,
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/advance', queryParameters: {
        if (fromDate != null && fromDate.isNotEmpty) 'fromDate': fromDate,
        if (toDate != null && toDate.isNotEmpty) 'toDate': toDate,
        if (status != null && status != 'All') 'status': status,
        if (page > 0) 'page': page,
        if (limit > 0) 'limit': limit,
      });
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> adjustAdvancePayment({
    required String collegeId,
    required String advancePaymentId,
    required String studentFeeId,
    required int amount,
    String? reason,
  }) async {
    try {
      final res = await _dio.post('${_base(collegeId)}/advance/adjust', data: {
        'advancePaymentId': advancePaymentId,
        'studentFeeId': studentFeeId,
        'amount': amount,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      });
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> refundAdvancePayment({
    required String collegeId,
    required String advancePaymentId,
    required int amount,
    String? reason,
  }) async {
    try {
      final res = await _dio.post('${_base(collegeId)}/advance/refund', data: {
        'advancePaymentId': advancePaymentId,
        'amount': amount,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      });
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Settings ─────────────────────────────────────────────
}