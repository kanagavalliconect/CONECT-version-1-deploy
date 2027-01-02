import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/follow_provider.dart';

class FollowButton extends ConsumerStatefulWidget {
  final String userId;
  final String? currentUserId;

  const FollowButton({
    super.key,
    required this.userId,
    this.currentUserId,
  });

  @override
  ConsumerState<FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends ConsumerState<FollowButton> {
  bool _isProcessing = false;

  Future<void> _toggleFollow(bool isFollowing) async {
    if (_isProcessing) return;

    setState(() => _isProcessing = true);

    try {
      final repository = ref.read(followRepositoryProvider);

      if (isFollowing) {
        await repository.unfollow(widget.userId);
      } else {
        await repository.follow(widget.userId);
      }

      ref.invalidate(followStatsProvider(widget.userId));
      ref.invalidate(followersProvider(widget.userId));
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update follow status: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.userId.isEmpty || widget.userId == widget.currentUserId) {
      return const SizedBox.shrink();
    }

    final statsAsync = ref.watch(
      followStatsProvider(widget.userId),
    );

    return statsAsync.when(
      loading: () => const SizedBox(
        width: 82,
        height: 32,
        child: Center(
          child: SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
            ),
          ),
        ),
      ),
      error: (_, __) => TextButton(
        onPressed: () {
          ref.invalidate(followStatsProvider(widget.userId));
        },
        child: const Text('Retry'),
      ),
      data: (stats) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedButton(
              onPressed: _isProcessing
                  ? null
                  : () => _toggleFollow(
                        stats.isFollowing || stats.followStatus == 'PENDING',
                      ),
              style: OutlinedButton.styleFrom(
                foregroundColor: stats.isFollowing
                    ? Colors.grey.shade700
                    : Theme.of(context).colorScheme.primary,
                side: BorderSide(
                  color: stats.isFollowing
                      ? Colors.grey.shade400
                      : Theme.of(context).colorScheme.primary,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 5,
                ),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              child: _isProcessing
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      stats.isFollowing
                          ? 'Following'
                          : stats.followStatus == 'PENDING'
                              ? 'Requested'
                              : 'Follow',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
            const SizedBox(height: 3),
            Text(
              '${stats.followersCount} followers',
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        );
      },
    );
  }
}
