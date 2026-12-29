import '../../../../core/network/dio_client.dart';
import 'models/virtual_classroom_models.dart';

class VirtualClassroomRepository {
  final _dio = DioClient.instance.client;
  static const _base = '/virtual-classrooms';

  Future<VirtualClassroomDashboard> dashboard() async {
    final response = await _dio.get('$_base/dashboard');
    return VirtualClassroomDashboard.fromJson(
        Map<String, dynamic>.from(response.data as Map));
  }

  Future<VirtualClassroomCatalog> catalog() async {
    final response = await _dio.get('$_base/catalog');
    return VirtualClassroomCatalog.fromJson(
        Map<String, dynamic>.from(response.data as Map));
  }

  Future<VirtualClassroomSession> create(Map<String, dynamic> body) async {
    final response = await _dio.post(_base, data: body);
    return VirtualClassroomSession.fromJson(
        Map<String, dynamic>.from(response.data as Map));
  }

  Future<VirtualClassroomSession> start(String id) async {
    final response = await _dio.patch('$_base/$id/start');
    return VirtualClassroomSession.fromJson(
        Map<String, dynamic>.from(response.data as Map));
  }

  Future<VirtualClassroomSession> reschedule(
      String id, DateTime startsAt, int durationMinutes) async {
    final response = await _dio.patch('$_base/$id', data: {
      'startsAt': startsAt.toUtc().toIso8601String(),
      'durationMinutes': durationMinutes,
    });
    return VirtualClassroomSession.fromJson(
        Map<String, dynamic>.from(response.data as Map));
  }

  Future<Map<String, dynamic>> join(String id) async {
    final response = await _dio.post('$_base/$id/join');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> admission(String id) async {
    final response = await _dio.get('$_base/$id/admission');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> waitingRoom(String id) async {
    final response = await _dio.get('$_base/$id/waiting-room');
    final data = response.data;
    return data is List
        ? data
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
        : const [];
  }

  Future<List<Map<String, dynamic>>> attendance(String id) async {
    final response = await _dio.get('$_base/$id/attendance');
    final data = response.data;
    return data is List
        ? data
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
        : const [];
  }

  Future<void> admit(String id, String userId) =>
      _dio.patch('$_base/$id/admit/$userId');

  Future<void> leave(String id) => _dio.post('$_base/$id/leave');

  Future<List<Map<String, dynamic>>> messages(String id) async {
    final response = await _dio.get('$_base/$id/messages');
    final data = response.data;
    return data is List
        ? data
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
        : const [];
  }

  Future<Map<String, dynamic>> sendMessage(String id, String content) async {
    final response =
        await _dio.post('$_base/$id/messages', data: {'content': content});
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> resources(String id) async {
    final response = await _dio.get('$_base/$id/resources');
    final data = response.data;
    return data is List
        ? data
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
        : const [];
  }

  Future<Map<String, dynamic>> addResource(String id,
      {required String title,
      required String fileName,
      required String fileUrl}) async {
    final response = await _dio.post('$_base/$id/resources',
        data: {'title': title, 'fileName': fileName, 'fileUrl': fileUrl});
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> polls(String id) async {
    final response = await _dio.get('$_base/$id/polls');
    final data = response.data;
    return data is List
        ? data
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
        : const [];
  }

  Future<Map<String, dynamic>> createPoll(
      String id, String question, List<String> options) async {
    final response = await _dio.post('$_base/$id/polls',
        data: {'question': question, 'options': options});
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> answerPoll(String id, String pollId, String answer) =>
      _dio.post('$_base/$id/polls/$pollId/answer', data: {'answer': answer});

  Future<void> closePoll(String id, String pollId) =>
      _dio.patch('$_base/$id/polls/$pollId/close');

  Future<void> cancel(String id) => _dio.patch('$_base/$id/cancel');

  Future<void> end(String id) => _dio.patch('$_base/$id/end');
}
