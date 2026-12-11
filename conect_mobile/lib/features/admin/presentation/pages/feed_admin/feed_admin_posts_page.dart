import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/feed_admin_provider.dart';
import '../../../data/models/feed_admin_models.dart';
import '../../../data/models/feed_admin_models.dart';

class FeedAdminPostsPage extends ConsumerStatefulWidget {
  final String? initialStatus;
  final String pageTitle;

  const FeedAdminPostsPage({
    super.key,
    this.initialStatus,
    this.pageTitle = 'All Posts',
  });

  @override
  ConsumerState<FeedAdminPostsPage> createState() => _FeedAdminPostsPageState();
}

class _FeedAdminPostsPageState extends ConsumerState<FeedAdminPostsPage> {
  final _searchCtrl = TextEditingController();
  String? _status;

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(feedAdminFilterProvider.notifier).state = FeedAdminFilter(
        status: _status,
        page: 1,
      );
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _apply() {
    ref.read(feedAdminFilterProvider.notifier).state = FeedAdminFilter(
      status: _status,
      search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
      page: 1,
    );
  }

  Future<void> _delete(FeedPostModel p) async {
    final t = ref.read(themeTokensProvider);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title: Text('Delete post?', style: TextStyle(color: t.textPrimary)),
        content: Text(
          'This action cannot be undone. All comments and reactions will be removed.',
          style: TextStyle(color: t.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: t.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Delete', style: TextStyle(color: t.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(feedAdminRepositoryProvider).deletePost(p.id);
      ref.invalidate(feedAdminPostsProvider);
      ref.invalidate(feedAdminDashboardProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post deleted')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _changeStatus(FeedPostModel p, String status) async {
    try {
      await ref.read(feedAdminRepositoryProvider).updateStatus(p.id, status);
      ref.invalidate(feedAdminPostsProvider);
      ref.invalidate(feedAdminDashboardProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status â†’ $status')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(feedAdminPostsProvider);

    return Scaffold(
      backgroundColor: t.background,
      body: Column(
        children: [
          Container(
            color: t.surface,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onSubmitted: (_) => _apply(),
                  style: TextStyle(color: t.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Search posts or authorsâ€¦',
                    hintStyle: TextStyle(color: t.textMuted, fontSize: 13),
                    prefixIcon: Icon(Icons.search, color: t.textMuted),
                    filled: true,
                    fillColor: t.background,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  value: _status,
                  dropdownColor: t.surface,
                  style: TextStyle(color: t.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'Status',
                    labelStyle: TextStyle(color: t.textMuted, fontSize: 12),
                    filled: true,
                    fillColor: t.background,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All status')),
                    DropdownMenuItem(
                        value: 'PUBLISHED', child: Text('Published')),
                    DropdownMenuItem(
                        value: 'PENDING_APPROVAL', child: Text('Pending')),
                    DropdownMenuItem(value: 'DRAFT', child: Text('Draft')),
                    DropdownMenuItem(
                        value: 'REJECTED', child: Text('Rejected')),
                  ],
                  onChanged: (v) {
                    setState(() => _status = v);
                    _apply();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: t.primary,
              onRefresh: () async => ref.invalidate(feedAdminPostsProvider),
              child: async.when(
                loading: () =>
                    Center(child: CircularProgressIndicator(color: t.primary)),
                error: (e, _) => Center(
                    child: Text('$e', style: TextStyle(color: t.danger))),
                data: (r) {
                  if (r.items.isEmpty) return _emptyState(t);
                  return ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(12),
                    itemCount: r.items.length + 1,
                    itemBuilder: (_, i) {
                      if (i == r.items.length) return _pagination(t, r);
                      return _postCard(t, r.items[i]);
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _postCard(ThemeTokens t, FeedPostModel p) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (p.authorAvatarUrl != null)
                CircleAvatar(
                  radius: 16,
                  backgroundImage: NetworkImage(p.authorAvatarUrl!),
                )
              else
                CircleAvatar(
                  radius: 16,
                  backgroundColor: t.primary.withOpacity(0.1),
                  child: Text(
                    p.authorName.isNotEmpty
                        ? p.authorName[0].toUpperCase()
                        : '?',
                    style: TextStyle(
                        color: t.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12),
                  ),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.authorName,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: t.textPrimary)),
                    Text(
                      '${p.authorRole} Â· ${DateFormat.MMMd().add_Hm().format(p.createdAt)}',
                      style: TextStyle(fontSize: 10.5, color: t.textMuted),
                    ),
                  ],
                ),
              ),
              _statusChip(t, p.status),
            ],
          ),
          const SizedBox(height: 10),
          if (p.title != null && p.title!.isNotEmpty)
            Text(p.title!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: t.textPrimary)),
          Text(p.content,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style:
                  TextStyle(fontSize: 12.5, color: t.textPrimary, height: 1.4)),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.favorite, size: 12, color: t.textMuted),
              const SizedBox(width: 3),
              Text('${p.reactionsCount}',
                  style: TextStyle(fontSize: 10.5, color: t.textMuted)),
              const SizedBox(width: 10),
              Icon(Icons.comment, size: 12, color: t.textMuted),
              const SizedBox(width: 3),
              Text('${p.commentsCount}',
                  style: TextStyle(fontSize: 10.5, color: t.textMuted)),
              if (p.reportsCount > 0) ...[
                const SizedBox(width: 10),
                Icon(Icons.flag, size: 12, color: t.danger),
                const SizedBox(width: 3),
                Text('${p.reportsCount}',
                    style: TextStyle(
                        fontSize: 10.5,
                        color: t.danger,
                        fontWeight: FontWeight.w700)),
              ],
              const Spacer(),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, size: 16, color: t.textMuted),
                color: t.surface,
                onSelected: (v) {
                  if (v == 'delete') {
                    _delete(p);
                  } else {
                    _changeStatus(p, v);
                  }
                },
                itemBuilder: (_) => [
                  if (p.status != 'PUBLISHED')
                    PopupMenuItem(
                      value: 'PUBLISHED',
                      child: Text('Publish',
                          style: TextStyle(color: t.success, fontSize: 12.5)),
                    ),
                  if (p.status != 'REJECTED')
                    PopupMenuItem(
                      value: 'REJECTED',
                      child: Text('Reject',
                          style: TextStyle(color: t.danger, fontSize: 12.5)),
                    ),
                  if (p.status != 'PENDING_APPROVAL')
                    PopupMenuItem(
                      value: 'PENDING_APPROVAL',
                      child: Text('Move to approval',
                          style: TextStyle(color: t.warning, fontSize: 12.5)),
                    ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('Delete',
                        style: TextStyle(color: t.danger, fontSize: 12.5)),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusChip(ThemeTokens t, String status) {
    final color = status == 'PUBLISHED'
        ? t.success
        : status == 'PENDING_APPROVAL'
            ? t.warning
            : status == 'DRAFT'
                ? t.accent
                : t.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status.replaceAll('_', ' '),
          style: TextStyle(
              color: color, fontSize: 9, fontWeight: FontWeight.w800)),
    );
  }

  Widget _pagination(ThemeTokens t, FeedPostsPageResult r) {
    final totalPages = (r.total / r.limit).ceil();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            onPressed: r.page <= 1
                ? null
                : () => ref.read(feedAdminFilterProvider.notifier).state = ref
                    .read(feedAdminFilterProvider)
                    .copyWith(page: r.page - 1),
            icon: Icon(Icons.chevron_left, color: t.textPrimary),
          ),
          Text('Page ${r.page} of $totalPages Â· ${r.total} total',
              style: TextStyle(fontSize: 12, color: t.textMuted)),
          IconButton(
            onPressed: r.page >= totalPages
                ? null
                : () => ref.read(feedAdminFilterProvider.notifier).state = ref
                    .read(feedAdminFilterProvider)
                    .copyWith(page: r.page + 1),
            icon: Icon(Icons.chevron_right, color: t.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(ThemeTokens t) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 80),
          Icon(Icons.dynamic_feed, size: 56, color: t.textMuted),
          const SizedBox(height: 12),
          Center(
            child: Text('No posts found',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: t.textPrimary)),
          ),
        ],
      );
}
