import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/network/dio_client.dart';

const Color _moderationBurgundy = Color(0xFF0F172A);
const Color _moderationBackground = Color(0xFFF7F7F8);
const Color _moderationText = Color(0xFF252525);
const Color _moderationMuted = Color(0xFF77777D);
const Color _moderationDivider = Color(0xFFEAEAEC);
const Color _moderationGreen = Color(0xFF287A55);
const Color _moderationRed = Color(0xFFB64242);
const Color _moderationAmber = Color(0xFF9A6A19);

final _allPostsProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, filter) async {
  final res = await DioClient.instance.client.get(
    '/admin/super-moderation/all-posts',
    queryParameters: filter.isEmpty ? {} : {'status': filter},
  );

  return res.data as Map<String, dynamic>;
});

final _blockedUsersProvider =
    FutureProvider.autoDispose<List<dynamic>>((ref) async {
  final res = await DioClient.instance.client.get(
    '/admin/super-moderation/blocked-users',
  );

  return res.data as List;
});

class ContentModerationPage extends ConsumerStatefulWidget {
  const ContentModerationPage({super.key});

  @override
  ConsumerState<ContentModerationPage> createState() =>
      _ContentModerationPageState();
}

class _ContentModerationPageState extends ConsumerState<ContentModerationPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  String _filter = '';

  @override
  void initState() {
    super.initState();

    _tabController = TabController(
      length: 2,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _moderationBackground,
      child: Column(
        children: [
          _buildTabHeader(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildPostsTab(),
                _buildBlockedTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabHeader() {
    return Container(
      color: Colors.white,
      child: TabBar(
        controller: _tabController,
        indicatorColor: _moderationBurgundy,
        indicatorWeight: 3,
        indicatorSize: TabBarIndicatorSize.label,
        labelColor: _moderationBurgundy,
        unselectedLabelColor: _moderationMuted,
        labelStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        dividerColor: _moderationDivider,
        tabs: const [
          Tab(
            height: 54,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.article_outlined, size: 19),
                SizedBox(width: 9),
                Text('All Posts'),
              ],
            ),
          ),
          Tab(
            height: 54,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.people_outline, size: 19),
                SizedBox(width: 9),
                Text('Blocked Users'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostsTab() {
    final async = ref.watch(_allPostsProvider(_filter));

    return Column(
      children: [
        _buildFilterSection(),
        Expanded(
          child: async.when(
            loading: () => const _ModerationLoadingState(),
            error: (error, stackTrace) => _ModerationErrorState(
              message: 'Unable to load posts.',
              onRetry: () {
                ref.invalidate(_allPostsProvider(_filter));
              },
            ),
            data: (data) {
              final items = (data['items'] as List?) ?? [];

              if (items.isEmpty) {
                return const _ModerationEmptyState(
                  icon: Icons.article_outlined,
                  title: 'No posts found',
                  subtitle: 'There are no posts matching this filter.',
                );
              }

              return RefreshIndicator(
                color: _moderationBurgundy,
                onRefresh: () async {
                  ref.invalidate(_allPostsProvider(_filter));
                  await ref.read(_allPostsProvider(_filter).future);
                },
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final post = Map<String, dynamic>.from(items[index]);

                    return _PostModerationCard(
                      post: post,
                      onRemoved: () {
                        ref.invalidate(_allPostsProvider(_filter));
                      },
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFilterSection() {
    return Container(
      color: Colors.white,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _filterChip('All', ''),
            _filterChip('Published', 'PUBLISHED'),
            _filterChip('Removed', 'REMOVED'),
            _filterChip('Hidden', 'TEMP_HIDDEN'),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    final active = _filter == value;

    return Padding(
      padding: const EdgeInsets.only(right: 9),
      child: Material(
        color: active ? _moderationBurgundy : Colors.white,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            if (_filter != value) {
              setState(() => _filter = value);
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(
              horizontal: 17,
              vertical: 9,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: active ? _moderationBurgundy : _moderationDivider,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (active) ...[
                  const Icon(
                    Icons.check,
                    size: 14,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: active ? Colors.white : _moderationText,
                    fontSize: 12.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBlockedTab() {
    final async = ref.watch(_blockedUsersProvider);

    return async.when(
      loading: () => const _ModerationLoadingState(),
      error: (error, stackTrace) => _ModerationErrorState(
        message: 'Unable to load blocked users.',
        onRetry: () {
          ref.invalidate(_blockedUsersProvider);
        },
      ),
      data: (users) {
        if (users.isEmpty) {
          return const _ModerationEmptyState(
            icon: Icons.people_outline,
            title: 'No blocked users',
            subtitle: 'There are currently no blocked accounts.',
          );
        }

        return RefreshIndicator(
          color: _moderationBurgundy,
          onRefresh: () async {
            ref.invalidate(_blockedUsersProvider);
            await ref.read(_blockedUsersProvider.future);
          },
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            itemCount: users.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final user = Map<String, dynamic>.from(users[index]);

              return _BlockedUserRow(
                user: user,
                onUnblock: () => _unblockUser(
                  user['id']?.toString() ?? '',
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _unblockUser(String userId) async {
    if (userId.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return const _ModerationConfirmationDialog(
          title: 'Unblock user?',
          message: 'This user will be able to access their account again.',
          confirmText: 'Unblock',
          confirmColor: _moderationBurgundy,
          icon: Icons.lock_open_outlined,
        );
      },
    );

    if (confirmed != true) return;

    try {
      await DioClient.instance.client.post(
        '/admin/super-moderation/users/$userId/unblock',
      );

      if (!mounted) return;

      ref.invalidate(_blockedUsersProvider);

      _showMessage(
        'User unblocked successfully.',
        color: _moderationGreen,
      );
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        'Failed to unblock user: $error',
        color: _moderationRed,
      );
    }
  }

  void _showMessage(
    String message, {
    required Color color,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Post moderation item
// -----------------------------------------------------------------------------

class _PostModerationCard extends ConsumerWidget {
  final Map<String, dynamic> post;
  final VoidCallback onRemoved;

  const _PostModerationCard({
    required this.post,
    required this.onRemoved,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final author = Map<String, dynamic>.from(
      post['author'] is Map ? post['author'] : {},
    );

    final school = Map<String, dynamic>.from(
      post['school'] is Map ? post['school'] : {},
    );

    final status = (post['status'] ?? 'PUBLISHED').toString();
    final isRemoved = status == 'REMOVED';

    final authorName = (author['name'] ?? 'Unknown').toString();
    final authorRole = (author['role'] ?? '').toString();
    final schoolName = (school['name'] ?? '').toString();

    final postId = post['id']?.toString() ?? '';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: _moderationDivider,
          width: 0.8,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAuthorHeader(
              authorName: authorName,
              authorRole: authorRole,
              schoolName: schoolName,
              status: status,
              isRemoved: isRemoved,
            ),
            const SizedBox(height: 17),
            if ((post['title'] ?? '').toString().trim().isNotEmpty) ...[
              Text(
                post['title'].toString(),
                style: const TextStyle(
                  color: _moderationText,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 7),
            ],
            Text(
              (post['content'] ?? '').toString(),
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _moderationMuted,
                fontSize: 13,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 15),
            _buildTimestamp(post['createdAt']),
            const SizedBox(height: 16),
            const Divider(
              height: 1,
              thickness: 1,
              color: _moderationDivider,
            ),
            const SizedBox(height: 14),
            _buildActions(
              context,
              ref,
              author,
              postId,
              isRemoved,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthorHeader({
    required String authorName,
    required String authorRole,
    required String schoolName,
    required String status,
    required bool isRemoved,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: _moderationBurgundy.withValues(alpha: 0.07),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            authorName.isNotEmpty ? authorName[0].toUpperCase() : 'U',
            style: const TextStyle(
              color: _moderationBurgundy,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                authorName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _moderationText,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  if (schoolName.isNotEmpty) schoolName,
                  if (authorRole.isNotEmpty) authorRole,
                ].join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _moderationMuted,
                  fontSize: 11.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _StatusLabel(status: status),
      ],
    );
  }

  Widget _buildTimestamp(dynamic createdAt) {
    String formattedDate = 'Date unavailable';

    try {
      if (createdAt != null) {
        formattedDate = DateFormat('MMM dd, yyyy · HH:mm').format(
          DateTime.parse(createdAt.toString()).toLocal(),
        );
      }
    } catch (_) {
      formattedDate = 'Date unavailable';
    }

    return Row(
      children: [
        const Icon(
          Icons.schedule_outlined,
          size: 15,
          color: _moderationMuted,
        ),
        const SizedBox(width: 7),
        Text(
          formattedDate,
          style: const TextStyle(
            color: _moderationMuted,
            fontSize: 11.5,
          ),
        ),
      ],
    );
  }

  Widget _buildActions(
    BuildContext context,
    WidgetRef ref,
    Map author,
    String postId,
    bool isRemoved,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 420;

        final primaryAction = isRemoved
            ? _outlinedAction(
                label: 'Restore Post',
                icon: Icons.restore_outlined,
                color: _moderationGreen,
                onPressed: () => _restorePost(
                  context,
                  ref,
                  postId,
                ),
              )
            : _outlinedAction(
                label: 'Remove Post',
                icon: Icons.delete_outline,
                color: _moderationBurgundy,
                onPressed: () => _removePost(
                  context,
                  ref,
                  postId,
                ),
              );

        final blockAction = _outlinedAction(
          label: 'Block Author',
          icon: Icons.block_outlined,
          color: _moderationRed,
          onPressed: () => _blockUser(
            context,
            ref,
            author,
          ),
        );

        if (compact) {
          return Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: primaryAction,
              ),
              const SizedBox(height: 9),
              SizedBox(
                width: double.infinity,
                child: blockAction,
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: primaryAction),
            const SizedBox(width: 10),
            Expanded(child: blockAction),
          ],
        );
      },
    );
  }

  Widget _outlinedAction({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 17),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(
          color: color.withValues(alpha: 0.45),
          width: 1,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        textStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
        ),
      ),
    );
  }

  Future<void> _removePost(
    BuildContext context,
    WidgetRef ref,
    String postId,
  ) async {
    if (postId.isEmpty) return;

    final reasonController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return _RemovePostDialog(
          controller: reasonController,
        );
      },
    );

    if (confirmed != true) {
      reasonController.dispose();
      return;
    }

    final reason = reasonController.text.trim();
    reasonController.dispose();

    try {
      await DioClient.instance.client.delete(
        '/admin/super-moderation/posts/$postId',
        data: {'reason': reason},
      );

      onRemoved();

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Post removed successfully.'),
          backgroundColor: _moderationBurgundy,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to remove post: $error'),
          backgroundColor: _moderationRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _restorePost(
    BuildContext context,
    WidgetRef ref,
    String postId,
  ) async {
    if (postId.isEmpty) return;

    try {
      await DioClient.instance.client.post(
        '/admin/super-moderation/posts/$postId/restore',
      );

      onRemoved();

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Post restored successfully.'),
          backgroundColor: _moderationGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to restore post: $error'),
          backgroundColor: _moderationRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _blockUser(
    BuildContext context,
    WidgetRef ref,
    Map author,
  ) async {
    final userId = author['id']?.toString() ?? '';

    if (userId.isEmpty) return;

    final authorName = (author['name'] ?? 'this user').toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return _ModerationConfirmationDialog(
          title: 'Block $authorName?',
          message:
              'This user will be logged out immediately and will not be able to log in until unblocked.',
          confirmText: 'Block Author',
          confirmColor: _moderationRed,
          icon: Icons.block_outlined,
        );
      },
    );

    if (confirmed != true) return;

    try {
      await DioClient.instance.client.post(
        '/admin/super-moderation/users/$userId/block',
      );

      if (!context.mounted) return;

      ref.invalidate(_blockedUsersProvider);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('User blocked successfully.'),
          backgroundColor: _moderationBurgundy,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to block user: $error'),
          backgroundColor: _moderationRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

// -----------------------------------------------------------------------------
// Blocked user row
// -----------------------------------------------------------------------------

class _BlockedUserRow extends StatelessWidget {
  final Map<String, dynamic> user;
  final VoidCallback onUnblock;

  const _BlockedUserRow({
    required this.user,
    required this.onUnblock,
  });

  @override
  Widget build(BuildContext context) {
    final name = (user['name'] ?? 'Unknown').toString();
    final email = (user['email'] ?? '').toString();
    final role = (user['role'] ?? '').toString();

    final school = Map<String, dynamic>.from(
      user['school'] is Map ? user['school'] : {},
    );

    final schoolName = (school['name'] ?? '').toString();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: _moderationDivider,
          width: 0.8,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 430;

          final userDetails = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _moderationRed.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.block_outlined,
                  color: _moderationBurgundy,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _moderationText,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        email,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _moderationMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 5),
                    Text(
                      [
                        if (role.isNotEmpty) role,
                        if (schoolName.isNotEmpty) schoolName,
                      ].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _moderationMuted,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          final unblockButton = OutlinedButton.icon(
            onPressed: onUnblock,
            icon: const Icon(
              Icons.lock_open_outlined,
              size: 17,
            ),
            label: const Text('Unblock'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _moderationBurgundy,
              side: BorderSide(
                color: _moderationBurgundy.withValues(alpha: 0.4),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 11,
              ),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
            ),
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                userDetails,
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: unblockButton,
                ),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: userDetails),
              const SizedBox(width: 12),
              unblockButton,
            ],
          );
        },
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Status label
// -----------------------------------------------------------------------------

class _StatusLabel extends StatelessWidget {
  final String status;

  const _StatusLabel({
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final normalized = status.toUpperCase();

    final Color color;
    final String label;

    switch (normalized) {
      case 'REMOVED':
        color = _moderationRed;
        label = 'Removed';
        break;
      case 'TEMP_HIDDEN':
        color = _moderationAmber;
        label = 'Hidden';
        break;
      case 'PUBLISHED':
        color = _moderationGreen;
        label = 'Published';
        break;
      default:
        color = _moderationMuted;
        label = normalized.replaceAll('_', ' ');
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Loading, error and empty states
// -----------------------------------------------------------------------------

class _ModerationLoadingState extends StatelessWidget {
  const _ModerationLoadingState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox(
        width: 27,
        height: 27,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          color: _moderationBurgundy,
        ),
      ),
    );
  }
}

class _ModerationErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ModerationErrorState({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: _moderationBurgundy,
              size: 38,
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _moderationText,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 17),
              label: const Text('Try again'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _moderationBurgundy,
                side: const BorderSide(
                  color: _moderationBurgundy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModerationEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _ModerationEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.35,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    color: _moderationBurgundy.withValues(alpha: 0.55),
                    size: 43,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    style: const TextStyle(
                      color: _moderationText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _moderationMuted,
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Confirmation dialogs
// -----------------------------------------------------------------------------

class _ModerationConfirmationDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmText;
  final Color confirmColor;
  final IconData icon;

  const _ModerationConfirmationDialog({
    required this.title,
    required this.message,
    required this.confirmText,
    required this.confirmColor,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      title: Row(
        children: [
          Icon(
            icon,
            color: confirmColor,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: _moderationText,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: Text(
        message,
        style: const TextStyle(
          color: _moderationMuted,
          fontSize: 13,
          height: 1.5,
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text(
            'Cancel',
            style: TextStyle(
              color: _moderationMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(
            backgroundColor: confirmColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          child: Text(confirmText),
        ),
      ],
    );
  }
}

class _RemovePostDialog extends StatelessWidget {
  final TextEditingController controller;

  const _RemovePostDialog({
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      title: const Row(
        children: [
          Icon(
            Icons.delete_outline,
            color: _moderationBurgundy,
            size: 23,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Remove this post?',
              style: TextStyle(
                color: _moderationText,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'The post will disappear from every feed.',
            style: TextStyle(
              color: _moderationMuted,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: controller,
            maxLines: 3,
            minLines: 1,
            decoration: InputDecoration(
              labelText: 'Reason (optional)',
              labelStyle: const TextStyle(
                color: _moderationMuted,
                fontSize: 13,
              ),
              filled: true,
              fillColor: _moderationBackground,
              contentPadding: const EdgeInsets.all(13),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: _moderationDivider,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: _moderationBurgundy,
                ),
              ),
            ),
          ),
        ],
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text(
            'Cancel',
            style: TextStyle(
              color: _moderationMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(
            backgroundColor: _moderationBurgundy,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          child: const Text('Remove'),
        ),
      ],
    );
  }
}
