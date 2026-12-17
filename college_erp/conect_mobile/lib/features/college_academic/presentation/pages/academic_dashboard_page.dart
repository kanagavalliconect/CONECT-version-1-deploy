import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart';
import '../../data/models/academic_models.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../../auth/presentation/widgets/welcome_popup.dart';

class AcademicDashboardPage extends ConsumerStatefulWidget {
  final String collegeId;
  const AcademicDashboardPage({super.key, required this.collegeId});

  @override
  ConsumerState<AcademicDashboardPage> createState() => _AcademicDashboardPageState();
}

class _AcademicDashboardPageState extends ConsumerState<AcademicDashboardPage> {
  @override
  void initState() {
    super.initState();
    _showWelcomeIfNeeded();
  }

  Future<void> _showWelcomeIfNeeded() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final shown = await ref.read(authRepositoryProvider).isWelcomeShown(user.role);
    if (shown) return;
    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => WelcomePopup(
        role: user.role,
        name: user.name,
        collegeName: user.collegeName ?? 'your institution',
      ),
    ).then((_) {
      if (mounted) ref.read(authRepositoryProvider).markWelcomeShown(user.role);
    });
  }

  static const List<Map<String, dynamic>> _academicBoxes = [    {
      'title': 'Departments',
      'subtitle': 'Manage college departments',
      'icon': Icons.departure_board_rounded,
      'route': '/academic/departments',
      'color': AppColors.primary,
    },
    {
      'title': 'Courses',
      'subtitle': 'UG · PG · PHD programs',
      'icon': Icons.book_rounded,
      'route': '/academic/courses',
      'color': AppColors.accent,
    },
    {
      'title': 'Academic Years',
      'subtitle': 'Yearly batches & rollover',
      'icon': Icons.calendar_today_rounded,
      'route': '/academic/years',
      'color': AppColors.warning,
    },
    {
      'title': 'Course Offerings',
      'subtitle': 'Offerings per term',
      'icon': Icons.folder_rounded,
      'route': '/academic/offerings',
      'color': AppColors.secondary,
    },
    {
      'title': 'Semesters',
      'subtitle': 'Sem 1 · 2 · 3 · 4…',
      'icon': Icons.folder_rounded,
      'route': '/academic/semesters',
      'color': AppColors.purple,
    },
    {
      'title': 'Subjects',
      'subtitle': 'Core · Language · Elective',
      'icon': Icons.menu_book_rounded,
      'route': '/academic/subjects',
      'color': AppColors.purple,
    },
    {
      'title': 'Curriculum',
      'subtitle': 'Course structures & versions',
      'icon': Icons.library_books_rounded,
      'route': '/academic/curriculums',
      'color': AppColors.success,
    },
    {
      'title': 'Rollover Year',
      'subtitle': 'Copy data to new year',
      'icon': Icons.sync_rounded,
      'route': '/academic/rollover',
      'color': AppColors.success,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Academic Management',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        centerTitle: false,
        elevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppColors.border,
          ),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            await ref.read(collegeAcademicProvider.notifier).loadDepartments(widget.collegeId);
            await ref.read(collegeAcademicProvider.notifier).loadCourses(widget.collegeId);
            await ref.read(collegeAcademicProvider.notifier).loadOfferings(widget.collegeId);
            await ref.read(collegeAcademicProvider.notifier).loadAcademicYears(widget.collegeId);
            await ref.read(collegeAcademicProvider.notifier).loadSubjects(widget.collegeId);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              // ── HERO ──
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withOpacity(0.3),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.school_rounded,
                              color: Colors.white, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Academic Setup',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Departments · Courses · Years · Semesters · Subjects',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        _overviewChip('Departments',
                            ref.read(collegeAcademicProvider.notifier).departments.length.toString(),
                            Icons.departure_board_rounded),
                        const SizedBox(width: 10),
                        _overviewChip('Courses',
                            ref.read(collegeAcademicProvider.notifier).courses.length.toString(),
                            Icons.book_rounded),
                        const SizedBox(width: 10),
                        _overviewChip('Offerings',
                            ref.read(collegeAcademicProvider.notifier).offerings.length.toString(),
                            Icons.calendar_today_rounded),
                        const SizedBox(width: 10),
                        _overviewChip('Semesters',
                            ref.read(collegeAcademicProvider.notifier).semesters.length.toString(),
                            Icons.folder_rounded),
                        const SizedBox(width: 10),
                        _overviewChip('Subjects',
                            ref.read(collegeAcademicProvider.notifier).subjects.length.toString(),
                            Icons.menu_book_rounded),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ── QUICK ACTIONS ──
              AcademicSectionHeader(
                title: 'Quick Actions',
                count: 0,
                icon: Icons.rocket_launch_rounded,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: MediaQuery.of(context).size.width < 600 ? 2 : 3,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.15,
                  children: _academicBoxes
                      .map((b) => _quickActionCard(
                            icon: b['icon'] as IconData,
                            title: b['title'] as String,
                            subtitle: b['subtitle'] as String,
                            color: b['color'] as Color,
                            onTap: () => context.push(
                              '/college/${widget.collegeId}${b['route'] as String}',
                            ),
                          ))
                      .toList(),
                ),
              ),

              const SizedBox(height: 24),

              // ── RECENT DEPARTMENTS ──
              if (ref.read(collegeAcademicProvider.notifier).departments.isNotEmpty)
                AcademicSectionHeader(
                  title: 'Departments',
                  count: ref.read(collegeAcademicProvider.notifier).departments.length,
                  icon: Icons.departure_board_rounded,
                  onAdd: () => context.push('/college/${widget.collegeId}/academic/departments/add'),
                ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: ref.read(collegeAcademicProvider.notifier).departments.take(4).map((d) {
                    return AcademicCard(
                      child: ListTile(
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.departure_board_rounded,
                              color: AppColors.primary, size: 22),
                        ),
                        title: Text(d.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            )),
                        subtitle: Text('${d.code} · ${d.isActive ? 'Active' : 'Inactive'}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w600,
                            )),
                        trailing: const Icon(Icons.chevron_right_rounded,
                            size: 18, color: AppColors.textMuted),
                        onTap: () => context.push(
                          '/college/${widget.collegeId}/academic/departments/${d.id}/edit',
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              if (ref.read(collegeAcademicProvider.notifier).departments.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: AcademicSectionHeader(
                    title: 'Courses',
                    count: ref.read(collegeAcademicProvider.notifier).courses.length,
                    icon: Icons.book_rounded,
                    onAdd: () => context.push('/college/${widget.collegeId}/academic/courses/add'),
                  ),
                ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: ref.read(collegeAcademicProvider.notifier).courses.take(4).map((c) {
                    return AcademicCard(
                      child: ListTile(
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: _categoryColor(c.category).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.school_rounded,
                              color: _categoryColor(c.category), size: 22),
                        ),
                        title: Text(c.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            )),
                        subtitle: Text('${c.code} · ${c.categoryLabel} · ${c.durationYears} yrs',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w600,
                            )),
                        trailing: const Icon(Icons.chevron_right_rounded,
                            size: 18, color: AppColors.textMuted),
                        onTap: () => context.push(
                          '/college/${widget.collegeId}/academic/courses/${c.id}/edit',
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/college/${widget.collegeId}/academic/departments/add'),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Add Department', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        backgroundColor: AppColors.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Widget _overviewChip(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.2), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white, size: 16),
              const Spacer(),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: Colors.white70,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  Color _categoryColor(String category) {
    switch (category.toUpperCase()) {
      case 'UG': return AppColors.primary;
      case 'PG': return AppColors.accent;
      case 'PHD': return AppColors.purple;
      default: return AppColors.textMuted;
    }
  }

  Widget _quickActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return AcademicCard(
      bordered: false,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

