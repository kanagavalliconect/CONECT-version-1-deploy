import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

class AdminShellPage extends ConsumerWidget {
  final Widget child;
  const AdminShellPage({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final location = GoRouterState.of(context).uri.path;

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        backgroundColor: t.primary,
        foregroundColor: t.textOnPrimary,
        elevation: 0,
        title: Text(
          'Admin Panel',
          style: TextStyle(fontWeight: FontWeight.w800, color: t.textOnPrimary),
        ),
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: Icon(Icons.menu, color: t.textOnPrimary),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
      ),
      drawer: _AdminDrawer(t: t, currentPath: location),
      body: child,
    );
  }
}

class _AdminDrawer extends ConsumerWidget {
  final ThemeTokens t;
  final String currentPath;
  const _AdminDrawer({required this.t, required this.currentPath});

  static const _items = <_DrawerItem>[
    _DrawerItem('Dashboard', Icons.dashboard_outlined, '/admin/home'),
    _DrawerItem('Students', Icons.school_outlined, '/admin/students'),
    _DrawerItem('Teachers', Icons.person_outline, '/admin/teachers'),
    _DrawerItem('Attendance', Icons.fact_check_outlined, '/admin/attendance'),
    _DrawerItem('Examinations', Icons.assignment_outlined, '/admin/exams'),
    _DrawerItem('Fees', Icons.receipt_long_outlined, '/admin/fees'),
    _DrawerItem(
        'Teacher Performance', Icons.trending_up, '/admin/teacher-performance'),
    _DrawerItem('Campus Feed', Icons.dynamic_feed_outlined, '/admin/feed'),
    _DrawerItem('Settings', Icons.settings_outlined, '/admin/account'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    return Drawer(
      backgroundColor: Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: t.primary,
                    child: Text(
                      user?.displayName.isNotEmpty == true
                          ? user!.displayName[0].toUpperCase()
                          : 'A',
                      style: TextStyle(
                          color: t.textOnPrimary, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user?.displayName ?? 'Admin',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: t.textPrimary)),
                        Text(user?.schoolName ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: t.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(color: t.border),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: _items.map((item) {
                  final isActive = currentPath == item.path ||
                      (item.path != '/admin/home' &&
                          currentPath.startsWith(item.path));
                  return ListTile(
                    leading: Icon(item.icon,
                        color: isActive ? t.primary : t.textMuted),
                    title: Text(item.label,
                        style: TextStyle(
                          color: isActive ? t.primary : t.textPrimary,
                          fontWeight:
                              isActive ? FontWeight.w800 : FontWeight.w600,
                        )),
                    selected: isActive,
                    selectedTileColor: t.primary.withOpacity(0.08),
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push(item.path);
                    },
                  );
                }).toList(),
              ),
            ),
            Divider(color: t.border),
            ListTile(
              leading: Icon(Icons.logout, color: t.danger),
              title: Text('Logout',
                  style:
                      TextStyle(color: t.danger, fontWeight: FontWeight.w700)),
              onTap: () async {
                await ref.read(authProvider.notifier).logout();
                if (context.mounted) context.go('/login');
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem {
  final String label;
  final IconData icon;
  final String path;
  const _DrawerItem(this.label, this.icon, this.path);
}
