import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/feed_admin_models.dart';
import '../../data/repositories/feed_admin_repository.dart';
// ⚠️ Import DioClient — path may need adjustment (see "Verify import path" below)
import '../../../../core/network/dio_client.dart';

final feedAdminRepositoryProvider = Provider<FeedAdminRepository>((ref) {
  return FeedAdminRepository();
});

// ADMIN dashboard — via repository
final feedAdminDashboardProvider =
    FutureProvider.autoDispose<FeedAdminDashboardModel>((ref) async {
  return ref.watch(feedAdminRepositoryProvider).dashboard();
});

// SUPER_ADMIN platform-wide dashboard — direct HTTP
final feedAdminPlatformDashboardProvider =
    FutureProvider.autoDispose<FeedAdminDashboardModel>((ref) async {
  final res =
      await DioClient.instance.client.get('/admin/feed/dashboard/platform');
  return FeedAdminDashboardModel.fromJson(res.data as Map<String, dynamic>);
});

final feedAdminFilterProvider =
    StateProvider<FeedAdminFilter>((ref) => const FeedAdminFilter());

final feedAdminPostsProvider =
    FutureProvider.autoDispose<FeedPostsPageResult>((ref) async {
  final f = ref.watch(feedAdminFilterProvider);
  return ref.watch(feedAdminRepositoryProvider).posts(
        search: f.search,
        category: f.category,
        status: f.status,
        page: f.page,
      );
});

final feedAdminReportsProvider =
    FutureProvider.autoDispose<List<ReportedPostModel>>((ref) async {
  return ref.watch(feedAdminRepositoryProvider).reports();
});

final feedAdminCommentsProvider =
    FutureProvider.autoDispose<List<AdminCommentModel>>((ref) async {
  return ref.watch(feedAdminRepositoryProvider).comments();
});
