import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart';
import '../../data/models/academic_models.dart';
import 'bulk_import_academic_page.dart';

class CourseListPage extends ConsumerStatefulWidget {
  final String collegeId;
  const CourseListPage({super.key, required this.collegeId});

  @override
  ConsumerState<CourseListPage> createState() => _CourseListPageState();
}

class _CourseListPageState extends ConsumerState<CourseListPage> {
  bool _isLoading = true;
  String _error = '';

  // ── Premium UI tokens (UI only) ──────────────────────────
  static const Color _bg = Color(0xFFF7F4F5);
  static const Color _ink = Color(0xFF1F1A1D);
  static const Color _muted = Color(0xFF8C8589);
  static const Color _line = Color(0xFFEFE9EB);
  static const Color _red = Color(0xFFD64545);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await ref.read(collegeAcademicProvider.notifier).loadCourses(widget.collegeId);
      if (mounted) setState(() => _isLoading = false);
    } catch (e) {
      if (mounted) setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(collegeAcademicProvider.notifier);
    final courses = notifier.courses;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text(
          'Courses',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        centerTitle: false,
        titleSpacing: 20,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        actions: [
          IconButton(
            tooltip: 'Bulk upload',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => BulkImportAcademicPage(
                  collegeId: widget.collegeId,
                  entity: BulkEntity.courses,
                ),
              ),
            ),
            icon: const Icon(Icons.upload_file_rounded),
          ),
          Container(
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _line),
            ),
            child: IconButton(
              icon: Icon(
                Icons.filter_list_rounded,
                size: 20,
                color: AppColors.primary,
              ),
              onPressed: () {},
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
          ? const AcademicLoadingState(message: 'Loading courses…')
          : _error.isNotEmpty
              ? AcademicErrorState(message: _error, onRetry: _load)
              : courses.isEmpty
                  ? AcademicEmptyState(
                      icon: Icons.book_rounded,
                      title: 'No courses yet',
                      subtitle: 'Create a course program (e.g. B.Sc Computer Science).',
                      onAction: () => context.push('/college/${widget.collegeId}/academic/courses/add'),
                      actionLabel: 'Add Course',
                    )
                  : RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: _load,
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                        itemCount: courses.length + 1,
                        itemBuilder: (_, index) {
                          // HERO HEADER (first item)
                          if (index == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 22),
                              child: _heroHeader(courses),
                            );
                          }

                          final c = courses[index - 1];
                          return _courseCard(
                            course: c,
                            onEdit: () => context.push(
                              '/college/${widget.collegeId}/academic/courses/${c.id}/edit',
                            ),
                            onDelete: () async {
                              final confirmed = await showAcademicConfirmDialog(
                                context,
                                title: 'Delete Course',
                                subtitle: 'This will remove "${c.name}" and its offerings.',
                              );
                              if (confirmed == true) {
                                final ok = await notifier.deleteCourse(widget.collegeId, c.id);
                                if (ok && mounted) {
                                  showAcademicSnackBar(context, message: 'Course deleted');
                                  _load();
                                } else if (mounted) {
                                  showAcademicSnackBar(context, message: 'Failed to delete', isError: true);
                                }
                              }
                            },
                            onTap: () => context.push(
                              '/college/${widget.collegeId}/academic/courses/${c.id}/edit',
                            ),
                          );
                        },
                      ),
                    ),
      ),

      floatingActionButton: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withOpacity(0.38),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: FloatingActionButton.extended(
          onPressed: () => context.push('/college/${widget.collegeId}/academic/courses/add'),
          icon: const Icon(Icons.add_rounded, size: 20, color: Colors.white),
          label: const Text(
            'Add Course',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              letterSpacing: 0.2,
              color: Colors.white,
            ),
          ),
          backgroundColor: AppColors.primary,
          elevation: 0,
          highlightElevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
    );
  }

  Color _catColor(String category) {
    switch (category.toUpperCase()) {
      case 'UG': return AppColors.primary;
      case 'PG': return AppColors.accent;
      case 'PHD': return AppColors.purple;
      default: return AppColors.textMuted;
    }
  }

  // ── HERO HEADER ──────────────────────────────────────────
  Widget _heroHeader(List<dynamic> courses) {
    final dark = Color.lerp(AppColors.primary, Colors.black, 0.38)!;

    int countOf(String cat) =>
        courses.where((c) => c.category.toString().toUpperCase() == cat).length;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          colors: [AppColors.primary, dark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.32),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -40,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.07),
                ),
              ),
            ),
            Positioned(
              right: 30,
              bottom: -55,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.05),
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
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.school_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Course Programs',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Manage programs and their offerings',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: Color(0xCCFFFFFF),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.14),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: _heroStat('Total', courses.length.toString())),
                        _heroDivider(),
                        Expanded(child: _heroStat('UG', countOf('UG').toString())),
                        _heroDivider(),
                        Expanded(child: _heroStat('PG', countOf('PG').toString())),
                        _heroDivider(),
                        Expanded(child: _heroStat('PhD', countOf('PHD').toString())),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroDivider() {
    return Container(
      width: 1,
      height: 38,
      color: Colors.white.withOpacity(0.18),
    );
  }

  Widget _heroStat(String title, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
            color: Color(0xCCFFFFFF),
          ),
        ),
      ],
    );
  }

  // ── COURSE CARD ──────────────────────────────────────────
  Widget _courseCard({
    required dynamic course,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
    required VoidCallback onTap,
  }) {
    final color = _catColor(course.category);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _line),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2B1A20).withOpacity(0.05),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // COURSE ICON
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            color,
                            Color.lerp(color, Colors.black, 0.3)!,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: color.withOpacity(0.28),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.school_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),

                    const SizedBox(width: 14),

                    // COURSE DETAILS
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            course.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: color.withOpacity(0.10),
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: Text(
                                  course.category.toString().toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                    color: color,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withOpacity(0.07),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: Text(
                                  'CODE  •  ${course.code}',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                Container(height: 1, color: _line),

                const SizedBox(height: 12),

                // META INFO
                Row(
                  children: [
                    _metaChip(
                      Icons.schedule_rounded,
                      '${course.durationYears} years',
                    ),
                    const SizedBox(width: 10),
                    _metaChip(
                      Icons.calendar_view_week_rounded,
                      '${course.totalSemesters} semesters',
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // ACTIONS
                Row(
                  children: [
                    _actionButton(
                      icon: Icons.edit_rounded,
                      label: 'Edit',
                      color: AppColors.primary,
                      onTap: onEdit,
                    ),
                    const SizedBox(width: 10),
                    _actionButton(
                      icon: Icons.delete_rounded,
                      label: 'Delete',
                      color: _red,
                      onTap: onDelete,
                    ),
                    const Spacer(),
                    const Text(
                      'View details',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _muted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: const BoxDecoration(
                        color: _bg,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 11,
                        color: _muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _metaChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: _muted),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFF5E565B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.09),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}