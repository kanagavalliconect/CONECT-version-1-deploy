import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../widgets/academic_widgets.dart';
import '../../../student/presentation/providers/student_provider.dart';
import '../../../student/presentation/pages/bulk_import_students_page.dart';
import '../../../student/presentation/pages/class_wise_students_page.dart';

class StudentManagementPage extends ConsumerStatefulWidget {
  final String collegeId;

  const StudentManagementPage({
    super.key,
    required this.collegeId,
  });

  @override
  ConsumerState<StudentManagementPage> createState() =>
      _StudentManagementPageState();
}

class _StudentManagementPageState
    extends ConsumerState<StudentManagementPage> {

  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(studentSearchProvider.notifier).state = value;
    });
  }

  void _clearSearch() {
    _searchCtrl.clear();
    ref.read(studentSearchProvider.notifier).state = '';
  }

  static const List<Map<String, dynamic>> _modules = [
    {
      'title': 'All Students',
      'subtitle': 'Manage student records',
      'icon': Icons.people_alt_rounded,
      'color': AppColors.primary,
    },
    {
      'title': 'Class-wise View',
      'subtitle': 'Students by department, class & semester',
      'icon': Icons.class_rounded,
      'color': AppColors.success,
    },
    {
      'title': 'Promotion',
      'subtitle': 'Academic year promotion',
      'icon': Icons.trending_up_rounded,
      'color': AppColors.accent,
    },
    {
      'title': 'Transfer',
      'subtitle': 'Student course transfer',
      'icon': Icons.swap_horiz_rounded,
      'color': AppColors.warning,
    },
    {
      'title': 'Alumni',
      'subtitle': 'Graduated students',
      'icon': Icons.school_rounded,
      'color': AppColors.purple,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        drawer: const AppDrawer(),

        appBar: AppBar(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnPrimary,
          elevation: 0,
          title: const Text(
            'Student Management',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Bulk upload',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        BulkImportStudentsPage(collegeId: widget.collegeId)),
              ),
              icon: const Icon(Icons.upload_file_rounded),
            ),
            IconButton(
              onPressed: () => ref.invalidate(studentStatsProvider),
              icon: const Icon(Icons.notifications_none_rounded),
            ),
            const SizedBox(width: 8),
          ],
          bottom: const TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textMuted,
            indicatorColor: AppColors.primary,
            indicatorWeight: 3,
            labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            unselectedLabelStyle:
                TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Class-wise'),
            ],
          ),
        ),

        body: SafeArea(
          child: TabBarView(
          children: [
            _overviewTab(),
            ClassWiseStudentsBody(collegeId: widget.collegeId),
          ],
        ),
          ),
      ),
    );
  }

  // ── TAB 1: OVERVIEW ─────────────────────────────────────────────
  Widget _overviewTab() {
    final statsAsync = ref.watch(studentStatsProvider);
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        ref.invalidate(studentStatsProvider);
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(18, 18, 18, 16 + MediaQuery.of(context).padding.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // WELCOME SECTION
            const Text(
              'Student Overview',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.6,
              ),
            ),

            const SizedBox(height: 5),

            const Text(
              'Manage admissions and academic records',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textMuted,
              ),
            ),

            const SizedBox(height: 22),

            // STUDENT STATISTICS (real data from API)
            statsAsync.when(
              loading: () => const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => SizedBox(
                height: 200,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline, color: AppColors.danger, size: 48),
                      const SizedBox(height: 12),
                      Text('Failed to load stats', style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      )),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () => ref.invalidate(studentStatsProvider),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.textWhite,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              data: (stats) => GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 6,
                gridDelegate:
                    SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: MediaQuery.of(context).size.width < 600 ? 2 : 4,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.8,
                ),
                itemBuilder: (context, index) {
                  final List<Map<String, dynamic>> items = [
                    {'title': 'Total Students', 'value': stats.total.toString(), 'icon': Icons.groups_rounded, 'color': AppColors.primary},
                    {'title': 'Active', 'value': stats.active.toString(), 'icon': Icons.verified_rounded, 'color': AppColors.success},
                    {'title': 'On Leave', 'value': stats.onLeave.toString(), 'icon': Icons.person_off_rounded, 'color': AppColors.warning},
                    {'title': 'Suspended', 'value': stats.suspended.toString(), 'icon': Icons.block_rounded, 'color': AppColors.danger},
                    {'title': 'Graduated', 'value': stats.graduated.toString(), 'icon': Icons.school_rounded, 'color': AppColors.accent},
                    {'title': 'Terminated', 'value': stats.terminated.toString(), 'icon': Icons.cancel_rounded, 'color': AppColors.textMuted},
                  ];
                  final item = items[index];
                  return _statCard(
                    title: item['title'],
                    value: item['value'],
                    icon: item['icon'],
                    color: item['color'],
                  );
                },
              ),
            ),

            const SizedBox(height: 25),

            // ADMISSION BANNER
            _admissionBanner(),

            const SizedBox(height: 27),

            // SEARCH
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Find Students',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                TextButton(
                  onPressed: () => context.push('/students'),
                  child: const Text('View All'),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: TextField(
                controller: _searchCtrl,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  hintText: 'Search name, admission number...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: _clearSearch,
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),

            const SizedBox(height: 27),

            // MANAGEMENT MODULES
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Manage Students',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${_modules.length} Modules',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            ..._modules.map((item) {
              return _moduleTile(
                title: item['title'],
                subtitle: item['subtitle'],
                icon: item['icon'],
                color: item['color'],
                onTap: () {
                  if (item['title'] == 'Class-wise View') {
                    DefaultTabController.of(context).animateTo(1);
                  } else if (item['title'] == 'All Students') {
                    context.push('/students');
                  }
                },
              );
            }),

            const SizedBox(height: 25),

            // SEARCH RESULTS (real data, filtered by query)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Search Results',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                TextButton(
                  onPressed: () => context.push('/students'),
                  child: const Text('See All'),
                ),
              ],
            ),

            const SizedBox(height: 8),

            _searchResults(),

            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _searchResults() {
    final query = ref.watch(studentSearchProvider);
    if (query.trim().isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: const Center(
          child: Text(
            'Type a name or admission number to search students',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    return ref.watch(studentSearchResultsProvider).when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            ),
          ),
          error: (err, _) => Container(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Center(
              child: Text(
                'Search failed. Please try again.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          data: (result) {
            if (result.students.isEmpty) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Center(
                  child: Text(
                    'No students match "$query"',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }
            return Column(
              children: result.students
                  .map((s) => _recentStudent(
                        name: s.name,
                        admissionNo: s.admissionNo.isNotEmpty
                            ? s.admissionNo
                            : s.studentId,
                        course: s.course ?? s.department ?? '—',
                        status: s.status,
                      ))
                  .toList(),
            );
          },
        );
  }

  // STATISTICS CARD
  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return AcademicCard(
      bordered: true,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 21),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ADMISSION BANNER
  Widget _admissionBanner() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.18),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'New Student Admission',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Register and manage student enrollment',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 15),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.school_rounded,
            color: Colors.white24,
            size: 65,
          ),
        ],
      ),
    );
  }

  // MANAGEMENT MODULE TILE
  Widget _moduleTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AcademicCard(
        bordered: true,
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Row(
            children: [
              Container(
                width: 45,
                height: 45,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // RECENT / SEARCH RESULT ITEM
  Widget _recentStudent({
    required String name,
    required String admissionNo,
    required String course,
    required String status,
  }) {
    final statusColor = _statusColor(status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AcademicCard(
        bordered: true,
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            CircleAvatar(
              radius: 23,
              backgroundColor: AppColors.primary.withOpacity(0.10),
              child: const Icon(
                Icons.person_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$admissionNo • $course',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 9,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.10),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                status,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'ACTIVE':
        return AppColors.success;
      case 'ON_LEAVE':
      case 'ON LEAVE':
        return AppColors.warning;
      case 'SUSPENDED':
        return AppColors.danger;
      case 'GRADUATED':
        return AppColors.accent;
      case 'TERMINATED':
      case 'DROPPED_OUT':
        return AppColors.textMuted;
      default:
        return AppColors.textMuted;
    }
  }
}