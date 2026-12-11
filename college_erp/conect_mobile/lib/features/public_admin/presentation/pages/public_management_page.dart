import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/public_admin_repository.dart';

/// Super Admin → Public Management.
/// Full control over PUBLIC (non-college) users and the posts they publish.
class PublicManagementPage extends StatefulWidget {
  const PublicManagementPage({super.key});

  @override
  State<PublicManagementPage> createState() => _PublicManagementPageState();
}

class _PublicManagementPageState extends State<PublicManagementPage> {
  final _repo = publicAdminRepositoryProvider;

  late Future<Map<String, dynamic>> _usersFuture;
  late Future<Map<String, dynamic>> _postsFuture;

  @override
  void initState() {
    super.initState();
    _usersFuture = _repo.users();
    _postsFuture = _repo.posts();
  }

  void _reloadUsers() {
    setState(() {
      _usersFuture = _repo.users();
    });
  }

  void _reloadPosts() {
    setState(() {
      _postsFuture = _repo.posts();
    });
  }

  Future<void> _toggleStatus(Map<String, dynamic> u) async {
    final next = !(u['isActive'] == true);
    HapticFeedback.selectionClick();
    try {
      await _repo.setStatus(u['id'].toString(), next);
      _reloadUsers();
      _toast(next ? 'User activated' : 'User deactivated',
          AppColors.success);
    } catch (e) {
      _toast('$e', AppColors.danger);
    }
  }

  Future<void> _warn(Map<String, dynamic> u) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send warning'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Message',
            hintText: 'Explain the policy the user violated…',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final msg = ctrl.text.trim();
    if (msg.isEmpty) {
      _toast('Message is required', AppColors.danger);
      return;
    }
    try {
      await _repo.warn(u['id'].toString(), msg);
      _toast('Warning sent', AppColors.success);
    } catch (e) {
      _toast('$e', AppColors.danger);
    }
  }

  Future<void> _deleteUser(Map<String, dynamic> u) async {
    final ok = await _confirm(
      'Delete user',
      'Permanently delete "${u['name']}" and hide all their posts? This cannot be undone.',
    );
    if (ok != true) return;
    try {
      await _repo.deleteUser(u['id'].toString());
      _reloadUsers();
      _toast('User deleted', AppColors.success);
    } catch (e) {
      _toast('$e', AppColors.danger);
    }
  }

  Future<void> _deletePost(Map<String, dynamic> p) async {
    final ok = await _confirm(
      'Delete post',
      'Remove "${p['title']}" from the public feed?',
    );
    if (ok != true) return;
    try {
      await _repo.deletePost(p['id'].toString());
      _reloadPosts();
      _toast('Post removed', AppColors.success);
    } catch (e) {
      _toast('$e', AppColors.danger);
    }
  }

  Future<bool?> _confirm(String title, String body) => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(title,
                  style: const TextStyle(color: AppColors.danger)),
            ),
          ],
        ),
      );

  void _toast(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ));
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.surfaceAlt,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnPrimary,
          elevation: 0,
          title: const Text('Public Management',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          bottom: const TabBar(
            indicatorColor: AppColors.textOnPrimary,
            labelColor: AppColors.textOnPrimary,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(text: 'Users', icon: Icon(Icons.people_outline_rounded)),
              Tab(text: 'Posts', icon: Icon(Icons.article_outlined)),
            ],
          ),
        ),
        body: TabBarView(
          children: [_usersTab(), _postsTab()],
        ),
      ),
    );
  }

  Widget _usersTab() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _usersFuture,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: AppColors.primary));
        }
        if (snap.hasError) return _error(snap.error!, _reloadUsers);
        final data = snap.data ?? const {};
        final users = (data['users'] as List?) ?? const [];
        if (users.isEmpty) return _empty('No public users yet');

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async => _reloadUsers(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              _summaryBar(data),
              const SizedBox(height: 12),
              ...users.map((e) => _userCard((e as Map).cast<String, dynamic>())),
            ],
          ),
        );
      },
    );
  }

  Widget _summaryBar(Map<String, dynamic> data) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _stat('Total', data['total'] ?? 0, AppColors.primary),
          _stat('Active', data['active'] ?? 0, AppColors.success),
          _stat('Inactive', data['inactive'] ?? 0, AppColors.danger),
        ],
      ),
    );
  }

  Widget _stat(String label, dynamic value, Color color) {
    return Column(
      children: [
        Text('$value',
            style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: color)),
        const SizedBox(height: 2),
        Text(label,
            style: const TextStyle(
                fontSize: 12, color: AppColors.textMuted)),
      ],
    );
  }

  Widget _userCard(Map<String, dynamic> u) {
    final active = u['isActive'] == true;
    final joined = u['createdAt'] != null
        ? DateFormat('dd MMM yyyy').format(
            DateTime.tryParse(u['createdAt'].toString()) ?? DateTime.now())
        : '';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.primary.withOpacity(0.12),
                child: Text(
                  (u['name']?.toString().isNotEmpty == true)
                      ? u['name'][0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 16),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(u['name']?.toString() ?? 'Unknown',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary)),
                    Text(u['email']?.toString() ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textMuted)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (active ? AppColors.success : AppColors.danger)
                      .withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(active ? 'Active' : 'Inactive',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: active ? AppColors.success : AppColors.danger)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _meta(Icons.article_outlined, '${u['postCount'] ?? 0} posts'),
              const SizedBox(width: 14),
              _meta(Icons.calendar_today_outlined, 'Joined $joined'),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _action(
                active ? Icons.block_rounded : Icons.check_circle_rounded,
                active ? 'Deactivate' : 'Activate',
                active ? AppColors.danger : AppColors.success,
                () => _toggleStatus(u),
              ),
              _action(Icons.warning_amber_rounded, 'Warn',
                  AppColors.warning, () => _warn(u)),
              _action(Icons.delete_outline_rounded, 'Delete',
                  AppColors.danger, () => _deleteUser(u)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _meta(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.textMuted),
        const SizedBox(width: 4),
        Text(text,
            style: const TextStyle(
                fontSize: 12, color: AppColors.textMuted)),
      ],
    );
  }

  Widget _action(IconData icon, String label, Color color, VoidCallback onTap) {
    return Material(
      color: color.withOpacity(0.10),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: color)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _postsTab() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _postsFuture,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: AppColors.primary));
        }
        if (snap.hasError) return _error(snap.error!, _reloadPosts);
        final data = snap.data ?? const {};
        final posts = (data['posts'] as List?) ?? const [];
        if (posts.isEmpty) return _empty('No public posts yet');

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async => _reloadPosts(),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            itemCount: posts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) =>
                _postCard((posts[i] as Map).cast<String, dynamic>()),
          ),
        );
      },
    );
  }

  Widget _postCard(Map<String, dynamic> p) {
    final created = p['createdAt'] != null
        ? DateFormat('dd MMM yyyy · hh:mm a').format(
            DateTime.tryParse(p['createdAt'].toString()) ?? DateTime.now())
        : '';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(p['title']?.toString() ?? '(untitled)',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
              ),
              TextButton.icon(
                onPressed: () => _deletePost(p),
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 16, color: AppColors.danger),
                label: const Text('Delete',
                    style: TextStyle(
                        color: AppColors.danger,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          if (p['content'] != null &&
              p['content'].toString().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(p['content'].toString(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                    height: 1.35)),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              _meta(Icons.person_outline_rounded,
                  p['authorName']?.toString() ?? 'Unknown'),
              const SizedBox(width: 14),
              _meta(Icons.schedule_rounded, created),
            ],
          ),
        ],
      ),
    );
  }

  Widget _empty(String msg) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.public_rounded,
                    size: 46, color: AppColors.primary),
              ),
              const SizedBox(height: 16),
              Text(msg,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );

  Widget _error(Object e, VoidCallback retry) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  color: AppColors.danger, size: 42),
              const SizedBox(height: 12),
              Text('$e', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: retry, child: const Text('Retry')),
            ],
          ),
        ),
      );
}