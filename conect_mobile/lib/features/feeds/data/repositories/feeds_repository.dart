import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/post_model.dart';

class FeedsRepository {
  Dio get _dio => DioClient.instance.client;

  Future<List<PostModel>> getFeed({
    int page = 1,
    int limit = 20,
    String? category,
  }) async {
    try {
      final res = await _dio.get('/feeds', queryParameters: {
        if (category != null && category != 'ALL') 'category': category,
      });
      // ✅ Backend returns a bare array, not {posts: [...]}
      final list = (res.data as List?) ?? [];
      return list
          .map((j) => PostModel.fromJson(j as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
