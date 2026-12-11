import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/event_model.dart';

class EventsRepository {
  Dio get _dio => DioClient.instance.client;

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