
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/follow_repository.dart';

final followRepositoryProvider = Provider<FollowRepository>((ref) {
  return FollowRepository();
});

final followStatsProvider =
    FutureProvider.family<FollowStats, String>((ref, userId) {
  return ref
      .read(followRepositoryProvider)
      .getStats(userId);
});

final followersProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>(
  (ref, userId) {
    return ref
        .read(followRepositoryProvider)
        .getFollowers(userId);
  },
);

final followingProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>(
  (ref, userId) {
    return ref
        .read(followRepositoryProvider)
        .getFollowing(userId);
  },
);
