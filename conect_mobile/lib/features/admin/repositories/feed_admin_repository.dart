import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../data/models/feed_admin_models.dart';

class FeedAdminRepository {
  Dio get _dio => DioClient.instance.client;

  Future<FeedAdminDashboardModel> dashboard() async {
    try {
      final res = await _dio.get('/admin/feed/dashboard');
      return FeedAdminDashboardModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<FeedPostsPageResult> posts({
    String? search,
    String? category,
    String? status,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final res = await _dio.get(
        '/admin/feed/posts',
        queryParameters: {
          if (search != null && search.isNotEmpty) 'search': search,
          if (category != null && category != 'ALL') 'category': category,
          if (status != null) 'status': status,
          'page': page,
          'limit': limit,
        },
      );
      return FeedPostsPageResult.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deletePost(String id) async {
    try {
      await _dio.delete('/admin/feed/posts/$id');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> updateStatus(String id, String status) async {
    try {
      await _dio.put('/admin/feed/posts/$id/status', data: {'status': status});
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<ReportedPostModel>> reports() async {
    try {
      final res = await _dio.get('/admin/feed/reports');
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => ReportedPostModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> resolveReport(
    String id, {
    required String action,
    String? note,
  }) async {
    try {
      await _dio.post(
        '/admin/feed/reports/$id/resolve',
        data: {'action': action, if (note != null) 'note': note},
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<AdminCommentModel>> comments({String? postId}) async {
    try {
      final res = await _dio.get(
        '/admin/feed/comments',
        queryParameters: {if (postId != null) 'postId': postId},
      );
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => AdminCommentModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deleteComment(String id) async {
    try {
      await _dio.delete('/admin/feed/comments/$id');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> notify({
    required String title,
    required String body,
    List<String>? targetRoles,
    String? category,
  }) async {
    try {
      await _dio.post('/admin/feed/notify', data: {
        'title': title,
        'body': body,
        if (targetRoles != null) 'targetRoles': targetRoles,
        if (category != null) 'category': category,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
