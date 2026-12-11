import '../../../../core/network/dio_client.dart';

class ReportsRepository {
  final _c = DioClient.instance.client;

  Future<Map<String, dynamic>> overview() async =>
      Map<String, dynamic>.from((await _c.get('/admin/reports/overview')).data);

  Future<List<Map<String, dynamic>>> registrationTrend(
      {int months = 12}) async {
    final data = (await _c.get(
      '/admin/reports/registration-trend',
      queryParameters: {'months': months},
    ))
        .data as List;
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<List<Map<String, dynamic>>> usersByRole() async {
    final data = (await _c.get('/admin/reports/users-by-role')).data as List;
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<List<Map<String, dynamic>>> feeCollection({int months = 6}) async {
    final data = (await _c.get(
      '/admin/reports/fee-collection',
      queryParameters: {'months': months},
    ))
        .data as List;
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<List<Map<String, dynamic>>> attendanceTrend({int days = 30}) async {
    final data = (await _c.get(
      '/admin/reports/attendance-trend',
      queryParameters: {'days': days},
    ))
        .data as List;
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<List<Map<String, dynamic>>> schools() async {
    final data = (await _c.get('/admin/reports/schools')).data as List;
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<List<Map<String, dynamic>>> feeStatus() async {
    final data = (await _c.get('/admin/reports/fee-status')).data as List;
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }
}
