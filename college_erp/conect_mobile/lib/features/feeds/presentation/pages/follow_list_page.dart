import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/cached_image.dart';
import '../../data/feed_api.dart';
import '../../data/feed_models.dart';

/// Shows a profile's Followers or Following list (real data).
class FollowListPage extends ConsumerStatefulWidget {
  final String userId;
  final String title;
  final bool following; // true = following list, false = followers list
  const FollowListPage({
    super.key,
    required this.userId,
    required this.title,
    required this.following,
  });

  @override
  ConsumerState<FollowListPage> createState() => _FollowListPageState();
}

class _FollowListPageState extends ConsumerState<FollowListPage> {
  late Future<List<FollowUser>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.following
        ? FeedApi.instance.following(widget.userId)
        : FeedApi.instance.followers(widget.userId);
  }

  String _full(String path) =>
      path.startsWith('http') ? path : '${DioClient.origin}$path';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(widget.title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
      ),
      body: FutureBuilder<List<FollowUser>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }
          final list = snap.data ?? const [];
          if (list.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.people_outline_rounded,
                      size: 44, color: AppColors.textMuted),
                  const SizedBox(height: 12),
                  Text(widget.following ? 'Not following anyone yet' : 'No followers yet',
                      style: const TextStyle(color: AppColors.textMuted)),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: list.length,
            itemBuilder: (_, i) => _tile(list[i]),
          );
        },
      ),
    );
  }

  Widget _tile(FollowUser u) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.primary.withOpacity(0.12),
            child: (u.avatarUrl != null && u.avatarUrl!.isNotEmpty)
                ? ClipOval(
                    child: CachedImage(_full(u.avatarUrl!),
                        width: 48, height: 48, fit: BoxFit.cover),
                  )
                : Text(u.name.isNotEmpty ? u.name[0].toUpperCase() : '?',
                    style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(u.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: AppColors.textPrimary)),
                if ((u.role ?? '').isNotEmpty)
                  Text(_role(u.role!),
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.textMuted)),
              ],
            ),
          ),
          if (u.isMe)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.10),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text('You',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary)),
            ),
        ],
      ),
    );
  }

  String _role(String r) => switch (r) {
        'COLLEGE_STUDENT' || 'STUDENT' => 'Student',
        'COLLEGE_FACULTY' || 'TEACHER' => 'Teacher',
        'PARENT' => 'Parent',
        'COLLEGE_ADMIN' => 'College Admin',
        _ => r,
      };
}