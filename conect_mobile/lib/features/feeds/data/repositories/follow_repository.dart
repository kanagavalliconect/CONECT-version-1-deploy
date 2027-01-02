
import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';

class FollowStats {
  final String userId;
  final int followersCount;
  final int followingCount;
  final bool isFollowing;
  final String? followStatus;

  const FollowStats({
    required this.userId,
    required this.followersCount,
    required this.followingCount,
    required this.isFollowing,
    this.followStatus,
  });

  factory FollowStats.fromJson(Map<String, dynamic> json) {
    return FollowStats(
      userId: json['communityId']?.toString() ?? json['userId']?.toString() ?? '',
      followersCount:
          (json['followersCount'] as num?)?.toInt() ?? 0,
      followingCount:
          (json['followingCount'] as num?)?.toInt() ?? 0,
      isFollowing: json['isFollowing'] == true,
      followStatus: json['followStatus']?.toString(),
    );
  }
}

class FollowRepository {
  final Dio _dio = DioClient.instance.client;

  (String, String) _target(String value) {
    final parts = value.split(':');
    if (parts.length > 1 &&
        (parts.first == 'SCHOOL' || parts.first == 'COLLEGE')) {
      return (parts.first, parts.skip(1).join(':'));
    }
    return ('SCHOOL', value);
  }

  String _profilePath(String userId, [String suffix = '']) {
    final (source, id) = _target(userId);
    return '/community/profiles/${Uri.encodeComponent(source)}/${Uri.encodeComponent(id)}$suffix';
  }

  Future<FollowStats> getStats(String userId) async {
    try {
      final response = await _dio.get(
        _profilePath(userId),
      );

      return FollowStats.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<void> follow(String userId) async {
    try {
      await _dio.post(_profilePath(userId, '/follow'), data: {'on': true});
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<void> unfollow(String userId) async {
    try {
      await _dio.post(_profilePath(userId, '/follow'), data: {'on': false});
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<List<Map<String, dynamic>>> getFollowers(
    String userId,
  ) async {
    try {
      final response = await _dio.get(_profilePath(userId, '/followers'));

      final raw = response.data is List
          ? response.data as List
          : response.data['followers'] as List? ?? [];

      return raw
          .map(
            (item) => Map<String, dynamic>.from(item as Map),
          )
          .toList();
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<List<Map<String, dynamic>>> getFollowing(
    String userId,
  ) async {
    try {
      final response = await _dio.get(_profilePath(userId, '/following'));

      final raw = response.data is List
          ? response.data as List
          : response.data['following'] as List? ?? [];

      return raw
          .map(
            (item) => Map<String, dynamic>.from(item as Map),
          )
          .toList();
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }
}
