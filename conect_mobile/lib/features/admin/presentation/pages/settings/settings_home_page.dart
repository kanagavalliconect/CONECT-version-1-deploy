import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../../../../shared/widgets/admin/admin_ui.dart';
import '../../../../auth/presentation/providers/auth_provider.dart';

class SettingsHomePage extends ConsumerWidget {
  const SettingsHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    final items = <_SettingsItem>[
      _SettingsItem(
        'Institution Profile',
        'Name, logo, contact, address',
        Icons.business,
        () => context.push('/admin/account/institution'),
      ),
      _SettingsItem(
        'Academic Year',
        'Session dates, working days',
        Icons.calendar_month,
        () => context.push('/admin/account/academic-year'),
      ),
      _SettingsItem(
        'User Management',
        'All users, roles, status',
        Icons.people,
        () => context.push('/admin/account/users'),
      ),
      _SettingsItem(
        'Audit Log',
        'All admin actions',
        Icons.history,
        () => context.push('/admin/account/audit-log'),
      ),
      _SettingsItem(
        'Notifications',
        'Push preferences',
        Icons.notifications,
        () => context.push('/admin/account/notifications'),
      ),
      _SettingsItem(
        'Roles & Permissions',
        'Reference guide',
        Icons.shield,
        () => _showRolesDialog(context, t),
      ),
    ];

    return AdminPage(
      header: AdminPageHeader(
        title: 'Settings',
        subtitle: 'Manage your institution configuration.',
        breadcrumbs: [
          AdminCrumb('Dashboard', route: '/admin/home'),
          const AdminCrumb('Settings'),
        ],
      ),
      children: [
        AdminCard(
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AdminSpacing.md),
                decoration: BoxDecoration(
                  color: t.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(AdminRadius.control),
                ),
                child: Icon(Icons.settings, color: t.primary, size: 24),
              ),
              const SizedBox(width: AdminSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Administration', style: AdminText.bodyStrong(t)),
                    Text('Manage your institution settings',
                        style: AdminText.caption(t)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AdminSpacing.lg),
        ...items.map((i) => _tile(t, i)),
        const SizedBox(height: AdminSpacing.lg),
        Container(
          padding: const EdgeInsets.all(AdminSpacing.lg),
          decoration: BoxDecoration(
            color: t.danger.withOpacity(0.08),
            borderRadius: BorderRadius.circular(AdminRadius.card),
            border: Border.all(color: t.danger.withOpacity(0.25), width: 1.2),
          ),
          child: Row(
            children: [
              Icon(Icons.logout, color: t.danger, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Sign out of your account',
                    style: AdminText.bodyStrong(t)),
              ),
              TextButton(
                onPressed: () => _confirmLogout(context, ref, t),
                child: Text('Sign out',
                    style: TextStyle(
                        color: t.danger, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tile(ThemeTokens t, _SettingsItem item) {
    return InkWell(
      onTap: item.onTap,
      borderRadius: BorderRadius.circular(AdminRadius.card),
      child: Container(
        margin: const EdgeInsets.only(bottom: AdminSpacing.sm),
        padding: const EdgeInsets.all(AdminSpacing.lg),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(AdminRadius.card),
          border: Border.all(color: t.border, width: 1.2),
        ),
        child: Row(
          children: [
            Icon(item.icon, color: t.primary, size: 22),
            const SizedBox(width: AdminSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title, style: AdminText.bodyStrong(t)),
                  Text(item.subtitle, style: AdminText.caption(t)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: t.textMuted, size: 20),
          ],
        ),
      ),
    );
  }

  void _showRolesDialog(BuildContext context, ThemeTokens t) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AdminRadius.card),
          side: BorderSide(color: t.border),
        ),
        title: Text('Roles & Permissions', style: AdminText.sectionTitle(t)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _roleRow(t, 'ADMIN', 'Full access to admin panel'),
              _roleRow(
                  t, 'TEACHER', 'Create posts (if enabled), mark attendance'),
              _roleRow(t, 'STUDENT', 'View content, react, comment'),
              _roleRow(t, 'PARENT', 'View child data, fees, attendance'),
              _roleRow(t, 'SUPER_ADMIN',
                  'Platform management (read-only for admin)'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Close', style: TextStyle(color: t.primary)),
          ),
        ],
      ),
    );
  }

  Widget _roleRow(ThemeTokens t, String role, String desc) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(role,
              style: TextStyle(
                  fontWeight: FontWeight.w900, fontSize: 12, color: t.primary)),
          Text(desc, style: TextStyle(fontSize: 11, color: t.textMuted)),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(
      BuildContext context, WidgetRef ref, ThemeTokens t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AdminRadius.card),
          side: BorderSide(color: t.border),
        ),
        title: Text('Sign out?', style: AdminText.sectionTitle(t)),
        content: Text('You will be returned to the login screen.',
            style: AdminText.caption(t).copyWith(fontSize: 14)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: t.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Sign out', style: TextStyle(color: t.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(authProvider.notifier).logout();
    if (context.mounted) context.go('/login');
  }
}

class _SettingsItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  _SettingsItem(this.title, this.subtitle, this.icon, this.onTap);
}
