import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/dio_client.dart';
import '../../../feeds/data/models/post_model.dart';
import '../models/profile_model.dart';

class ProfilePostsResult {
  final List<PostModel> posts;
  final String? nextCursor;
  final bool hasMore;

  const ProfilePostsResult({
    required this.posts,
    this.nextCursor,
    this.hasMore = false,
  });
}

class ProfileRepository {
  final Dio _dio = DioClient.instance.client;

  (String, String) _communityTarget(String value) {
    final parts = value.split(':');
    if (parts.length > 1 &&
        (parts.first == 'SCHOOL' || parts.first == 'COLLEGE')) {
      return (parts.first, parts.skip(1).join(':'));
    }
    return ('SCHOOL', value);
  }

  String _communityProfilePath(String userId, [String suffix = '']) {
    final (source, id) = _communityTarget(userId);
    return '/community/profiles/$source/${Uri.encodeComponent(id)}$suffix';
  }

  Future<ProfileModel> getMyProfile() async {
    try {
      final response = await _dio.get('/profiles/me');

      return ProfileModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<ProfileModel> getProfile(String userId) async {
    try {
      final response = await _dio.get(_communityProfilePath(userId));

      return ProfileModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<String> uploadProfileImage(XFile image) async {
    try {
      final accessToken = await DioClient.instance.getAccessToken();
      if (accessToken == null || accessToken.trim().isEmpty) {
        throw StateError('Your session has expired. Please sign in again.');
      }

      final multipart = kIsWeb
          ? MultipartFile.fromBytes(
              await image.readAsBytes(),
              filename: image.name,
            )
          : await MultipartFile.fromFile(
              image.path,
              filename: image.name,
            );
      final response = await _dio.post(
        '/profiles/me/upload-image',
        data: FormData.fromMap({'file': multipart}),
        options: Options(
          contentType: null,
          headers: {'Authorization': 'Bearer $accessToken'},
        ),
      );
      final data = response.data;
      final url = data is Map ? data['publicUrl']?.toString() : null;
      if (url == null || url.isEmpty) {
        throw StateError('Image upload did not return a public URL.');
      }
      return url;
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<ProfileModel> updateMyProfile({
    String? name,
    String? username,
    String? bio,
    String? avatarUrl,
    String? coverImageUrl,
  }) async {
    try {
      final data = <String, dynamic>{};

      if (name != null) data['name'] = name;
      if (username != null) data['username'] = username;
      if (bio != null) data['bio'] = bio;
      if (avatarUrl != null) data['avatarUrl'] = avatarUrl;
      if (coverImageUrl != null) {
        data['coverImageUrl'] = coverImageUrl;
      }

      final response = await _dio.patch(
        '/profiles/me',
        data: data,
      );

      return ProfileModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // Follow a user
  Future<void> followUser(String userId) async {
    try {
      await _dio.post(
        _communityProfilePath(userId, '/follow'),
        data: {'on': true},
      );
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // Unfollow a user
  Future<void> unfollowUser(String userId) async {
    try {
      await _dio.post(
        _communityProfilePath(userId, '/follow'),
        data: {'on': false},
      );
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // Get followers
  Future<List<ProfileModel>> getFollowers(String userId) async {
    try {
      final response = await _dio.get(
        _communityProfilePath(userId, '/followers'),
      );

      final users = response.data as List;

      return users
          .map((item) => ProfileModel.fromJson(
                Map<String, dynamic>.from(item as Map),
              ))
          .toList();
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // Get following
  Future<List<ProfileModel>> getFollowing(String userId) async {
    try {
      final response = await _dio.get(
        _communityProfilePath(userId, '/following'),
      );

      final users = response.data as List;

      return users
          .map((item) => ProfileModel.fromJson(
                Map<String, dynamic>.from(item as Map),
              ))
          .toList();
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<ProfilePostsResult> getProfilePosts(
    String userId, {
    String? cursor,
  }) async {
    try {
      final (source, id) = _communityTarget(userId);
      final page = int.tryParse(cursor ?? '') ?? 1;
      final response = await _dio.get(
        '/community/feed',
        queryParameters: {
          'authorSource': source,
          'authorId': id,
          'page': page,
          'limit': 25,
        },
      );

      final json = Map<String, dynamic>.from(response.data as Map);

      final rawPosts = json['posts'] as List? ?? [];

      return ProfilePostsResult(
        posts: rawPosts
            .map(
              (item) => PostModel.fromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList(),
        nextCursor: page < ((json['meta'] as Map?)?['totalPages'] as num? ?? 1)
            ? '${page + 1}'
            : null,
        hasMore: page < ((json['meta'] as Map?)?['totalPages'] as num? ?? 1),
      );
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }
}
