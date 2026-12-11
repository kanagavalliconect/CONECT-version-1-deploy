import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/event_model.dart';

class EventsRepository {
  Dio get _dio => DioClient.instance.client;

  Future<Map<String, dynamic>> registerForEvent({
  required String eventId,
  required String fullName,
  required String email,
  required String phone,
  String? department,
  String? className,
  String? additionalInfo,
}) async {
  try {
    final response = await _dio.post(
      '/events/$eventId/register',
      data: {
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'department': department,
        'className': className,
        'additionalInfo': additionalInfo,
      },
    );

    return Map<String, dynamic>.from(response.data);
  } on DioException catch (e) {
    throw DioClient.handleError(e);
  }
}

  Future<List<EventModel>> getEvents() async {
    try {
      final res = await _dio.get('/events');
      final list = (res.data as List?) ?? [];
      return list
          .map((j) => EventModel.fromJson(j as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
