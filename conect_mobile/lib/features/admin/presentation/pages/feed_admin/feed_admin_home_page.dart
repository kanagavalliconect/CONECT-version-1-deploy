import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/feed_admin_provider.dart';

class FeedAdminHomePage extends ConsumerWidget {
  final bool platformWide;
  const FeedAdminHomePage({super.key, this.platformWide = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final provider = platformWide
        ? feedAdminPlatformDashboardProvider
        : feedAdminDashboardProvider;
    final async = ref.watch(provider);

    return Scaffold(
      backgroundColor: t.background,
      // If used inside SuperAdminShell or AdminScaffold, the shell provides the AppBar.
      // Add a simple AppBar only when opened standalone (e.g., testing).
      appBar: ModalRoute.of(context)?.canPop == true
          ? AppBar(
              backgroundColor: t.primary,
              foregroundColor: t.textOnPrimary,
              title: Text(
                platformWide ? 'Platform Campus Feed' : 'Campus Feed Admin',
                style: TextStyle(
                    fontWeight: FontWeight.w800, color: t.textOnPrimary),
              ),
            )
          : null,
      body: RefreshIndicator(
        color: t.primary,
        onRefresh: () async => ref.invalidate(provider),
        child: async.when(
          loading: () =>
              Center(child: CircularProgressIndicator(color: t.primary)),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 48, color: t.danger),
                  const SizedBox(height: 12),
                  Text('Failed to load feed data',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, color: t.textPrimary)),
                  const SizedBox(height: 6),
                  Text('$e',
                      style: TextStyle(fontSize: 12, color: t.textMuted)),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => ref.invalidate(provider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (d) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _statGrid(t, d),
                const SizedBox(height: 20),
                _toolsGrid(t, context),
                const SizedBox(height: 20),
                Text(
                  platformWide
                      ? 'Recent Posts (All Institutions)'
                      : 'Recent Posts',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: t.textPrimary),
                ),
                const SizedBox(height: 10),
                if (d.recent.isEmpty)
                  _emptyCard(t, 'No posts yet')
                else
                  ...d.recent.map((p) => _recentTile(t, context, p)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statGrid(ThemeTokens t, dynamic d) {
    // ✅ No more Pending/Drafts — approval workflow removed
    final stats = [
      ('Total', '${d.totalPosts}', Icons.dynamic_feed, t.primary),
      ('Published', '${d.publishedPosts}', Icons.public, t.success),
      ('Comments', '${d.totalComments}', Icons.comment, t.purple),
      ('Reactions', '${d.totalReactions}', Icons.favorite, t.orange),
      ('Reports', '${d.pendingReports}', Icons.flag, t.danger),
    ];
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth > 700 ? 3 : 2;
      return GridView.count(
        crossAxisCount: cols,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.5,
        children: stats.map((s) {
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: t.border, width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(s.$3, color: s.$4, size: 20),
                const Spacer(),
                Text(s.$2,
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                        color: s.$4)),
                Text(s.$1,
                    style: TextStyle(
                        fontSize: 11,
                        color: t.textMuted,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          );
        }).toList(),
      );
    });
  }

  Widget _toolsGrid(ThemeTokens t, BuildContext context) {
    final tools = [
      ('All Posts', Icons.list, '/admin/feed/posts'),
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: tools.map((tool) {
        return InkWell(
          onTap: () => context.push(tool.$3),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: t.primary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: t.primary.withOpacity(0.25)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(tool.$2, size: 16, color: t.primary),
                const SizedBox(width: 6),
                Text(tool.$1,
                    style: TextStyle(
                        color: t.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _recentTile(ThemeTokens t, BuildContext context, dynamic p) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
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
              Expanded(
                child: Text(p.title ?? p.content,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: t.textPrimary)),
              ),
              _statusChip(t, p.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            platformWide && p.schoolName != null
                ? '${p.authorName} · ${p.schoolName} · ${p.category} · ${DateFormat.MMMd().add_Hm().format(p.createdAt)}'
                : '${p.authorName} · ${p.category} · ${DateFormat.MMMd().add_Hm().format(p.createdAt)}',
            style: TextStyle(fontSize: 10.5, color: t.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(ThemeTokens t, String status) {
    final color = status == 'PUBLISHED'
        ? t.success
        : status == 'REMOVED'
            ? t.danger
            : t.textMuted;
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

  Widget _emptyCard(ThemeTokens t, String text) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.border, width: 1.2),
        ),
        child: Center(child: Text(text, style: TextStyle(color: t.textMuted))),
      );
}
