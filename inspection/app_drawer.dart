import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/theme_tokens.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/institution/providers/school_admin_provider.dart';


class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final t = ref.watch(themeTokensProvider);
    final isSuperAdmin = user?.role == 'SUPER_ADMIN';
    final isRegularAdmin = user?.role == 'ADMIN';
    final isPublic = user?.role == 'PUBLIC';
    final isTeacher = user?.role == 'TEACHER';
    final isStudent = user?.role == 'STUDENT';
    final isParent = user?.role == 'PARENT';

    if (user == null) return const SizedBox.shrink();

    final modules = user.modules;
    bool hasModule(String key) {
      if (isSuperAdmin) return true;
      return modules.contains(key) || modules.contains('*');
    }

    return Drawer(
      backgroundColor: t.surface,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(topRight: Radius.circular(24)),
      ),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        physics: const BouncingScrollPhysics(),
        children: [
          _buildHeader(ref, user, t),
          const SizedBox(height: 8),

          // ─── MAIN (All Roles) ───
          if (!isSuperAdmin) ...[
            _sectionLabel(t, 'MAIN'),
            if (hasModule('feed'))
              _buildItem(t, Icons.dynamic_feed_rounded, 'Campus Feed', () {
                Navigator.pop(context);
                context.go('/feeds');
              }),
            if (hasModule('careers'))
              _buildItem(t, Icons.work_rounded, 'Careers', () {
                Navigator.pop(context);
                context.go('/careers');
              }),
            if (hasModule('events'))
              _buildItem(t, Icons.event_rounded, 'Events', () {
                Navigator.pop(context);
                context.go('/events');
              }),
            if (hasModule('games'))
              _buildItem(t, Icons.sports_esports_rounded, 'Games', () {
                Navigator.pop(context);
                context.go('/games');
              }),
            if (!isPublic) ...[
              const SizedBox(height: 8),
              _sectionLabel(t, 'CAMPUS'),
              if (hasModule('campus'))
                _buildItem(t, Icons.school_rounded, 'My Campus', () {
                  Navigator.pop(context);
                  context.go('/campus');
                }),
              if (hasModule('chat'))
                _buildItem(t, Icons.chat_bubble_rounded, 'Messages', () {
                  Navigator.pop(context);
                  context.push('/chat');
                }),
              if (hasModule('saved'))
                _buildItem(t, Icons.bookmark_rounded, 'Saved Posts', () {
                  Navigator.pop(context);
                  context.push('/saved');
                }),
            ],
          ],

// ─── ADMIN DASHBOARD ───
          if (isRegularAdmin) ...[
            const SizedBox(height: 8),

            _sectionLabel(t, 'ADMIN DASHBOARD'),

            _buildItem(t, Icons.space_dashboard_rounded, 'Overview', () {
              Navigator.pop(context);
              context.go('/admin/home');
            }),

            _buildItem(
              t,
              Icons.calendar_month_rounded,
              'Timetable Management',
              () {
                Navigator.pop(context);
                context.go('/admin/timetable');
              },
            ),

            _buildItem(t, Icons.analytics_rounded, 'Reports & Analytics', () {
              Navigator.pop(context);
              context.go('/admin/analytics');
            }),

            _buildItem(t, Icons.notifications_active_rounded, 'Alerts Center',
                () {
              Navigator.pop(context);
              context.go('/admin/alerts');
            }),

            const SizedBox(height: 8),
            _sectionLabel(t, 'ACADEMIC MANAGEMENT'),

            _buildItem(t, Icons.assignment_rounded, 'Homework Management', () {
              Navigator.pop(context);
              context.go('/admin/homework');
            }),

            _buildItem(t, Icons.groups_rounded, 'Students', () {
              Navigator.pop(context);
              context.go('/admin/students');
            }),

            _buildItem(t, Icons.person_rounded, 'Teachers', () {
              Navigator.pop(context);
              context.go('/admin/teachers');
            }),

            _buildItem(t, Icons.assignment_rounded, 'Examinations', () {
              Navigator.pop(context);
              context.go('/admin/exams');
            }),

            // Timetable route will be added after checking timetable_panel.dart.

            const SizedBox(height: 8),
            _sectionLabel(t, 'ATTENDANCE MANAGEMENT'),

            _buildItem(t, Icons.fact_check_rounded, 'Attendance Overview', () {
              Navigator.pop(context);
              context.go('/admin/attendance');
            }),

            _buildItem(t, Icons.today_rounded, 'Daily Attendance', () {
              Navigator.pop(context);
              context.go('/admin/attendance/daily');
            }),

            _buildItem(t, Icons.calendar_month_rounded, 'Monthly Attendance',
                () {
              Navigator.pop(context);
              context.go('/admin/attendance/monthly');
            }),

            _buildItem(t, Icons.edit_calendar_rounded, 'Attendance Corrections',
                () {
              Navigator.pop(context);
              context.go('/admin/attendance/corrections');
            }),

            const SizedBox(height: 8),
            _sectionLabel(t, 'FINANCE MANAGEMENT'),

            _buildItem(t, Icons.receipt_long_rounded, 'Fees Overview', () {
              Navigator.pop(context);
              context.go('/admin/fees');
            }),

            _buildItem(t, Icons.payments_rounded, 'Fee Collection', () {
              Navigator.pop(context);
              context.go('/admin/fees/list');
            }),

            _buildItem(t, Icons.bar_chart_rounded, 'Fee Analytics', () {
              Navigator.pop(context);
              context.go('/admin/fees/analytics');
            }),

            const SizedBox(height: 8),
            _sectionLabel(t, 'STAFF MANAGEMENT'),

            _buildItem(t, Icons.trending_up_rounded, 'Teacher Performance', () {
              Navigator.pop(context);
              context.go('/admin/teacher-performance');
            }),

            const SizedBox(height: 8),
            _sectionLabel(t, 'CAMPUS MANAGEMENT'),

            _buildItem(t, Icons.dynamic_feed_rounded, 'Campus Feed Admin', () {
              Navigator.pop(context);
              context.go('/admin/feed');
            }),

            const SizedBox(height: 8),
            _sectionLabel(t, 'REPORTS & DOWNLOADS'),

            _buildItem(t, Icons.description_rounded, 'Reports Centre', () {
              Navigator.pop(context);
              context.go('/admin/reports-centre');
            }),

            _buildItem(t, Icons.bar_chart_rounded, 'Charts & Analytics', () {
              Navigator.pop(context);
              context.go('/admin/charts');
            }),

            const SizedBox(height: 8),
            _sectionLabel(t, 'QUICK ACTIONS'),

            _buildItem(
              t,
              Icons.work_rounded,
              'Post a Job',
              () {
                Navigator.pop(context);
                context.push('/careers/create');
              },
              isQuickAction: true,
            ),

            _buildItem(
              t,
              Icons.event_rounded,
              'Create Event',
              () {
                Navigator.pop(context);
                context.push('/events/create');
              },
              isQuickAction: true,
            ),

            _buildItem(
              t,
              Icons.edit_square,
              'Create Post',
              () {
                Navigator.pop(context);
                context.push('/feeds/create');
              },
              isQuickAction: true,
            ),

            const SizedBox(height: 8),
            _sectionLabel(t, 'SETTINGS'),

            _buildItem(t, Icons.settings_rounded, 'Institution Settings', () {
              Navigator.pop(context);
              context.go('/admin/account');
            }),

            const SizedBox(height: 8),
            _sectionLabel(t, 'ACADEMIC MANAGEMENT'),

            _buildItem(t, Icons.class_rounded, 'Classes & Sections', () {
              Navigator.pop(context);
              context.go('/admin/classes');
            }),

            _buildItem(t, Icons.assignment_rounded, 'Homework Management', () {
              Navigator.pop(context);
              context.go('/admin/homework');
            }),

            _buildItem(t, Icons.groups_rounded, 'Students', () {
              Navigator.pop(context);
              context.go('/admin/students');
            }),

            _buildItem(t, Icons.person_rounded, 'Teachers', () {
              Navigator.pop(context);
              context.go('/admin/teachers');
            }),

            _buildItem(t, Icons.assignment_rounded, 'Examinations', () {
              Navigator.pop(context);
              context.go('/admin/exams');
            }),

            _buildItem(t, Icons.school_rounded, 'Institution Profile', () {
              Navigator.pop(context);
              context.go('/admin/account/institution');
            }),

            _buildItem(t, Icons.calendar_today_rounded, 'Academic Year', () {
              Navigator.pop(context);
              context.go('/admin/account/academic-year');
            }),

            _buildItem(t, Icons.people_outline_rounded, 'User Management', () {
              Navigator.pop(context);
              context.go('/admin/account/users');
            }),

            _buildItem(t, Icons.notifications_outlined, 'Notification Settings',
                () {
              Navigator.pop(context);
              context.go('/admin/account/notifications');
            }),
          ],

// ─── TEACHER DASHBOARD ───
          if (isTeacher) ...[
            const SizedBox(height: 8),
            _sectionLabel(t, 'TEACHER DASHBOARD'),
            _buildItem(t, Icons.space_dashboard_rounded, 'My Dashboard', () {
              Navigator.pop(context);
              context.go('/teacher/dashboard');
            }),
            const SizedBox(height: 8),
            _sectionLabel(t, 'ACADEMIC MANAGEMENT'),
            _buildItem(t, Icons.groups_rounded, 'My Classes', () {
              Navigator.pop(context);
              context.go('/teacher/classes');
            }),
            _buildItem(t, Icons.menu_book_rounded, 'My Subjects', () {
              Navigator.pop(context);
              context.go('/teacher/subjects');
            }),
            _buildItem(t, Icons.calendar_month_rounded, 'My Timetable', () {
              Navigator.pop(context);
              context.go('/teacher/timetable');
            }),
            _buildItem(t, Icons.assignment_rounded, 'My Homework', () {
              Navigator.pop(context);
              context.go('/teacher/homework');
            }),
            _buildItem(t, Icons.rate_review_rounded, 'Review Submissions', () {
              Navigator.pop(context);
              context.go('/teacher/homework/reviews');
            }),
            _buildItem(t, Icons.quiz_rounded, 'Examinations', () {
              Navigator.pop(context);
              context.go('/teacher/exams');
            }),
            const SizedBox(height: 8),
            _sectionLabel(t, 'ATTENDANCE MANAGEMENT'),
            _buildItem(t, Icons.fact_check_rounded, 'Student Attendance', () {
              Navigator.pop(context);
              context.go('/teacher/attendance');
            }),
            _buildItem(t, Icons.history_rounded, 'Attendance History', () {
              Navigator.pop(context);
              context.go('/teacher/attendance/history');
            }),
            const SizedBox(height: 8),
            _sectionLabel(t, 'COMMUNICATION'),
            _buildItem(t, Icons.chat_rounded, 'Messages', () {
              Navigator.pop(context);
              context.push('/chat');
            }),
            _buildItem(t, Icons.notifications_active_rounded, 'Notifications',
                () {
              Navigator.pop(context);
              context.go('/notifications');
            }),
            const SizedBox(height: 8),
            _sectionLabel(t, 'MY ACCOUNT'),
            _buildItem(t, Icons.person_rounded, 'My Profile', () {
              Navigator.pop(context);
              context.go('/teacher/profile');
            }),
            _buildItem(t, Icons.settings_rounded, 'Settings', () {
              Navigator.pop(context);
              context.go('/teacher/settings');
            }),
          ],

// ─── STUDENT / PARENT ───
          if (isStudent || isParent) ...[
            const SizedBox(height: 8),
            _sectionLabel(t, 'ACADEMICS'),
            _buildItem(t, Icons.assignment_rounded, 'Homework', () {
              Navigator.pop(context);
              context.go('/homework');
            }),
          ],

          // // ─── ADMIN DASHBOARD ───
          // if (isRegularAdmin) ...[
          //   const SizedBox(height: 8),
          //   _sectionLabel(t, 'ADMIN DASHBOARD'),
          //   _buildItem(t, Icons.space_dashboard_rounded, 'Overview', () {
          //     Navigator.pop(context);
          //     context.go('/admin/home');
          //   }),

          //   const SizedBox(height: 8),
          //   _sectionLabel(t, 'ACADEMICS'),
          //   _buildItem(t, Icons.groups_rounded, 'Students', () {
          //     Navigator.pop(context);
          //     context.go('/admin/students');
          //   }),
          //   _buildItem(t, Icons.person_rounded, 'Teachers', () {
          //     Navigator.pop(context);
          //     context.go('/admin/teachers');
          //   }),
          //   _buildItem(t, Icons.fact_check_rounded, 'Attendance', () {
          //     Navigator.pop(context);
          //     context.go('/admin/attendance');
          //   }),
          //   _buildItem(t, Icons.assignment_rounded, 'Examinations', () {
          //     Navigator.pop(context);
          //     context.go('/admin/exams');
          //   }),

          //   const SizedBox(height: 8),
          //   _sectionLabel(t, 'FINANCE'),
          //   _buildItem(t, Icons.receipt_long_rounded, 'Fees Management', () {
          //     Navigator.pop(context);
          //     context.go('/admin/fees');
          //   }),

          //   const SizedBox(height: 8),
          //   _sectionLabel(t, 'MANAGEMENT'),
          //   _buildItem(t, Icons.trending_up_rounded, 'Teacher Performance', () {
          //     Navigator.pop(context);
          //     context.go('/admin/teacher-performance');
          //   }),
          //   _buildItem(t, Icons.dynamic_feed_rounded, 'Campus Feed Admin', () {
          //     Navigator.pop(context);
          //     context.go('/admin/feed');
          //   }),
          //   _buildItem(t, Icons.analytics_rounded, 'Reports & Analytics', () {
          //     Navigator.pop(context);
          //     context.go('/admin/analytics');
          //   }),
          //   _buildItem(t, Icons.settings_rounded, 'Settings', () {
          //     Navigator.pop(context);
          //     context.go('/admin/account');
          //   }),

          //   const SizedBox(height: 8),
          //   _sectionLabel(t, 'QUICK ACTIONS'),
          //   _buildItem(t, Icons.work_rounded, 'Post a Job', () { Navigator.pop(context); context.push('/admin/super/jobs/create'); }, isQuickAction: true),
          //   _buildItem(t, Icons.event_rounded, 'Create Event', () { Navigator.pop(context); context.push('/admin/super/events/create'); }, isQuickAction: true),
          //   _buildItem(t, Icons.edit_square, 'Create Post', () { Navigator.pop(context); context.push('/admin/super/feed/create'); }, isQuickAction: true),
          // ],

          if (isSuperAdmin) ...[
            const SizedBox(height: 8),
            _sectionLabel(t, 'SUPER ADMIN'),
            _buildItem(t, Icons.dashboard_rounded, 'Dashboard', () {
              Navigator.pop(context);
              context.go('/admin/dashboard');
            }),
            _buildItem(t, Icons.dashboard_rounded, 'Dashboard', () {
              // ← HERE
              Navigator.pop(context);
              context.go('/admin/dashboard');
            }),
            _buildItem(t, Icons.school_outlined, 'Institution Management', () {
              Navigator.pop(context);
              context.go('/admin/institutions');
            }),
            _buildItem(t, Icons.people_outline, 'User Management', () {
              Navigator.pop(context);
              context.go('/admin/users');
            }),
            _buildItem(t, Icons.insights_outlined, 'Reports & Analytics', () {
              Navigator.pop(context);
              context.go('/admin/reports');
            }),
            _buildItem(t, Icons.shield_outlined, 'Platform Moderation', () {
              Navigator.pop(context);
              context.push('/admin/super/moderation');
            }),
            _buildItem(t, Icons.dynamic_feed_outlined, 'Platform Feed Admin',
                () {
              Navigator.pop(context);
              context.push('/admin/super/feed-admin');
            }),
            _buildItem(t, Icons.settings_outlined, 'Settings', () {
              Navigator.pop(context);
              context.go('/admin/settings');
            }),
          ],

          const SizedBox(height: 20),
          Divider(height: 1, indent: 24, endIndent: 24, color: t.border),
          const SizedBox(height: 8),

          _buildItem(
            t,
            Icons.logout_rounded,
            'Sign Out',
            () async {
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

  // ─────────────────────────────────────────────────────────────
  // HEADER
  // ─────────────────────────────────────────────────────────────
  Widget _buildHeader(WidgetRef ref, dynamic user, ThemeTokens t) {
    final info =
        ref.watch(schoolAdminProvider(user?.schoolId ?? '')).valueOrNull;
    final adminName = user?.displayName ?? 'Guest';
    final adminEmail = user?.email ?? '';
    final role = user?.role ?? 'STUDENT';
    final schoolName = info?.schoolName ?? user?.schoolName ?? 'Your School';
    final isAdmin = role == 'ADMIN';
    final avatarUrl = isAdmin ? user?.schoolLogoUrl : info?.adminAvatarUrl;
    final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 44, 24, 24),
      decoration: BoxDecoration(
        gradient: t.primaryGradient,
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: t.primary.withOpacity(0.2),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                      ? MemoryImage(base64Decode(avatarUrl.split(',').last))
                      : NetworkImage(avatarUrl)) as ImageProvider
                  : null,
              child: !hasAvatar
                  ? Text(
                      adminName.isNotEmpty ? adminName[0].toUpperCase() : 'U',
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
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _badge(role),
              _badge(schoolName, icon: Icons.school_rounded),
            ],
          ),
        ],
      ),
    );
  }

  Widget _badge(String text, {IconData? icon}) {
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
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // SECTION LABEL
  // ─────────────────────────────────────────────────────────────
  Widget _sectionLabel(ThemeTokens t, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 6),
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
              letterSpacing: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // MENU ITEM
  // ─────────────────────────────────────────────────────────────
  Widget _buildItem(
    ThemeTokens t,
    IconData icon,
    String label,
    VoidCallback onTap, {
    Color? color,
    bool isQuickAction = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          splashColor: t.primary.withOpacity(0.08),
          highlightColor: t.primary.withOpacity(0.04),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: (color ?? t.primary).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    icon,
                    color: color ?? t.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: color ?? t.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(
                  isQuickAction
                      ? Icons.add_rounded
                      : Icons.chevron_right_rounded,
                  color: (color ?? t.textMuted).withOpacity(0.5),
                  size: isQuickAction ? 16 : 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
