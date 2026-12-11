import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import 'college_admin_sidebar.dart';

class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    // Real college id from the logged-in user (falls back to empty string).
    final selectedCollegeId = user?.collegeId ?? '';
    final isSuperAdmin = user?.role == 'SUPER_ADMIN';
    final isRegularAdmin = user?.role == 'ADMIN';
    final isCollegeAdmin = user?.role == 'COLLEGE_ADMIN';
    final isPublic = user?.role == 'PUBLIC';

    // ✅ ONE shared College Admin sidebar for every module page.
    // Keeps the same profile, college context and navigation everywhere.
    if (isCollegeAdmin) {
      return Drawer(
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(topRight: Radius.circular(24)),
        ),
        child: Builder(
          builder: (drawerCtx) => CollegeAdminSidebar(
            expanded: true,
            inDrawer: true,
            onNavigate: () => Navigator.maybePop(drawerCtx),
          ),
        ),
      );
    }

    // ✅ Module-based access (Super Admin bypasses)
    final modules = user?.modules ?? [];
    bool hasModule(String key) {
      if (isSuperAdmin) return true;
      return modules.contains(key) || modules.contains('*');
    }

    return Drawer(
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(topRight: Radius.circular(24)),
      ),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // ─── HEADER ───
          _buildHeader(user),

          const SizedBox(height: 8),

          // ─── MAIN SECTION (hidden for Super Admin) ───
          if (!isSuperAdmin) ...[
            _sectionLabel('MAIN'),
            if (hasModule('careers'))
              _buildItem(Icons.work_rounded, 'Careers', () {
                Navigator.pop(context);
                context.go('/careers');
              }),
            if (hasModule('events'))
              _buildItem(Icons.event_rounded, 'Events', () {
                Navigator.pop(context);
                context.go('/events');
              }),
            if (hasModule('games'))
              _buildItem(Icons.sports_esports_rounded, 'Games', () {
                Navigator.pop(context);
                context.go('/games');
              }),

            // ─── CAMPUS (non-public only) ───
            if (!isPublic) ...[
              const SizedBox(height: 8),
              _sectionLabel('CAMPUS'),

              if (hasModule('campus'))
                _buildItem(Icons.school_rounded, 'My Campus', () {
                  Navigator.pop(context);
                  context.go('/campus');
                }),
              if (hasModule('chat'))
                _buildItem(Icons.chat_bubble_rounded, 'Messages', () {
                  Navigator.pop(context);
                  context.push('/chat');
                }),
            ],
          ],

          // ─── SUPER ADMIN SECTION ───
          if (isSuperAdmin) ...[
            const SizedBox(height: 8),
            _sectionLabel('SUPER ADMIN'),

            _buildItem(Icons.dashboard_rounded, 'Dashboard', () {
              Navigator.pop(context);
              context.push('/admin/dashboard');
            }),

            // ── College Management (expandable) ──
            _buildExpandable(
              icon: Icons.account_balance_rounded,
              label: 'College Management',
              children: [
                _buildSubItem('All Colleges', () {
                  Navigator.pop(context);
                  context.push('/admin/colleges');
                }),
                _buildSubItem('Add College', () {
                  Navigator.pop(context);
                  context.push('/admin/colleges/create');
                }),
                _buildSubItem('College Administrators', () {
                  Navigator.pop(context);
                  context.push('/admin/colleges/admins');
                }),
                _buildSubItem('College Modules', () {
                  Navigator.pop(context);
                  context.push('/admin/colleges/modules');
                }),
              ],
              context: context,
            ),

            // ── Platform Management ──
            _buildItem(Icons.extension_rounded, 'Module Management', () {
              Navigator.pop(context);
              context.push('/admin/modules');
            }),
            _buildItem(Icons.card_membership_rounded, 'Subscription & Plans', () {
              Navigator.pop(context);
              context.push('/admin/subscriptions');
            }),
            _buildItem(Icons.payments_rounded, 'Payments', () {
              Navigator.pop(context);
              context.push('/admin/payments');
            }),
            _buildItem(Icons.insights_rounded, 'Reports', () {
              Navigator.pop(context);
              context.push('/admin/reports');
            }),
            _buildItem(Icons.settings_rounded, 'System Settings', () {
              Navigator.pop(context);
              context.push('/admin/settings');
            }),

            // ── College Academic Management ──
            _buildExpandable(
              icon: Icons.school_rounded,
              label: 'College Academic',
              children: [
                _buildSubItem('Academic Dashboard', () {
                  Navigator.pop(context);
                  context.push('/college/${selectedCollegeId}/academic');
                }),
                _buildSubItem('Departments', () {
                  Navigator.pop(context);
                  context.push('/college/${selectedCollegeId}/academic/departments');
                }),
                _buildSubItem('Courses', () {
                  Navigator.pop(context);
                  context.push('/college/${selectedCollegeId}/academic/courses');
                }),
                _buildSubItem('Academic Years', () {
                  Navigator.pop(context);
                  context.push('/college/${selectedCollegeId}/academic/years');
                }),
                _buildSubItem('Course Offerings', () {
                  Navigator.pop(context);
                  context.push('/college/${selectedCollegeId}/academic/offerings');
                }),
                _buildSubItem('Semesters', () {
                  Navigator.pop(context);
                  context.push('/college/${selectedCollegeId}/academic/semesters');
                }),
                _buildSubItem('Subjects', () {
                  Navigator.pop(context);
                  context.push('/college/${selectedCollegeId}/academic/subjects');
                }),
                _buildSubItem('Rollover Year', () {
                  Navigator.pop(context);
                  context.push('/college/${selectedCollegeId}/academic/rollover');
                }),
              ],
              context: context,
            ),
          ],

          // ─── REGULAR ADMIN SECTION ───
          if (isRegularAdmin) ...[
            const SizedBox(height: 8),
            _sectionLabel('ADMINISTRATION'),
            _buildItem(
              Icons.admin_panel_settings_rounded,
              'Admin Panel',
              () {
                Navigator.pop(context);
                context.push('/admin');
              },
            ),
          ],

          // ─── SIGN OUT ───
          const SizedBox(height: 16),
          const Divider(height: 1, indent: 24, endIndent: 24),
          const SizedBox(height: 8),
          _buildItem(
            Icons.logout_rounded,
            'Sign Out',
            () async {
              HapticFeedback.mediumImpact();
              Navigator.pop(context);
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
            color: AppColors.danger,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildHeader(dynamic user) {
    return SizedBox(
      width: double.infinity,
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
        decoration: const BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.only(
            topRight: Radius.circular(24),
            bottomRight: Radius.circular(24),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: Colors.white.withOpacity(0.2),
              child: Text(
                user?.displayName.isNotEmpty == true
                    ? user!.displayName[0].toUpperCase()
                    : 'U',
                style: const TextStyle(
                  fontSize: 24,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              user?.displayName ?? 'Guest',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              user?.email ?? '',
              style: TextStyle(
                color: Colors.white.withOpacity(0.7),
                fontSize: 12,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                user?.role ?? 'STUDENT',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: AppColors.textMuted,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildItem(
    IconData icon,
    String label,
    VoidCallback onTap, {
    Color? color,
  }) {
    return ListTile(
      leading: Icon(
        icon,
        color: color ?? AppColors.textPrimary,
        size: 22,
      ),
      title: Text(
        label,
        style: TextStyle(
          color: color ?? AppColors.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 0,
      ),
      dense: true,
      visualDensity: VisualDensity.compact,
    );
  }

  // ─── EXPANDABLE (proper class method — not inside build()) ───
  Widget _buildExpandable({
    required IconData icon,
    required String label,
    required List<Widget> children,
    required BuildContext context,
  }) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        leading: Icon(icon, color: AppColors.textPrimary, size: 22),
        title: Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            color: AppColors.textPrimary,
          ),
        ),
        iconColor: AppColors.primary,
        collapsedIconColor: AppColors.textMuted,
        tilePadding: const EdgeInsets.symmetric(horizontal: 24),
        childrenPadding: const EdgeInsets.only(left: 24),
        children: children,
      ),
    );
  }

  // ─── SUB ITEM (proper class method) ───
  Widget _buildSubItem(String label, VoidCallback onTap) {
    return ListTile(
      title: Text(
        label,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 13,
          color: AppColors.textPrimary,
        ),
      ),
      onTap: onTap,
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
    );
  }
}
