import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/campus_providers.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});
  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  // ✅ FIXED: initState no longer calls restoreSession.
  // AuthNotifier runs it automatically in its constructor (§2.6).
  // Calling it here triggered a race that left users on an infinite spinner.

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You will be returned to the login screen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Sign out',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (ok == true) {
      await DioClient.instance.clear();
      await ref.read(authProvider.notifier).logout();
      if (mounted) context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final user = auth.user;

    // ✅ FIXED: distinguish bootstrapping from logged-out.
    if (auth.isBootstrapping) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }
    if (user == null) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: Text('Please sign in')),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _TopBar(
              searchHint: 'Search campus, projects...',
              userName: user.displayName,
              onLogout: _confirmLogout,
            ),
            Expanded(child: _CampusOverview(role: user.role)),
          ],
        ),
      ),
    );
  }
}

// ============================================
// TOP BAR
// ============================================
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.searchHint,
    required this.userName,
    required this.onLogout,
  });
  final String searchHint;
  final String userName;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final initials = userName.isNotEmpty
        ? userName
            .trim()
            .split(' ')
            .map((w) => w.isNotEmpty ? w[0] : '')
            .take(2)
            .join()
            .toUpperCase()
        : 'U';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: AppColors.primary,
            child: Text(
              initials,
              style: const TextStyle(
                color: AppColors.textOnPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.border, width: 1.5),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded,
                      color: AppColors.textMuted, size: 20),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      searchHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: onLogout,
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout_rounded,
                color: AppColors.textPrimary, size: 22),
          ),
        ],
      ),
    );
  }
}

// ============================================
// CAMPUS OVERVIEW
// ============================================
class _CampusOverview extends ConsumerWidget {
  final String role;
  const _CampusOverview({required this.role});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    final feesAsync = ref.watch(feesProvider);
    final attendanceAsync = ref.watch(attendanceProvider);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        ref.invalidate(feesProvider);
        ref.invalidate(attendanceProvider);
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _banner(user),
            const SizedBox(height: 20),

            Row(
              children: [
                _statCard(
                  title: 'Fees Due',
                  value: feesAsync.when(
                    data: (data) {
                      final pending = (data['pending'] ?? 0) as num;
                      final overdue = (data['overdue'] ?? 0) as num;
                      return '₹${(pending + overdue).toInt()}';
                    },
                    loading: () => '...',
                    error: (_, __) => '—',
                  ),
                  icon: Icons.currency_rupee,
                  color: AppColors.danger,
                ),
                const SizedBox(width: 10),
                _statCard(
                  title: 'Attendance',
                  value: attendanceAsync.when(
                    data: (m) => (m['percent'] ?? '0%').toString(),
                    loading: () => '...',
                    error: (_, __) => '—',
                  ),
                  icon: Icons.check_circle_outline,
                  color: AppColors.success,
                ),
              ],
            ),
            const SizedBox(height: 24),

            const Text(
              'Campus Modules',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),

            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.15,
              children: [
                _ModuleCard(
                  icon: Icons.receipt_long_outlined,
                  title: 'Online Fees',
                  subtitle: 'Tuition & Wallet',
                  color: AppColors.success,
                  onTap: () => context.push('/fees'),
                ),
                _ModuleCard(
                  icon: Icons.fact_check_outlined,
                  title: 'Attendance',
                  subtitle: 'RFID & Alerts',
                  color: AppColors.primary,
                  onTap: () => context.push('/attendance'),
                ),
                _ModuleCard(
                  icon: Icons.menu_book_outlined,
                  title: 'Home Work',
                  subtitle: 'AI Scanner & Hints',
                  color: AppColors.purple,
                  onTap: () => context.push('/college/${user.collegeId}/homework'),
                ),
                _ModuleCard(
                  icon: Icons.directions_bus_outlined,
                  title: 'Bus Tracking',
                  subtitle: 'Live GPS & ETA',
                  color: AppColors.orange,
                  onTap: () => context.push('/bus'),
                ),
                _ModuleCard(
                  icon: Icons.assessment_outlined,
                  title: 'Report Card',
                  subtitle: 'Grades & Progress',
                  color: AppColors.warning,
                  onTap: () => context.push('/report-card'),
                ),
                _ModuleCard(
                  icon: Icons.badge_outlined,
                  title: 'Digital ID',
                  subtitle: 'Your Campus Card',
                  color: AppColors.success,
                  onTap: () => context.push('/digital-id'),
                ),
                _ModuleCard(
                  icon: Icons.chat_bubble_outline,
                  title: 'PTM Messages',
                  subtitle: 'Faculty Chat',
                  color: AppColors.purple,
                  onTap: () => context.push('/chat'),
                ),
                _ModuleCard(
                  icon: Icons.event_outlined,
                  title: 'Events',
                  subtitle: 'RSVP & Calendar',
                  color: AppColors.primary,
                  onTap: () => context.push('/events'),
                ),
                if (role == 'ADMIN' || role == 'SUPER_ADMIN')
                  _ModuleCard(
                    icon: Icons.admin_panel_settings,
                    title: 'Admin Panel',
                    subtitle: 'Manage Campus',
                    // ✅ FIXED: secondary = dark brown (unreadable on white card).
                    // Use accent (cool blue) for admin — stands out, high contrast.
                    color: AppColors.accent,
                    onTap: () => context.push('/admin'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _banner(dynamic user) {
    final schoolName = user.schoolName ?? 'Your School';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Welcome back 👋',
            style: TextStyle(
              color: AppColors.textOnPrimary.withOpacity(0.85),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            user.displayName,
            style: const TextStyle(
              color: AppColors.textOnPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _badge('📍 $schoolName'),
              _badge('🎓 ${user.role}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _badge(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: AppColors.textOnPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}

// ============================================
// MODULE CARD
// ============================================
class _ModuleCard extends StatefulWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  State<_ModuleCard> createState() => _ModuleCardState();
}

class _ModuleCardState extends State<_ModuleCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _isPressed
                  ? widget.color.withOpacity(0.5)
                  : AppColors.border,
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: widget.color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(widget.icon, color: widget.color, size: 24),
              ),
              const Spacer(),
              Text(
                widget.title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.subtitle,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}