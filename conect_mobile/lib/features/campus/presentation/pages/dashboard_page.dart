import 'dart:convert';
import '../../../notifications/presentation/widgets/notification_bell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../shell/presentation/shell_page.dart';
import '../providers/campus_providers.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final t = ref.read(themeTokensProvider);

        return AlertDialog(
          title: const Text('Sign out?'),
          content: const Text('You will be returned to the login screen.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                'Sign out',
                style: TextStyle(color: t.danger),
              ),
            ),
          ],
        );
      },
    );

    if (ok == true) {
      await DioClient.instance.clear();
      await ref.read(authProvider.notifier).logout();

      if (mounted) {
        context.go('/login');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final auth = ref.watch(authProvider);
    final user = auth.user;

    if (auth.isBootstrapping) {
      return Scaffold(
        backgroundColor: t.background,
        body: Center(
          child: CircularProgressIndicator(color: t.primary),
        ),
      );
    }

    if (user == null) {
      return Scaffold(
        backgroundColor: t.background,
        body: const Center(
          child: const Text('Please sign in'),
        ),
      );
    }

    final role = user.role.toUpperCase();
    final isAdminDashboard =
        role == 'ADMIN' || role == 'COLLEGE_ADMIN' || role == 'SUPER_ADMIN';
    final campusTitle = switch (role) {
      'ADMIN' || 'COLLEGE_ADMIN' || 'SUPER_ADMIN' => 'Admin Campus',
      'TEACHER' || 'COLLEGE_FACULTY' => 'Teacher Campus',
      'PARENT' => 'Parent Campus',
      'STUDENT' || 'COLLEGE_STUDENT' => 'Student Campus',
      _ => 'Campus',
    };

    return Scaffold(
      key: isAdminDashboard ? null : _scaffoldKey,
      backgroundColor: t.background,
      drawer: isAdminDashboard ? null : const AppDrawer(),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _TopBar(
              primaryColor: t.primary,
              secondaryColor: Color.lerp(t.primary, Colors.black, 0.12)!,
              campusTitle: campusTitle,
              displayName: user.displayName,
              schoolName: user.schoolName ?? 'Your School',
              onLogout: _confirmLogout,
              onMenuTap: () {
                final shell = ShellPage.shellScaffoldKey.currentState;
                if (shell?.hasDrawer ?? false) {
                  shell!.openDrawer();
                  return;
                }

                final page = _scaffoldKey.currentState;
                if (page?.hasDrawer ?? false) page!.openDrawer();
              },
            ),
            Expanded(
              child: _CampusOverview(role: user.role),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Top Bar
// ─────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.primaryColor,
    required this.secondaryColor,
    required this.campusTitle,
    required this.displayName,
    required this.schoolName,
    required this.onLogout,
    required this.onMenuTap,
  });

  final Color primaryColor;
  final Color secondaryColor;
  final String campusTitle;
  final String displayName;
  final String schoolName;
  final VoidCallback onLogout;
  final VoidCallback onMenuTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primaryColor, secondaryColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius:
            const BorderRadius.vertical(bottom: const Radius.circular(22)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Open navigation drawer',
            onPressed: onMenuTap,
            icon: const Icon(Icons.menu_rounded, color: Colors.white),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  campusTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$displayName · $schoolName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ],
            ),
          ),
          const NotificationBell(
            iconColor: Colors.white,
            buttonColor: Colors.transparent,
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: onLogout,
            icon: const Icon(Icons.logout_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Campus Overview
// ─────────────────────────────────────────────────────────────

class _CampusOverview extends ConsumerStatefulWidget {
  final String role;

  const _CampusOverview({required this.role});

  @override
  ConsumerState<_CampusOverview> createState() => _CampusOverviewState();
}

class _CampusOverviewState extends ConsumerState<_CampusOverview> {
  Color get burgundy => Theme.of(context).colorScheme.primary;
  Color get burgundyLight => Color.lerp(burgundy, Colors.black, 0.12)!;

  final _searchController = TextEditingController();
  String _query = '';
  String _selectedCategory = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<_CampusModule> _modulesForRole(String role) {
    switch (role) {
      case 'ADMIN':
      case 'COLLEGE_ADMIN':
      case 'SUPER_ADMIN':
        return [
          _CampusModule(Icons.dashboard_outlined, 'School Overview',
              'Campus administration', 'Management', '/admin/home'),
          _CampusModule(Icons.school_outlined, 'Students', 'Student records',
              'Management', '/admin/students'),
          _CampusModule(Icons.people_outline_rounded, 'Teachers',
              'Staff directory', 'Management', '/admin/teachers'),
          _CampusModule(Icons.class_outlined, 'Classes', 'Class management',
              'Management', '/admin/classes'),
          _CampusModule(Icons.fact_check_outlined, 'Attendance',
              'School attendance', 'Records', '/admin/attendance'),
          _CampusModule(Icons.receipt_long_outlined, 'Fees', 'Fee management',
              'Records', '/admin/fees'),
          _CampusModule(Icons.assignment_outlined, 'Examinations',
              'Exam management', 'Records', '/admin/exams'),
          _CampusModule(Icons.gavel_outlined, 'Discipline', 'Review reports',
              'Records', '/admin/discipline'),
          _CampusModule(Icons.campaign_outlined, 'Announcements',
              'School updates', 'Communication', '/admin/announcements'),
        ];
      case 'TEACHER':
      case 'COLLEGE_FACULTY':
        return [
          _CampusModule(Icons.groups_outlined, 'My Classes', 'Assigned classes',
              'Teaching', '/teacher/classes'),
          _CampusModule(Icons.fact_check_outlined, 'Take Attendance',
              'Record attendance', 'Teaching', '/teacher/attendance'),
          _CampusModule(Icons.menu_book_outlined, 'Homework',
              'Create assignments', 'Teaching', '/teacher/homework'),
          _CampusModule(Icons.task_alt_rounded, 'Review Homework',
              'Check submissions', 'Teaching', '/teacher/homework/reviews'),
          _CampusModule(Icons.assignment_outlined, 'Exams',
              'Manage examinations', 'Teaching', '/teacher/exams'),
          _CampusModule(Icons.subject_rounded, 'Subjects', 'Your subjects',
              'Teaching', '/teacher/subjects'),
          _CampusModule(Icons.schedule_rounded, 'Timetable',
              'Teaching schedule', 'Planning', '/teacher/timetable'),
          _CampusModule(
              Icons.gavel_outlined,
              'Discipline',
              'Submit and review reports',
              'Student care',
              '/teacher/discipline'),
        ];
      case 'PARENT':
        return [
          _CampusModule(Icons.child_care_rounded, 'Child Overview',
              'Open parent dashboard', 'My Child', '/parent/dashboard'),
          _CampusModule(Icons.fact_check_outlined, 'Attendance',
              'Attendance records', 'My Child', '/attendance'),
          _CampusModule(Icons.receipt_long_outlined, 'Fees',
              'Payments and balances', 'Services', '/fees'),
          _CampusModule(Icons.menu_book_outlined, 'Homework',
              'Assignments and progress', 'Learning', '/homework'),
          _CampusModule(Icons.assessment_outlined, 'Report Card',
              'Grades and progress', 'Learning', '/parent/report-card'),
          _CampusModule(Icons.directions_bus_outlined, 'Bus Tracking',
              'Routes and pickup', 'Services', '/bus'),
          _CampusModule(Icons.gavel_outlined, 'Discipline',
              'Reports and parent responses', 'My Child', '/parent/discipline'),
          _CampusModule(Icons.badge_outlined, 'Digital ID',
              'Student campus card', 'Services', '/digital-id'),
        ];
      default:
        return [
          _CampusModule(Icons.fact_check_outlined, 'Attendance',
              'Attendance records', 'Learning', '/attendance'),
          _CampusModule(Icons.menu_book_outlined, 'Home Work',
              'Assignments and learning', 'Learning', '/homework'),
          _CampusModule(Icons.assignment_outlined, 'Examinations',
              'Exam results', 'Learning', '/student/exams'),
          _CampusModule(Icons.schedule_outlined, 'Timetable', 'Class schedule',
              'Learning', '/student/timetable'),
          _CampusModule(Icons.assessment_outlined, 'Report Card',
              'Grades and progress', 'Learning', '/report-card'),
          _CampusModule(Icons.badge_outlined, 'Digital ID', 'Your campus card',
              'Services', '/digital-id'),
          _CampusModule(Icons.gavel_outlined, 'Discipline',
              'Reports from teachers', 'Student care', '/student/discipline'),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final user = ref.watch(authProvider).user;

    if (user == null) {
      return const SizedBox.shrink();
    }

    final role = widget.role.toUpperCase();
    final showLearnerMetrics =
        role == 'PARENT' || role == 'STUDENT' || role == 'COLLEGE_STUDENT';
    final feesAsync = showLearnerMetrics ? ref.watch(feesProvider) : null;
    final attendanceAsync =
        showLearnerMetrics ? ref.watch(attendanceProvider) : null;
    final modules = _modulesForRole(role);
    final roleHeading = switch (role) {
      'ADMIN' || 'COLLEGE_ADMIN' || 'SUPER_ADMIN' => 'School operations',
      'TEACHER' || 'COLLEGE_FACULTY' => 'Teaching workspace',
      'PARENT' => 'Your child’s campus',
      _ => 'My learning',
    };
    final searchHint = switch (role) {
      'ADMIN' ||
      'COLLEGE_ADMIN' ||
      'SUPER_ADMIN' =>
        'Search students, classes, reports…',
      'TEACHER' || 'COLLEGE_FACULTY' => 'Search classes, subjects, homework…',
      'PARENT' => 'Search your child’s campus…',
      _ => 'Search attendance, homework, exams…',
    };
    final filteredModules = modules.where((module) {
      final matchesCategory =
          _selectedCategory == 'All' || module.category == _selectedCategory;
      final query = _query.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
      final matchesQuery = query.isEmpty ||
          module.title
              .toLowerCase()
              .replaceAll(RegExp(r'\s+'), '')
              .contains(query) ||
          module.subtitle
              .toLowerCase()
              .replaceAll(RegExp(r'\s+'), '')
              .contains(query) ||
          module.category
              .toLowerCase()
              .replaceAll(RegExp(r'\s+'), '')
              .contains(query);
      return matchesCategory && matchesQuery;
    }).toList();

    final categories = [
      'All',
      ...modules.map((module) => module.category).toSet(),
    ];

    final dashboardContent = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBanner(user, role: role),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: Text(
                  roleHeading,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (showLearnerMetrics)
                IconButton.filledTonal(
                  tooltip: 'Refresh campus data',
                  onPressed: () {
                    ref.invalidate(feesProvider);
                    ref.invalidate(attendanceProvider);
                  },
                  style: IconButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: burgundy,
                  ),
                  icon: const Icon(Icons.refresh_rounded),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (showLearnerMetrics)
            Row(
              children: [
                _statCard(
                  title: 'Fees Due',
                  value: feesAsync!.when(
                    data: (data) {
                      final pending = (data['pending'] ?? 0) as num;
                      final overdue = (data['overdue'] ?? 0) as num;

                      return '₹${(pending + overdue).toInt()}';
                    },
                    loading: () => '...',
                    error: (_, __) => '—',
                  ),
                  icon: Icons.currency_rupee_rounded,
                  onTap: () => context.push('/fees'),
                ),
                const SizedBox(width: 12),
                _statCard(
                  title: 'Attendance',
                  value: attendanceAsync!.when(
                    data: (attendanceData) {
                      return '${attendanceData.percent}%';
                    },
                    loading: () => '...',
                    error: (_, __) => '—',
                  ),
                  icon: Icons.fact_check_outlined,
                  onTap: () => context.push('/attendance'),
                ),
              ],
            ),
          if (role == 'ADMIN' ||
              role == 'COLLEGE_ADMIN' ||
              role == 'SUPER_ADMIN') ...[
            _roleSpotlight(
              title: 'Manage your campus',
              description: 'Open the tools you use to run your school.',
              firstAction: _CampusShortcut(
                'Admin dashboard',
                Icons.dashboard_outlined,
                '/admin/home',
              ),
              secondAction: _CampusShortcut(
                'Reports centre',
                Icons.analytics_outlined,
                '/admin/reports-centre',
              ),
            ),
          ] else if (role == 'TEACHER' || role == 'COLLEGE_FACULTY') ...[
            _roleSpotlight(
              title: 'Your teaching tools',
              description: 'Get to your classes and attendance quickly.',
              firstAction: _CampusShortcut(
                'My classes',
                Icons.groups_outlined,
                '/teacher/classes',
              ),
              secondAction: _CampusShortcut(
                'Take attendance',
                Icons.fact_check_outlined,
                '/teacher/attendance',
              ),
            ),
          ],
          const SizedBox(height: 26),
          Text(
            role == 'PARENT'
                ? 'Explore your child’s campus'
                : role == 'TEACHER' || role == 'COLLEGE_FACULTY'
                    ? 'Teaching tools'
                    : role == 'ADMIN' ||
                            role == 'COLLEGE_ADMIN' ||
                            role == 'SUPER_ADMIN'
                        ? 'Administration tools'
                        : 'My campus tools',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: t.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: searchHint,
              prefixIcon: Icon(Icons.search_rounded, color: burgundy),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              filled: true,
              fillColor: t.surface,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: t.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: t.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: burgundy, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: categories.map((category) {
                final selected = _selectedCategory == category;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(category),
                    selected: selected,
                    onSelected: (_) =>
                        setState(() => _selectedCategory = category),
                    selectedColor: burgundy,
                    backgroundColor: t.surface,
                    side: BorderSide(
                      color: selected ? burgundy : t.border,
                    ),
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : t.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    showCheckmark: false,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          if (filteredModules.isEmpty)
            _EmptyModules(onClear: () {
              _searchController.clear();
              setState(() {
                _query = '';
                _selectedCategory = 'All';
              });
            })
          else
            GridView.builder(
              itemCount: filteredModules.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.18,
              ),
              itemBuilder: (context, index) {
                final module = filteredModules[index];
                return _ModuleCard(
                  module: module,
                  onTap: () => context.push(module.route),
                );
              },
            ),
        ],
      ),
    );

    if (!showLearnerMetrics) return dashboardContent;

    return RefreshIndicator(
      color: burgundy,
      onRefresh: () async {
        ref.invalidate(feesProvider);
        ref.invalidate(attendanceProvider);
        await Future.wait([
          ref.read(feesProvider.future),
          ref.read(attendanceProvider.future),
        ]);
      },
      child: dashboardContent,
    );
  }

  Widget _roleSpotlight({
    required String title,
    required String description,
    required _CampusShortcut firstAction,
    required _CampusShortcut secondAction,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [burgundy, burgundyLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _shortcutButton(firstAction)),
              const SizedBox(width: 8),
              Expanded(child: _shortcutButton(secondAction)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _shortcutButton(_CampusShortcut shortcut) {
    return OutlinedButton.icon(
      onPressed: () => context.push(shortcut.route),
      icon: Icon(shortcut.icon, size: 17),
      label: Text(
        shortcut.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: BorderSide(color: Colors.white.withOpacity(0.55)),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildBanner(dynamic user, {required String role}) {
    final schoolName = user.schoolName ?? 'Your School';
    final schoolLogo = user.schoolLogoUrl;
    final schoolBanner = user.schoolBannerUrl;
    final welcomeLabel = switch (role) {
      'ADMIN' || 'COLLEGE_ADMIN' || 'SUPER_ADMIN' => 'School administration',
      'TEACHER' || 'COLLEGE_FACULTY' => 'Teaching workspace',
      'PARENT' => 'Your child’s learning space',
      _ => 'Your learning space',
    };
    final schoolBannerProvider = schoolBanner == null || schoolBanner.isEmpty
        ? null
        : (schoolBanner.startsWith('data:image')
            ? MemoryImage(base64Decode(schoolBanner.split(',').last))
            : NetworkImage(schoolBanner)) as ImageProvider<Object>;

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [burgundy, burgundyLight],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            if (schoolBannerProvider != null)
              Positioned.fill(
                child: Image(
                  image: schoolBannerProvider,
                  fit: BoxFit.cover,
                  color: burgundy.withOpacity(0.22),
                  colorBlendMode: BlendMode.srcATop,
                ),
              ),
            if (schoolBannerProvider != null)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        burgundy.withOpacity(0.08),
                        burgundy.withOpacity(0.02),
                        burgundy.withOpacity(0.24),
                      ],
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(15),
                          image: (schoolLogo != null && schoolLogo.isNotEmpty)
                              ? DecorationImage(
                                  image: (schoolLogo.startsWith('data:image')
                                          ? MemoryImage(base64Decode(
                                              schoolLogo.split(',').last,
                                            ))
                                          : NetworkImage(schoolLogo))
                                      as ImageProvider<Object>,
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: (schoolLogo == null || schoolLogo.isEmpty)
                            ? Icon(
                                Icons.school_rounded,
                                color: burgundy,
                                size: 28,
                              )
                            : null,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              welcomeLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              user.displayName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.32)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [burgundy, burgundyLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: burgundy.withOpacity(0.13),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: Colors.white, size: 21),
                    const Spacer(),
                    const Icon(
                      Icons.arrow_outward_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CampusShortcut {
  _CampusShortcut(this.label, this.icon, this.route);

  final String label;
  final IconData icon;
  final String route;
}

class _CampusModule {
  _CampusModule(
    this.icon,
    this.title,
    this.subtitle,
    this.category,
    this.route,
  );

  final IconData icon;
  final String title;
  final String subtitle;
  final String category;
  final String route;
}

class _EmptyModules extends StatelessWidget {
  const _EmptyModules({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 34,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 8),
          const Text('No campus modules found'),
          TextButton(onPressed: onClear, child: const Text('Clear filters')),
        ],
      ),
    );
  }
}

class _ModuleCard extends StatefulWidget {
  const _ModuleCard({required this.module, required this.onTap});

  final _CampusModule module;
  final VoidCallback onTap;

  @override
  State<_ModuleCard> createState() => _ModuleCardState();
}

class _ModuleCardState extends State<_ModuleCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return AnimatedScale(
      scale: _isPressed ? 0.97 : 1,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapUp: (_) => setState(() => _isPressed = false),
          onTapCancel: () => setState(() => _isPressed = false),
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [primary, Color.lerp(primary, Colors.black, 0.12)!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color:
                      Theme.of(context).colorScheme.primary.withOpacity(0.11),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        widget.module.icon,
                        color: Colors.white,
                        size: 21,
                      ),
                    ),
                    const Spacer(),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 17,
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  widget.module.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.module.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
