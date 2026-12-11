import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme_tokens.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/institution/providers/school_admin_provider.dart';
import 'dart:convert';

class AdminDrawer extends ConsumerWidget {
  const AdminDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final t = ref.watch(themeTokensProvider);
    final location = GoRouterState.of(context).uri.path;

    return Drawer(
      backgroundColor: t.surface,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(topRight: Radius.circular(24)),
      ),
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const BouncingScrollPhysics(),
        children: [
          _buildHeader(ref, user, t),

          const SizedBox(height: 8),

          // â”€â”€â”€ Dashboard â”€â”€â”€
          _sectionLabel(t, 'DASHBOARD'),
          _buildItem(
            context,
            t,
            Icons.space_dashboard_rounded,
            'Overview',
            '/admin/home',
            location,
          ),

          const SizedBox(height: 8),

          // â”€â”€â”€ Academics â”€â”€â”€
          _sectionLabel(t, 'ACADEMICS'),
          _buildItem(context, t, Icons.groups_rounded, 'Students',
              '/admin/students', location),
          _buildItem(context, t, Icons.person_rounded, 'Teachers',
              '/admin/teachers', location),
          _buildItem(context, t, Icons.fact_check_rounded, 'Attendance',
              '/admin/attendance', location),
          _buildItem(context, t, Icons.co_present_rounded, 'Teacher Attendance',
              '/admin/attendance/teachers', location),
          _buildItem(context, t, Icons.switch_account_rounded,
              'Substitute Teachers', '/admin/attendance/substitutes', location),
          _buildItem(context, t, Icons.assignment_rounded, 'Examinations',
              '/admin/exams', location),

          const SizedBox(height: 8),

          // â”€â”€â”€ Finance â”€â”€â”€
          _sectionLabel(t, 'FINANCE'),
          _buildItem(context, t, Icons.receipt_long_rounded, 'Fees Management',
              '/admin/fees', location),

          const SizedBox(height: 8),

          // â”€â”€â”€ Management â”€â”€â”€
          _sectionLabel(t, 'MANAGEMENT'),
          _buildItem(context, t, Icons.trending_up_rounded,
              'Teacher Performance', '/admin/teacher-performance', location),
          _buildItem(context, t, Icons.dynamic_feed_rounded, 'Campus Feed',
              '/admin/feed', location),
          _buildItem(context, t, Icons.analytics_rounded, 'Reports & Analytics',
              '/admin/analytics', location),
          _buildItem(context, t, Icons.tune_rounded, 'Settings',
              '/admin/account', location),

          const SizedBox(height: 8),

          // â”€â”€â”€ Quick Actions â”€â”€â”€
          _sectionLabel(t, 'QUICK ACTIONS'),
          _buildItem(context, t, Icons.work_rounded, 'Post a Job',
              '/admin/jobs/create', location,
              isQuickAction: true),
          _buildItem(context, t, Icons.event_rounded, 'Create Event',
              '/admin/events/create', location,
              isQuickAction: true),
          _buildItem(context, t, Icons.edit_square, 'Create Post',
              '/admin/feed/create', location,
              isQuickAction: true),

          const SizedBox(height: 20),
          Divider(height: 1, indent: 24, endIndent: 24, color: t.border),
          const SizedBox(height: 8),

          // â”€â”€â”€ Sign out â”€â”€â”€
          _buildItem(
            context,
            t,
            Icons.logout_rounded,
            'Sign Out',
            '/login',
            location,
            isAction: true,
            onTap: () async {
              HapticFeedback.mediumImpact();
              Navigator.pop(context);
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
            color: t.danger,
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  // â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  // HEADER
  // â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  Widget _buildHeader(WidgetRef ref, dynamic user, ThemeTokens t) {
    final info =
        ref.watch(schoolAdminProvider(user?.schoolId ?? '')).valueOrNull;
    final adminName = user?.displayName ?? 'Admin';
    final adminEmail = user?.email ?? '';
    final role = user?.role ?? 'ADMIN';
    final schoolName = info?.schoolName ?? user?.schoolName ?? 'Your School';
    final isAdmin = role == 'ADMIN';
    final avatarUrl = isAdmin ? user?.schoolLogoUrl : info?.adminAvatarUrl;
    final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      decoration: BoxDecoration(
        gradient: t.primaryGradient,
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: t.primary.withOpacity(0.25),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar with subtle ring
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withOpacity(0.35),
                width: 2,
              ),
            ),
            child: CircleAvatar(
              radius: 30,
              backgroundColor: Colors.white.withOpacity(0.2),
              backgroundImage: hasAvatar
                  ? (avatarUrl.startsWith('data:image')
                      ? MemoryImage(
                          base64Decode(avatarUrl.split(',').last),
                        )
                      : NetworkImage(avatarUrl)) as ImageProvider
                  : null,
              child: !hasAvatar
                  ? Text(
                      adminName.isNotEmpty ? adminName[0].toUpperCase() : 'A',
                      style: const TextStyle(
                        fontSize: 22,
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 14),

          Text(
            adminName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            adminEmail,
            style: TextStyle(
              color: Colors.white.withOpacity(0.7),
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),

          // Badges: role + school
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _headerBadge(role),
              _headerBadge(schoolName, icon: Icons.school_rounded),
            ],
          ),
        ],
      ),
    );
  }

  Widget _headerBadge(String text, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: Colors.white, size: 12),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  // â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  // SECTION LABEL
  // â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  Widget _sectionLabel(ThemeTokens t, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 6),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 10,
            decoration: BoxDecoration(
              color: t.primary.withOpacity(0.6),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: t.textMuted,
              letterSpacing: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  // â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  // MENU ITEM
  // â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  Widget _buildItem(
    BuildContext context,
    ThemeTokens t,
    IconData icon,
    String label,
    String path,
    String currentPath, {
    bool isAction = false,
    bool isQuickAction = false,
    VoidCallback? onTap,
    Color? color,
  }) {
    final isActive =
        !isAction && (currentPath == path || currentPath.startsWith('$path/'));

    final accentColor = color ?? (isActive ? t.primary : t.textPrimary);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: isActive ? t.primary.withOpacity(0.08) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          splashColor: t.primary.withOpacity(0.08),
          highlightColor: t.primary.withOpacity(0.04),
          onTap: onTap ??
              () {
                Navigator.pop(context);
                if (!isActive) context.go(path);
              },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                // Active left-accent bar
                if (isActive)
                  Container(
                    width: 3,
                    height: 20,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      color: t.primary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  )
                else
                  const SizedBox(width: 13),

                // Icon in tinted square
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color:
                        isActive ? t.primary.withOpacity(0.15) : t.surfaceAlt,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, color: accentColor, size: 18),
                ),
                const SizedBox(width: 12),

                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: accentColor,
                      fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                      fontSize: 13.5,
                      letterSpacing: -0.1,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),

                if (isActive)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: t.primary.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'â€¢',
                      style: TextStyle(
                        color: t.primary,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  )
                else if (!isQuickAction)
                  Icon(
                    Icons.chevron_right_rounded,
                    color: t.textMuted.withOpacity(0.5),
                    size: 18,
                  )
                else
                  Icon(
                    Icons.add_rounded,
                    color: t.primary.withOpacity(0.4),
                    size: 16,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
