
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/profile_model.dart';
import '../../data/repositories/profile_repository.dart';
import '../../../feeds/data/models/post_model.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository();
});

final myProfileProvider = FutureProvider<ProfileModel>((ref) {
  return ref.read(profileRepositoryProvider).getMyProfile();
});

final userProfileProvider =
    FutureProvider.family<ProfileModel, String>((ref, userId) {
  return ref.read(profileRepositoryProvider).getProfile(userId);
});

final profilePostsProvider =
    FutureProvider.family<ProfilePostsResult, String>((ref, userId) {
  return ref.read(profileRepositoryProvider).getProfilePosts(userId);
});

class ProfilePostsNotifier
    extends StateNotifier<AsyncValue<List<PostModel>>> {
  final ProfileRepository repository;
  final String userId;

  String? _nextCursor;
  bool _hasMore = true;
  bool _isLoadingMore = false;

  ProfilePostsNotifier(this.repository, this.userId)
      : super(const AsyncValue.loading()) {
    loadInitial();
  }

  Future<void> loadInitial() async {
    state = const AsyncValue.loading();

    try {
      final result = await repository.getProfilePosts(userId);

      _nextCursor = result.nextCursor;
      _hasMore = result.hasMore;

      state = AsyncValue.data(result.posts);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> loadMore() async {
    if (_isLoadingMore || !_hasMore || _nextCursor == null) {
      return;
    }

    _isLoadingMore = true;

    try {
      final result = await repository.getProfilePosts(
        userId,
        cursor: _nextCursor,
      );

      final currentPosts = state.valueOrNull ?? [];

      state = AsyncValue.data([
        ...currentPosts,
        ...result.posts,
      ]);

      _nextCursor = result.nextCursor;
      _hasMore = result.hasMore;
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    } finally {
      _isLoadingMore = false;
    }
  }
}


final profileFollowersProvider =
    FutureProvider.family<List<ProfileModel>, String>((ref, userId) {
  return ref.read(profileRepositoryProvider).getFollowers(userId);
});

final profileFollowingProvider =
    FutureProvider.family<List<ProfileModel>, String>((ref, userId) {
  return ref.read(profileRepositoryProvider).getFollowing(userId);
});


final profilePostsNotifierProvider = StateNotifierProvider.family<
    ProfilePostsNotifier, AsyncValue<List<PostModel>>, String>(
  (ref, userId) {
    return ProfilePostsNotifier(
      ref.read(profileRepositoryProvider),
      userId,
    );
  },
);
