import 'package:dio/dio.dart' show Dio, FormData, MultipartFile, Options;
import 'dart:io';
import 'dart:typed_data';
import 'package:http_parser/http_parser.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/community_client.dart';
import 'feed_models.dart';

String resolveFeedMediaUrl(String path, String source) {
  final value = path.trim();
  if (value.isEmpty || value.startsWith('data:')) return value;
  if (value.startsWith('//')) return 'https:$value';

  final parsed = Uri.tryParse(value);
  if (parsed != null &&
      (parsed.scheme == 'http' || parsed.scheme == 'https')) {
    if (parsed.path.startsWith('/api/uploads/')) {
      return parsed.replace(path: parsed.path.substring(4)).toString();
    }
    return value;
  }

  final origin = source.toUpperCase() == 'SCHOOL'
      ? CommunityClient.origin
      : DioClient.origin;
  final uploadPath = value.replaceFirst(
    RegExp(r'^/?api/uploads/'),
    '/uploads/',
  );
  final normalizedPath = uploadPath.startsWith('/')
      ? uploadPath
      : '/$uploadPath';
  return '$origin$normalizedPath';
}

class FeedApi {
  FeedApi._();
  static final FeedApi instance = FeedApi._();

  Dio get _dio => DioClient.instance.client;
  Dio get _communityDio => CommunityClient.instance.client;

  (String, String) _profileParts(String value) {
    final parts = value.split(':');
    if (parts.length > 1 && (parts.first == 'SCHOOL' || parts.first == 'COLLEGE')) {
      return (parts.first, parts.skip(1).join(':'));
    }
    return ('', value);
  }

  String _profilePath(String value, [String suffix = '']) {
    final (source, id) = _profileParts(value);
    final effectiveSource = source.isEmpty ? 'SCHOOL' : source;
    return '/community/profiles/${Uri.encodeComponent(effectiveSource)}/${Uri.encodeComponent(id)}$suffix';
  }

  Future<FeedListResponse> list({
    int page = 1,
    int take = 20,
    bool breakingOnly = false,
    bool following = false,
    String? search,
    String? category,
    String? authorId,
  }) async {
    final (authorSource, normalizedAuthorId) = authorId == null
        ? (null, null)
        : _profileParts(authorId);
    final sourceTake = (page * take).clamp(take, 50).toInt();
    final requests = await Future.wait<FeedListResponse?>([
      () async {
        try {
          final res = await _dio.get('/feed', queryParameters: {
            'page': 1,
            'take': sourceTake,
            if (following) 'following': true,
            if (search != null && search.isNotEmpty) 'search': search,
            if (category != null && category.isNotEmpty) 'category': category,
            if (authorSource == 'COLLEGE') 'authorId': normalizedAuthorId,
          });
          return FeedListResponse.fromJson(
            Map<String, dynamic>.from(res.data as Map),
          );
        } catch (_) {
          return null;
        }
      }(),
      () async {
        try {
          final res = await _communityDio.get(
            '/community/feed',
            queryParameters: {
              'page': 1,
              'limit': sourceTake,
              'source': 'SCHOOL',
              if (following) 'following': true,
              if (category != null && category.isNotEmpty) 'category': category,
              if (authorSource == 'SCHOOL') 'authorSource': authorSource,
              if (authorSource == 'SCHOOL' && normalizedAuthorId != null)
                'authorId': normalizedAuthorId,
            },
            options: Options(extra: {'skipCollegeFallback': true}),
          );
          return FeedListResponse.fromJson(
            Map<String, dynamic>.from(res.data as Map),
          );
        } catch (_) {
          return null;
        }
      }(),
    ]);
    final college = requests[0];
    final school = requests[1];
    if (college == null && school == null) {
      throw StateError('Could not load feed posts from either institution.');
    }
    final all = <FeedPost>[
      ...(college?.posts ?? const []),
      ...(school?.posts ?? const []),
    ]..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    final start = ((page - 1) * take).clamp(0, all.length).toInt();
    final end = (start + take).clamp(start, all.length).toInt();
    final total = (college?.total ?? 0) + (school?.total ?? 0);
    final hasMore = all.length > end ||
        (college?.totalPages ?? 1) > 1 ||
        (school?.totalPages ?? 1) > 1;
    return FeedListResponse(
      posts: all.sublist(start, end),
      page: page,
      take: take,
      total: total > 0 ? total : all.length,
      totalPages: hasMore ? page + 1 : page,
    );
  }

  /// Follow / unfollow a user (Twitter/Instagram-style).
  Future<Map<String, dynamic>> follow(String id, bool on) async {
    final res = await _communityDio.post(_profilePath(id, '/follow'), data: {'on': on});
    return (res.data as Map).cast<String, dynamic>();
  }

  Future<List<FollowUser>> followRequests() async {
    final res = await _communityDio.get('/community/follow-requests');
    return (res.data as List)
        .map((e) => FollowUser.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<void> respondToFollowRequest(String profileId, {required bool accept}) async {
    final parts = _profileParts(profileId);
    if (parts.$1.isEmpty) throw ArgumentError.value(profileId, 'profileId');
    await _communityDio.patch(
      '/community/follow-requests/${Uri.encodeComponent(parts.$1)}/${Uri.encodeComponent(parts.$2)}',
      data: {'accept': accept},
    );
  }

  Future<Map<String, dynamic>> clap(String id, bool on, {String source = 'COLLEGE'}) async {
    if (source == 'SCHOOL') {
      final res = await _communityDio.post(
          '/community/feed/school/${Uri.encodeComponent(id)}/clap', data: {'on': on});
      return (res.data as Map).cast<String, dynamic>();
    }
    final res = await _dio.post('/feed/$id/clap', data: {'on': on});
    return (res.data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> repost(String id, bool on, {String source = 'COLLEGE'}) async {
    if (source == 'SCHOOL') {
      final res = await _communityDio.post(
          '/community/feed/school/${Uri.encodeComponent(id)}/circulate', data: {'on': on});
      return (res.data as Map).cast<String, dynamic>();
    }
    final res = await _dio.post('/feed/$id/repost', data: {'on': on});
    return (res.data as Map).cast<String, dynamic>();
  }

  Future<List<FeedComment>> comments(String id, {String source = 'COLLEGE'}) async {
    final res = source == 'SCHOOL'
        ? await _communityDio.get('/community/feed/school/${Uri.encodeComponent(id)}/comments')
        : await _dio.get('/feed/$id/comments');
    return (res.data as List)
        .map((e) => FeedComment.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<FeedComment> addComment(String id,
      {required String content, String? parentId, String source = 'COLLEGE'}) async {
    final res = source == 'SCHOOL'
        ? await _communityDio.post('/community/feed/school/${Uri.encodeComponent(id)}/comments', data: {
            'content': content,
            if (parentId != null) 'parentId': parentId,
          })
        : await _dio.post('/feed/$id/comments', data: {
      'content': content,
      if (parentId != null) 'parentId': parentId,
    });
    return FeedComment.fromJson((res.data as Map).cast<String, dynamic>());
  }

  Future<void> updateComment(String cid, String content, {String source = 'COLLEGE'}) async {
    if (source == 'SCHOOL') {
      await _communityDio.patch('/community/feed/comments/${Uri.encodeComponent(cid)}', data: {'content': content});
    } else {
      await _dio.patch('/feed/comments/$cid', data: {'content': content});
    }
  }

  Future<void> removeComment(String cid, {String source = 'COLLEGE'}) async {
    if (source == 'SCHOOL') {
      await _communityDio.delete('/community/feed/comments/${Uri.encodeComponent(cid)}');
    } else {
      await _dio.delete('/feed/comments/$cid');
    }
  }

  Future<void> report(String id, String reason) async {
    await _dio.post('/feed/$id/reports', data: {'reason': reason});
  }

  Future<FeedProfile> getProfile(String id) async {
    final res = await _communityDio.get(_profilePath(id));
    return FeedProfile.fromJson((res.data as Map).cast<String, dynamic>());
  }

  Future<List<FeedProfile>> searchProfiles(String query) async {
    final res = await _communityDio.get('/community/profiles',
        queryParameters: {'search': query.trim()});
    return (res.data as List)
        .map((entry) => FeedProfile.fromJson((entry as Map).cast<String, dynamic>()))
        .toList();
  }

  /// Followers of a profile (User or CollegeAdmin identities).
  Future<List<FollowUser>> followers(String id) async {
    final res = await _communityDio.get(_profilePath(id, '/followers'));
    return (res.data as List)
        .map((e) => FollowUser.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
  }

  /// Accounts a profile is following.
  Future<List<FollowUser>> following(String id) async {
    final res = await _communityDio.get(_profilePath(id, '/following'));
    return (res.data as List)
        .map((e) => FollowUser.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<void> updateProfile(
      {String? bio, String? coverUrl, String? avatarUrl}) async {
    await _dio.patch('/feed/profiles/me', data: {
      if (bio != null) 'bio': bio,
      if (coverUrl != null) 'coverUrl': coverUrl,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
    });
  }

  /// Uploads a profile avatar image and returns the saved URL.
  Future<String> uploadAvatar(Uint8List bytes, String filename) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: _withExt(filename)),
    });
    // Force multipart (overrides the client's default JSON content-type).
    final res = await _dio.post('/feed/profiles/avatar',
        data: form, options: Options(contentType: null));
    return (res.data as Map)['avatarUrl']?.toString() ?? '';
  }

  /// Uploads a profile cover/banner image and returns the saved URL.
  Future<String> uploadCover(Uint8List bytes, String filename) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: _withExt(filename)),
    });
    final res = await _dio.post('/feed/profiles/cover',
        data: form, options: Options(contentType: null));
    return (res.data as Map)['coverUrl']?.toString() ?? '';
  }

  /// Ensure the filename carries an allowed image extension (some pickers
  /// return names without one, which the backend rejects).
  String _withExt(String name) {
    final lower = name.toLowerCase();
    const allowed = ['.jpg', '.jpeg', '.png', '.gif', '.webp'];
    if (allowed.any(lower.endsWith)) return name;
    return '$name.jpg';
  }

  /// Ensure the filename carries an allowed video extension.
  String _videoWithExt(String name) {
    final lower = name.toLowerCase();
    const allowed = ['.mp4', '.mov', '.webm', '.mkv'];
    if (allowed.any(lower.endsWith)) return name;
    return '$name.mp4';
  }

  /// MIME type for a video file extension — matches the working
  /// video_upload_service.dart reference so multer's fileFilter accepts it.
  MediaType? _videoContentType(String? fileName) {
    final ext = fileName != null ? fileName.split('.').last.toLowerCase() : '';
    switch (ext) {
      case 'mp4':
        return MediaType('video', 'mp4');
      case 'mov':
        return MediaType('video', 'quicktime');
      case 'webm':
        return MediaType('video', 'webm');
      case 'mkv':
        return MediaType('video', 'x-matroska');
      default:
        return null;
    }
  }

  Future<List<FeedPost>> profilePosts(String id,
      {String tab = 'posts', int page = 1}) async {
    final (source, profileId) = _profileParts(id);
    final res = await _communityDio.get('/community/feed', queryParameters: {
      'page': page,
      'limit': 20,
      'tab': tab,
      if (source.isNotEmpty) 'authorSource': source,
      'authorId': profileId,
    });
    final raw = (res.data['posts'] as List?) ?? [];
    final posts = raw
        .map((e) => FeedPost.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return tab == 'media'
        ? posts
            .where((post) =>
                (post.imageUrl?.isNotEmpty ?? false) ||
                (post.videoUrl?.isNotEmpty ?? false))
            .toList()
        : posts;
  }

  Future<void> remove(String id) async {
    await _dio.delete('/feed/$id');
  }

  Future<FeedPost> getOne(String id) async {
    final res = await _dio.get('/feed/$id');
    return FeedPost.fromJson(res.data as Map<String, dynamic>);
  }

  Future<FeedPost> create({
    required String title,
    String? content,
    String? category,
    String? imageUrl,
    Uint8List? imageBytes,
    String? imageFileName,
    Uint8List? videoBytes,
    String? videoFileName,
    File? videoFile,        // stream from disk — preferred for video (no RAM load)
    bool isBreaking = false,
    String? publishedAt,
  }) async {
    // Build video part (stream from disk first; fall back to in-memory bytes).
    final videoEntry = <String, dynamic>{};
    if (videoFile != null) {
      final name = _videoWithExt(videoFileName ?? videoFile.path.split('/').last);
      videoEntry['video'] = MultipartFile.fromFile(videoFile.path,
          filename: name, contentType: _videoContentType(name));
    } else if (videoBytes != null) {
      final name = _videoWithExt(videoFileName ?? 'video.mp4');
      videoEntry['video'] = MultipartFile.fromBytes(videoBytes,
          filename: name, contentType: _videoContentType(name));
    }

    final formData = FormData.fromMap({
      'title': title,
      if (content != null) 'content': content,
      if (category != null && category.isNotEmpty) 'category': category,
      if (imageUrl != null) 'imageUrl': imageUrl,
      if (imageBytes != null)
        'image': MultipartFile.fromBytes(imageBytes, filename: imageFileName ?? 'image.jpg'),
      if (videoEntry.isNotEmpty) ...videoEntry,
      if (isBreaking) 'isBreaking': true,
      if (publishedAt != null) 'publishedAt': publishedAt,
    });
    final res = await _dio.post('/feed', data: formData, options: Options(contentType: null));
    return FeedPost.fromJson(res.data as Map<String, dynamic>);
  }

  Future<FeedPost> update(String id, {
    String? title,
    String? content,
    String? imageUrl,
    bool? isBreaking,
    String? publishedAt,
  }) async {
    final data = <String, dynamic>{};
    if (title != null) data['title'] = title;
    if (content != null) data['content'] = content;
    if (imageUrl != null) data['imageUrl'] = imageUrl;
    if (isBreaking != null) data['isBreaking'] = isBreaking;
    if (publishedAt != null) data['publishedAt'] = publishedAt;
    final res = await _dio.patch('/feed/$id', data: data);
    return FeedPost.fromJson(res.data as Map<String, dynamic>);
  }
}
