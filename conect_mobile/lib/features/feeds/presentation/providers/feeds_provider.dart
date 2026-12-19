import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../../data/models/post_model.dart';

class FeedState {
  final List<PostModel> posts;
  final String? nextCursor;
  final bool hasMore;
  final bool isLoadingMore;

  const FeedState({
    this.posts = const [],
    this.nextCursor,
    this.hasMore = true,
    this.isLoadingMore = false,
  });

  FeedState copyWith({
    List<PostModel>? posts,
    String? nextCursor,
    bool? hasMore,
    bool? isLoadingMore,
    bool clearCursor = false,
  }) {
    return FeedState(
      posts: posts ?? this.posts,
      nextCursor: clearCursor ? null : (nextCursor ?? this.nextCursor),
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

class FeedsNotifier extends StateNotifier<AsyncValue<FeedState>> {
  FeedsNotifier() : super(const AsyncValue.loading()) {
    refresh();
  }

  String? _category;
  String? _source;

  // Prevent overlapping pagination requests.
  bool _loadingMore = false;
  bool _refreshing = false;
  int _feedGeneration = 0;

  // ------------------------------------------------------------
  // RESPONSE HELPERS
  // ------------------------------------------------------------

  List<dynamic> _extractPosts(dynamic data) {
    if (data is List) {
      return data;
    }

    if (data is Map) {
      final raw = data['posts'] ?? data['data'] ?? data['items'];

      if (raw is List) {
        return raw;
      }
    }

    return [];
  }

  String? _extractCursor(dynamic data) {
    if (data is! Map) return null;

    final meta = data['meta'];
    if (meta is Map) {
      final next = meta['nextCursor'];
      if (next != null && next.toString().isNotEmpty) return next.toString();
      final page = (meta['page'] as num?)?.toInt() ?? 1;
      final totalPages = (meta['totalPages'] as num?)?.toInt() ?? 1;
      if (meta.containsKey('totalPages')) {
        return page < totalPages ? '${page + 1}' : null;
      }
    }

    final pagination = data['pagination'];

    final value = data['nextCursor'] ??
        data['next_cursor'] ??
        data['next'] ??
        (pagination is Map
            ? pagination['nextCursor'] ??
                pagination['next_cursor'] ??
                pagination['next']
            : null);

    if (value == null || value.toString().isEmpty) {
      return null;
    }

    return value.toString();
  }

  bool _extractHasMore(dynamic data, String? cursor) {
    if (data is Map) {
      final meta = data['meta'];
      if (meta is Map) {
        final value = meta['hasMore'];
        if (value is bool) return value;
        final page = (meta['page'] as num?)?.toInt() ?? 1;
        final totalPages = (meta['totalPages'] as num?)?.toInt() ?? 1;
        if (meta.containsKey('totalPages')) return page < totalPages;
      }
      final pagination = data['pagination'];

      final value = data['hasMore'] ??
          data['has_more'] ??
          (pagination is Map
              ? pagination['hasMore'] ?? pagination['has_more']
              : null);

      if (value is bool) return value;
      if (value is String) return value.toLowerCase() == 'true';
    }

    return cursor != null;
  }

  List<PostModel> _parsePosts(dynamic data) {
    return _extractPosts(data)
        .map(
          (item) => PostModel.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  // ------------------------------------------------------------
  // REFRESH FEED
  // ------------------------------------------------------------

  Future<void> refresh({String? category, String? source}) async {
    final generation = ++_feedGeneration;
    _refreshing = true;
    _category = category;
    _source = source;
    _loadingMore = false;

    final previous = state.valueOrNull;

    if (previous == null) {
      state = const AsyncValue.loading();
    } else {
      state = AsyncValue.data(
        previous.copyWith(
          isLoadingMore: false,
          hasMore: true,
          clearCursor: true,
        ),
      );
    }

    try {
      final response = await DioClient.instance.client.get(
        '/community/feed',
        queryParameters: {
          'limit': 25,
          if (category != null && category != 'ALL') 'category': category,
          if (source != null) 'source': source,
        },
      );

      if (generation != _feedGeneration) return;

      final posts = _parsePosts(response.data);
      final cursor = _extractCursor(response.data);
      final hasMore = _extractHasMore(response.data, cursor);

      state = AsyncValue.data(
        FeedState(
          posts: posts,
          nextCursor: cursor,
          hasMore: hasMore,
          isLoadingMore: false,
        ),
      );
    } catch (error, stackTrace) {
      if (generation != _feedGeneration) return;
      if (previous != null) {
        state = AsyncValue.data(previous.copyWith(isLoadingMore: false));
      } else {
        state = AsyncValue.error(error, stackTrace);
      }
    } finally {
      if (generation == _feedGeneration) _refreshing = false;
    }
  }

  // ------------------------------------------------------------
  // LOAD MORE POSTS
  // ------------------------------------------------------------

  Future<void> loadMore() async {
    final current = state.valueOrNull;

    if (current == null ||
        _refreshing ||
        !current.hasMore ||
        current.isLoadingMore ||
        _loadingMore) {
      return;
    }

    _loadingMore = true;
    final generation = _feedGeneration;

    state = AsyncValue.data(
      current.copyWith(isLoadingMore: true),
    );

    try {
      final response = await DioClient.instance.client.get(
        '/community/feed',
        queryParameters: {
          'limit': 25,
          if (_category != null && _category != 'ALL') 'category': _category,
          if (_source != null) 'source': _source,
          if (current.nextCursor != null) 'cursor': current.nextCursor,
        },
      );

      if (generation != _feedGeneration) return;

      final newPosts = _parsePosts(response.data);
      final nextCursor = _extractCursor(response.data);
      final hasMore = _extractHasMore(response.data, nextCursor);

      // Avoid adding duplicate posts.
      final existingIds =
          current.posts.map((p) => '${p.source}:${p.id}').toSet();

      final uniquePosts = newPosts
          .where((post) => !existingIds.contains('${post.source}:${post.id}'))
          .toList();

      final combinedPosts = [
        ...current.posts,
        ...uniquePosts,
      ];

      state = AsyncValue.data(
        FeedState(
          posts: combinedPosts,
          nextCursor: nextCursor,
          hasMore: hasMore && uniquePosts.isNotEmpty,
          isLoadingMore: false,
        ),
      );
    } catch (_) {
      if (generation != _feedGeneration) return;
      // Keep existing posts and allow the user to retry.
      final latest = state.valueOrNull ?? current;

      state = AsyncValue.data(
        latest.copyWith(isLoadingMore: false),
      );
    } finally {
      if (generation == _feedGeneration) _loadingMore = false;
    }
  }

  // ------------------------------------------------------------
  // CREATE POST
  // ------------------------------------------------------------

  Future<bool> createPost({
    required String content,
    String? title,
    String? category,
    String? hashtags,
    String? mediaUrl,
  }) async {
    try {
      final response = await DioClient.instance.client.post(
        '/feeds',
        data: {
          'content': content,
          if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
          if (category != null) 'category': category,
          if (hashtags != null && hashtags.trim().isNotEmpty)
            'hashtags': hashtags.trim(),
          if (mediaUrl != null && mediaUrl.trim().isNotEmpty)
            'mediaUrl': mediaUrl.trim(),
        },
      );

      final newPost = PostModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );

      final current = state.valueOrNull;

      if (current != null) {
        state = AsyncValue.data(
          current.copyWith(
            posts: [
              newPost,
              ...current.posts,
            ],
          ),
        );
      } else {
        await refresh(category: _category);
      }

      return true;
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<bool> updatePost({
    required String postId,
    required String content,
    String? title,
    String? category,
    String? hashtags,
  }) async {
    try {
      final response = await DioClient.instance.client.post(
        '/feeds/$postId',
        data: {
          'content': content.trim(),
          'title': title?.trim() ?? '',
          if (category != null) 'category': category,
          'hashtags': hashtags?.trim() ?? '',
        },
      );

      final current = state.valueOrNull;
      if (current == null) {
        await refresh(category: _category);
        return true;
      }

      final updated = PostModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
      final posts = [...current.posts];
      final index = posts.indexWhere((post) => post.id == postId);
      if (index != -1) posts[index] = updated;
      state = AsyncValue.data(current.copyWith(posts: posts));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deletePost(String postId) async {
    try {
      await DioClient.instance.client.delete('/feeds/$postId');

      final current = state.valueOrNull;
      if (current != null) {
        state = AsyncValue.data(
          current.copyWith(
            posts: current.posts.where((post) => post.id != postId).toList(),
          ),
        );
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  // ------------------------------------------------------------
  // REACTIONS
  // ------------------------------------------------------------

  Future<void> react(String postId, String type) async {
    final current = state.valueOrNull;
    if (current == null) return;

    final index = current.posts.indexWhere(
      (post) => post.id == postId,
    );

    if (index == -1) return;

    final original = current.posts[index];
    final wasSame = original.myReaction == type;

    final updated = original.copyWith(
      reactionsCount: wasSame
          ? (original.reactionsCount - 1).clamp(0, 999999)
          : original.myReaction == null
              ? original.reactionsCount + 1
              : original.reactionsCount,
      myReaction: wasSame ? null : type,
      clearReaction: wasSame,
    );

    final updatedPosts = [...current.posts]..[index] = updated;

    state = AsyncValue.data(
      current.copyWith(posts: updatedPosts),
    );

    try {
      if (wasSame) {
        await DioClient.instance.client.delete(
          '/feeds/$postId/react',
        );
      } else {
        await DioClient.instance.client.post(
          '/feeds/$postId/react',
          data: {'type': type},
        );
      }
    } catch (_) {
      final latest = state.valueOrNull ?? current;

      final rollback = [...latest.posts];
      final rollbackIndex = rollback.indexWhere(
        (post) => post.id == postId,
      );

      if (rollbackIndex != -1) {
        rollback[rollbackIndex] = original;
      }

      state = AsyncValue.data(
        latest.copyWith(posts: rollback),
      );
    }
  }

  // ------------------------------------------------------------
  // SAVE / UNSAVE POST
  // ------------------------------------------------------------

  Future<bool?> toggleSave(String postId) async {
    final current = state.valueOrNull;
    if (current == null) return null;

    final index = current.posts.indexWhere(
      (post) => post.id == postId,
    );

    if (index == -1) return null;

    final original = current.posts[index];

    final updated = original.copyWith(
      isSaved: !original.isSaved,
    );

    final updatedPosts = [...current.posts]..[index] = updated;

    state = AsyncValue.data(
      current.copyWith(posts: updatedPosts),
    );

    try {
      final response = await DioClient.instance.client.post(
        '/feeds/$postId/save',
      );
      final responseData = response.data;
      final saved = responseData is Map && responseData['saved'] is bool
          ? responseData['saved'] as bool
          : updated.isSaved;

      if (saved != updated.isSaved) {
        final latest = state.valueOrNull ?? current;
        final latestPosts = [...latest.posts];
        final latestIndex = latestPosts.indexWhere(
          (post) => post.id == postId,
        );
        if (latestIndex != -1) {
          latestPosts[latestIndex] = latestPosts[latestIndex].copyWith(
            isSaved: saved,
          );
          state = AsyncValue.data(latest.copyWith(posts: latestPosts));
        }
      }

      return saved;
    } catch (_) {
      final latest = state.valueOrNull ?? current;

      final rollback = [...latest.posts];
      final rollbackIndex = rollback.indexWhere(
        (post) => post.id == postId,
      );

      if (rollbackIndex != -1) {
        rollback[rollbackIndex] = original;
      }

      state = AsyncValue.data(
        latest.copyWith(posts: rollback),
      );
      return null;
    }
  }

  // ------------------------------------------------------------
  // SAVED POSTS
  // ------------------------------------------------------------

  Future<List<PostModel>> getSavedPosts() async {
    try {
      final response = await DioClient.instance.client.get(
        '/feeds/saved',
      );

      return _parsePosts(response.data);
    } catch (_) {
      return [];
    }
  }

  // ------------------------------------------------------------
  // COMMENTS
  // ------------------------------------------------------------

  Future<List<dynamic>> getComments(String postId) async {
    try {
      final response = await DioClient.instance.client.get(
        '/feeds/$postId/comments',
      );

      if (response.data is List) {
        return response.data as List;
      }

      if (response.data is Map) {
        return response.data['comments'] as List? ?? [];
      }

      return [];
    } catch (_) {
      return [];
    }
  }

  // ------------------------------------------------------------
  // ADD COMMENT
  // ------------------------------------------------------------

  Future<bool> addComment(
    String postId,
    String content, {
    String? parentId,
  }) async {
    try {
      await DioClient.instance.client.post(
        '/feeds/$postId/comments',
        data: {
          'content': content,
          if (parentId != null) 'parentId': parentId,
        },
      );

      final current = state.valueOrNull;

      if (current != null) {
        final index = current.posts.indexWhere(
          (post) => post.id == postId,
        );

        if (index != -1) {
          final updated = current.posts[index].copyWith(
            commentsCount: current.posts[index].commentsCount + 1,
          );

          final posts = [...current.posts]..[index] = updated;

          state = AsyncValue.data(
            current.copyWith(posts: posts),
          );
        }
      }

      return true;
    } catch (_) {
      return false;
    }
  }

  // ------------------------------------------------------------
  // UPDATE COMMENT COUNT
  // ------------------------------------------------------------

  void bumpCommentCount(String postId, int delta) {
    final current = state.valueOrNull;
    if (current == null) return;

    final index = current.posts.indexWhere(
      (post) => post.id == postId,
    );

    if (index == -1) return;

    final updated = current.posts[index].copyWith(
      commentsCount:
          (current.posts[index].commentsCount + delta).clamp(0, 999999),
    );

    final posts = [...current.posts]..[index] = updated;

    state = AsyncValue.data(
      current.copyWith(posts: posts),
    );
  }
}

// ------------------------------------------------------------
// PROVIDERS
// ------------------------------------------------------------

final feedsProvider =
    StateNotifierProvider<FeedsNotifier, AsyncValue<FeedState>>(
  (ref) => FeedsNotifier(),
);

final commentsProvider = FutureProvider.family<List<dynamic>, String>(
  (ref, postId) {
    return ref.read(feedsProvider.notifier).getComments(postId);
  },
);

Future<void> addComment(
  WidgetRef ref,
  String postId,
  String content, {
  String? parentId,
}) async {
  await ref.read(feedsProvider.notifier).addComment(
        postId,
        content,
        parentId: parentId,
      );

  ref.invalidate(commentsProvider(postId));
}
