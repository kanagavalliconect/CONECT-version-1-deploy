import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/settings_provider.dart';
import '../../../data/models/settings_models.dart';
import '../../../data/models/settings_models.dart';
import '../../../../../core/network/dio_client.dart';

class UserManagementPage extends ConsumerStatefulWidget {
  const UserManagementPage({super.key});

  @override
  ConsumerState<UserManagementPage> createState() => _UserManagementPageState();
}

class _UserManagementPageState extends ConsumerState<UserManagementPage> {
  final _searchCtrl = TextEditingController();
  String? _role;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _apply() {
    ref.read(adminUsersFilterProvider.notifier).state = AdminUsersFilter(
      search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
      role: _role,
    );
  }

  Future<void> _resetPassword(AdminUserModel u, ThemeTokens t) async {
    final ctrl = TextEditingController();
    final newPassword = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(
          'Reset Password for ${u.name}',
          style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The user will be logged out immediately from all devices.',
              style: TextStyle(fontSize: 12, color: t.textMuted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              obscureText: true,
              style: TextStyle(color: t.textPrimary),
              decoration: InputDecoration(
                labelText: 'New Password',
                hintText: 'Minimum 6 characters',
                prefixIcon: Icon(Icons.lock_outline, color: t.textMuted),
                filled: true,
                fillColor: t.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: t.textMuted)),
          ),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().length < 6) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Password must be at least 6 characters')),
                );
                return;
              }
              Navigator.pop(ctx, ctrl.text.trim());
            },
            style: FilledButton.styleFrom(backgroundColor: t.primary),
            child: const Text('Update Password'),
          ),
        ],
      ),
    );

    if (newPassword == null || newPassword.isEmpty) return;

    try {
      await DioClient.instance.client.post(
        '/users/${u.id}/reset-password',
        data: {'newPassword': newPassword},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Password updated for ${u.name}'),
            backgroundColor: t.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e'), backgroundColor: t.danger),
        );
      }
    }
  }

  Future<void> _changeRole(AdminUserModel u, ThemeTokens t) async {
    const roles = ['STUDENT', 'TEACHER', 'PARENT', 'ADMIN'];
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title: Text('Change role for ${u.name}',
            style: TextStyle(color: t.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: roles.map((r) {
            return ListTile(
              leading: Icon(Icons.person, color: t.primary),
              title: Text(r, style: TextStyle(color: t.textPrimary)),
              trailing:
                  u.role == r ? Icon(Icons.check, color: t.success) : null,
              onTap: () => Navigator.pop(ctx, r),
            );
          }).toList(),
        ),
      ),
    );
    if (picked == null || picked == u.role) return;
    try {
      await ref.read(settingsRepositoryProvider).updateUserRole(u.id, picked);
      ref.invalidate(adminUsersProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${u.name} -> $picked')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _toggleActive(AdminUserModel u, ThemeTokens t) async {
    final action = u.active ? 'Deactivate' : 'Activate';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title:
            Text('$action ${u.name}?', style: TextStyle(color: t.textPrimary)),
        content: Text(
          u.active
              ? 'The user will not be able to log in until reactivated.'
              : 'The user will be able to log in again.',
          style: TextStyle(color: t.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: t.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action,
                style: TextStyle(color: u.active ? t.danger : t.success)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final repo = ref.read(settingsRepositoryProvider);
      if (u.active) {
        await repo.deactivateUser(u.id);
      } else {
        await repo.activateUser(u.id);
      }
      ref.invalidate(adminUsersProvider);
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
    final async = ref.watch(adminUsersProvider);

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
                    hintText: 'Search by name or email',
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
                  value: _role,
                  dropdownColor: t.surface,
                  style: TextStyle(color: t.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'Role',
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
                    DropdownMenuItem(value: null, child: Text('All roles')),
                    DropdownMenuItem(value: 'STUDENT', child: Text('Students')),
                    DropdownMenuItem(value: 'TEACHER', child: Text('Teachers')),
                    DropdownMenuItem(value: 'PARENT', child: Text('Parents')),
                    DropdownMenuItem(value: 'ADMIN', child: Text('Admins')),
                  ],
                  onChanged: (v) {
                    setState(() => _role = v);
                    _apply();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: t.primary,
              onRefresh: () async => ref.invalidate(adminUsersProvider),
              child: async.when(
                loading: () =>
                    Center(child: CircularProgressIndicator(color: t.primary)),
                error: (e, _) => Center(
                    child: Text('$e', style: TextStyle(color: t.danger))),
                data: (users) {
                  if (users.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 80),
                        Icon(Icons.people_outline,
                            size: 56, color: t.textMuted),
                        const SizedBox(height: 12),
                        Center(
                          child: Text('No users found',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: t.textPrimary)),
                        ),
                      ],
                    );
                  }
                  return ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(12),
                    itemCount: users.length,
                    itemBuilder: (_, i) => _userCard(t, users[i]),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _userCard(ThemeTokens t, AdminUserModel u) {
    final roleColor = switch (u.role) {
      'ADMIN' || 'SUPER_ADMIN' => t.danger,
      'TEACHER' => t.accent,
      'PARENT' => t.purple,
      _ => t.success,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border, width: 1.2),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: roleColor.withOpacity(0.12),
            backgroundImage: u.avatarUrl != null && u.avatarUrl!.isNotEmpty
                ? NetworkImage(u.avatarUrl!)
                : null,
            child: (u.avatarUrl == null || u.avatarUrl!.isEmpty)
                ? Text(
                    u.name.isNotEmpty ? u.name[0].toUpperCase() : '?',
                    style: TextStyle(
                        color: roleColor,
                        fontWeight: FontWeight.w900,
                        fontSize: 14),
                  )
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(u.name,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: t.textPrimary)),
                Text(u.email,
                    style: TextStyle(fontSize: 11, color: t.textMuted)),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: roleColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(u.role,
                          style: TextStyle(
                              color: roleColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w800)),
                    ),
                    if (!u.active) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: t.danger.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text('INACTIVE',
                            style: TextStyle(
                                color: t.danger,
                                fontSize: 9,
                                fontWeight: FontWeight.w800)),
                      ),
                    ],
                    const Spacer(),
                    Text(
                      DateFormat.yMMMd().format(u.createdAt),
                      style: TextStyle(fontSize: 9.5, color: t.textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, size: 18, color: t.textMuted),
            color: t.surface,
            onSelected: (v) {
              if (v == 'role') _changeRole(u, t);
              if (v == 'toggle') _toggleActive(u, t);
              if (v == 'password') _resetPassword(u, t); // ✅ NEW
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'role',
                child: Text('Change role',
                    style: TextStyle(color: t.textPrimary, fontSize: 12.5)),
              ),
              PopupMenuItem(
                value: 'password',
                child: Text('Reset password',
                    style: TextStyle(color: t.textPrimary, fontSize: 12.5)),
              ),
              PopupMenuItem(
                value: 'toggle',
                child: Text(
                  u.active ? 'Deactivate' : 'Activate',
                  style: TextStyle(
                      color: u.active ? t.danger : t.success, fontSize: 12.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
