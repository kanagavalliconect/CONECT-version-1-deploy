import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/puzzle_model.dart';

class GamesRepository {
  Dio get _dio => DioClient.instance.client;

  Future<PuzzleModel> getRandomPuzzle() async {
    try {
      final res = await _dio.get('/games/puzzle');
      if (res.data == null) throw Exception('No puzzle available');
      return PuzzleModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> submitSolution(
    String puzzleId,
    String move,
    int timeTaken,
  ) async {
    try {
      final res = await _dio.post('/games/puzzle/$puzzleId/submit', data: {
        'move': move,
        'timeTaken': timeTaken,
      });
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
