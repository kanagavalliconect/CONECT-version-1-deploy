import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/feed_admin_provider.dart';
import '../../../data/models/feed_admin_models.dart';
import '../../../data/models/feed_admin_models.dart';

class FeedAdminNotificationPage extends ConsumerStatefulWidget {
  const FeedAdminNotificationPage({super.key});

  @override
  ConsumerState<FeedAdminNotificationPage> createState() =>
      _FeedAdminNotificationPageState();
}

class _FeedAdminNotificationPageState
    extends ConsumerState<FeedAdminNotificationPage> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _category = 'NOTICE';
  final Set<String> _targets = {'STUDENT', 'TEACHER', 'PARENT'};
  bool _sending = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Title and body are required')),
      );
      return;
    }
    setState(() => _sending = true);
    try {
      await ref.read(feedAdminRepositoryProvider).notify(
            title: _title.text.trim(),
            body: _body.text.trim(),
            targetRoles: _targets.toList(),
            category: _category,
          );
      ref.invalidate(feedAdminDashboardProvider);
      ref.invalidate(feedAdminPostsProvider);
      _title.clear();
      _body.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Announcement published âœ“')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: t.background,
        body: TabBarView(
          children: [
            _notifyTab(t),
            _reportsTab(t),
            _commentsTab(t),
          ],
        ),
      ),
    );
  }

  Widget _notifyTab(ThemeTokens t) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Send Announcement',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: t.textPrimary)),
        const SizedBox(height: 4),
        Text('Posts directly to the campus feed',
            style: TextStyle(fontSize: 12, color: t.textMuted)),
        const SizedBox(height: 16),
        TextField(
          controller: _title,
          style: TextStyle(color: t.textPrimary),
          decoration: _inputDecoration(t, 'Title'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _body,
          maxLines: 5,
          style: TextStyle(color: t.textPrimary),
          decoration: _inputDecoration(t, 'Message body'),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          value: _category,
          dropdownColor: t.surface,
          style: TextStyle(color: t.textPrimary),
          decoration: _inputDecoration(t, 'Category'),
          items: const [
            DropdownMenuItem(value: 'NOTICE', child: Text('Notice')),
            DropdownMenuItem(value: 'EVENTS', child: Text('Events')),
            DropdownMenuItem(
                value: 'ACHIEVEMENTS', child: Text('Achievements')),
            DropdownMenuItem(value: 'SPORTS', child: Text('Sports')),
          ],
          onChanged: (v) => setState(() => _category = v ?? 'NOTICE'),
        ),
        const SizedBox(height: 16),
        Text('Notify:',
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, color: t.textMuted)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ['STUDENT', 'TEACHER', 'PARENT', 'ADMIN']
              .map((role) => FilterChip(
                    label: Text(role,
                        style: TextStyle(
                            fontSize: 11,
                            color: _targets.contains(role)
                                ? t.textOnPrimary
                                : t.textPrimary)),
                    selected: _targets.contains(role),
                    selectedColor: t.primary,
                    backgroundColor: t.surface,
                    onSelected: (sel) {
                      setState(() {
                        if (sel) {
                          _targets.add(role);
                        } else {
                          _targets.remove(role);
                        }
                      });
                    },
                  ))
              .toList(),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 50,
          child: ElevatedButton(
            onPressed: _sending ? null : _send,
            style: ElevatedButton.styleFrom(
              backgroundColor: t.primary,
              foregroundColor: t.textOnPrimary,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: _sending
                ? SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: t.textOnPrimary))
                : const Text('Publish Announcement',
                    style:
                        TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
          ),
        ),
      ],
    );
  }

  Widget _reportsTab(ThemeTokens t) {
    final async = ref.watch(feedAdminReportsProvider);
    return RefreshIndicator(
      color: t.primary,
      onRefresh: () async => ref.invalidate(feedAdminReportsProvider),
      child: async.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.primary)),
        error: (e, _) =>
            Center(child: Text('$e', style: TextStyle(color: t.danger))),
        data: (reports) {
          if (reports.isEmpty) return _empty(t, 'No reported posts');
          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            itemCount: reports.length,
            itemBuilder: (_, i) => _reportCard(t, reports[i]),
          );
        },
      ),
    );
  }

  Widget _reportCard(ThemeTokens t, ReportedPostModel r) {
    final color = r.status == 'PENDING'
        ? t.danger
        : r.status == 'DISMISSED'
            ? t.textMuted
            : t.success;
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(r.status,
                    style: TextStyle(
                        color: color,
                        fontSize: 9,
                        fontWeight: FontWeight.w800)),
              ),
              const Spacer(),
              Text(DateFormat.MMMd().add_Hm().format(r.createdAt),
                  style: TextStyle(fontSize: 10.5, color: t.textMuted)),
            ],
          ),
          const SizedBox(height: 8),
          Text('Reason: ${r.reason}',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: t.textPrimary)),
          if (r.details != null && r.details!.isNotEmpty)
            Text(r.details!,
                style: TextStyle(fontSize: 11.5, color: t.textMuted)),
          const Divider(height: 16),
          Text('Post: ${r.postTitle ?? r.postContent}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: t.textPrimary)),
          const SizedBox(height: 2),
          Text('by ${r.postAuthorName} Â· reported by ${r.reporterName}',
              style: TextStyle(fontSize: 10.5, color: t.textMuted)),
          if (r.status == 'PENDING') ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _resolve(r.id, 'DISMISS', t),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.textMuted,
                      side: BorderSide(color: t.border),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child:
                        const Text('Dismiss', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _resolve(r.id, 'REMOVE', t),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.danger,
                      side: BorderSide(color: t.danger),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: const Text('Remove Post',
                        style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _resolve(String id, String action, ThemeTokens t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(
          action == 'REMOVE' ? 'Remove this post?' : 'Dismiss report?',
          style: TextStyle(color: t.textPrimary),
        ),
        content: Text(
          action == 'REMOVE'
              ? 'The post will be permanently deleted.'
              : 'The report will be marked dismissed. Post stays visible.',
          style: TextStyle(color: t.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: t.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              action == 'REMOVE' ? 'Remove' : 'Dismiss',
              style:
                  TextStyle(color: action == 'REMOVE' ? t.danger : t.primary),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(feedAdminRepositoryProvider)
          .resolveReport(id, action: action);
      ref.invalidate(feedAdminReportsProvider);
      ref.invalidate(feedAdminDashboardProvider);
      ref.invalidate(feedAdminPostsProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Widget _commentsTab(ThemeTokens t) {
    final async = ref.watch(feedAdminCommentsProvider);
    return RefreshIndicator(
      color: t.primary,
      onRefresh: () async => ref.invalidate(feedAdminCommentsProvider),
      child: async.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.primary)),
        error: (e, _) =>
            Center(child: Text('$e', style: TextStyle(color: t.danger))),
        data: (comments) {
          if (comments.isEmpty) return _empty(t, 'No comments yet');
          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            itemCount: comments.length,
            itemBuilder: (_, i) {
              final c = comments[i];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: t.border, width: 1.2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${c.authorName} (${c.authorRole})',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: t.textPrimary),
                          ),
                        ),
                        Text(
                          DateFormat.MMMd().add_Hm().format(c.createdAt),
                          style: TextStyle(fontSize: 10, color: t.textMuted),
                        ),
                        IconButton(
                          icon: Icon(Icons.delete_outline,
                              size: 16, color: t.danger),
                          onPressed: () => _deleteComment(c.id),
                        ),
                      ],
                    ),
                    Text(c.content,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: t.textPrimary)),
                    const SizedBox(height: 4),
                    Text('on: ${c.postExcerpt}',
                        style: TextStyle(
                            fontSize: 10.5,
                            color: t.textMuted,
                            fontStyle: FontStyle.italic)),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _deleteComment(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete comment?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(feedAdminRepositoryProvider).deleteComment(id);
      ref.invalidate(feedAdminCommentsProvider);
      ref.invalidate(feedAdminDashboardProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Widget _empty(ThemeTokens t, String text) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 80),
          Icon(Icons.inbox, size: 56, color: t.textMuted),
          const SizedBox(height: 12),
          Center(
            child: Text(text,
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: t.textPrimary)),
          ),
        ],
      );

  InputDecoration _inputDecoration(ThemeTokens t, String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: t.textMuted),
      filled: true,
      fillColor: t.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.border, width: 1.2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.border, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.primary, width: 1.8),
      ),
    );
  }
}
