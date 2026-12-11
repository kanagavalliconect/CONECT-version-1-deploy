
import '../../../../core/network/dio_client.dart';
import '../models/admission_report_model.dart';

class AdmissionReportsApi {
  final _dio = DioClient.instance.client;

  Future<AdmissionReportsData> getReports({
    required String academicYear,
  }) async {
    final query = {
      'academicYear': academicYear,
    };

    final responses = await Future.wait([
      _dio.get(
        '/admin/admissions/reports/summary',
        queryParameters: query,
      ),
      _dio.get(
        '/admin/admissions/reports/status',
        queryParameters: query,
      ),
      _dio.get(
        '/admin/admissions/reports/class-wise',
        queryParameters: query,
      ),
      _dio.get(
        '/admin/admissions/reports/enquiries',
        queryParameters: query,
      ),
      _dio.get(
        '/admin/admissions/reports/documents',
        queryParameters: query,
      ),
      _dio.get(
        '/admin/admissions/reports/fees',
        queryParameters: query,
      ),
    ]);

    final summaryJson = _asMap(responses[0].data);
    final statusJson = _asList(responses[1].data);
    final classJson = _asList(responses[2].data);
    final enquiryJson = _asMap(responses[3].data);
    final documentJson = _asMap(responses[4].data);
    final feeJson = _asMap(responses[5].data);

    return AdmissionReportsData(
      summary: AdmissionReportSummary.fromJson(summaryJson),

      statuses: statusJson
          .map(
            (item) => AdmissionStatusReport.fromJson(item),
          )
          .toList(),

      classes: classJson
          .map(
            (item) => AdmissionClassReport.fromJson(item),
          )
          .toList(),

      enquiries: AdmissionEnquiryReport.fromJson(enquiryJson),

      documents: AdmissionDocumentReport.fromJson(documentJson),

      fees: AdmissionFeeReport.fromJson(feeJson),
    );
  }

  /// Converts a direct JSON object or a wrapped { data: {...} }
  /// response into Map<String, dynamic>.
  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);

      // Handle API responses wrapped inside a data property.
      if (map['data'] is Map) {
        return Map<String, dynamic>.from(
          map['data'] as Map,
        );
      }

      return map;
    }

    throw const FormatException(
      'Invalid admission report response.',
    );
  }

  /// Converts a direct JSON list or a wrapped { data: [...] }
  /// response into a list of JSON objects.
  List<Map<String, dynamic>> _asList(dynamic value) {
    dynamic result = value;

    // Handle API responses wrapped inside a data property.
    if (result is Map && result['data'] is List) {
      result = result['data'];
    }

    if (result is! List) {
      throw const FormatException(
        'Invalid admission report list.',
      );
    }

    return result.map<Map<String, dynamic>>((item) {
      if (item is Map) {
        return Map<String, dynamic>.from(item);
      }

      throw const FormatException(
        'Invalid admission report row.',
      );
    }).toList();
  }
}
