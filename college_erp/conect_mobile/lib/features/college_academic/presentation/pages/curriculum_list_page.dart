import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart';
import '../../data/models/academic_models.dart';

class CurriculumListPage extends ConsumerStatefulWidget {
  final String collegeId;
  const CurriculumListPage({super.key, required this.collegeId});

  @override
  ConsumerState<CurriculumListPage> createState() => _CurriculumListPageState();
}

class _CurriculumListPageState extends ConsumerState<CurriculumListPage> {
  bool _isLoading = true;
  String _error = '';
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() { _isLoading = true; _error = ''; });
    try {
      await ref.read(collegeAcademicProvider.notifier).loadCurriculums(widget.collegeId);
      if (!mounted) return;
      setState(() => _isLoading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      await ref.read(collegeAcademicProvider.notifier).loadCurriculums(widget.collegeId);
    } finally {
      if (mounted) setState(() { _refreshing = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(collegeAcademicProvider.notifier);
    final curriculums = notifier.curriculums;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Curriculums',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        centerTitle: false,
        elevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
      ),
      body: SafeArea(
        child: _isLoading
          ? const AcademicLoadingState(message: 'Loading curriculums…')
          : _error.isNotEmpty
              ? AcademicErrorState(message: _error, onRetry: _load)
              : RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: _refresh,
                  child: curriculums.isEmpty
                      ? AcademicEmptyState(
                          icon: Icons.school_rounded,
                          title: 'No curriculums yet',
                          subtitle: 'Create your first curriculum to define subjects per year/semester.',
                          onAction: () => context.push(
                            '/college/${widget.collegeId}/academic/curriculums/add',
                          ),
                          actionLabel: 'Add Curriculum',
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                          itemCount: curriculums.length,
                          itemBuilder: (_, i) {
                            final c = curriculums[i];
                            return AcademicCard(
                              child: ListTile(
                                leading: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.school_rounded,
                                      color: AppColors.primary, size: 22),
                                ),
                                title: Text(c.name,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                    )),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Text('${c.courseName} (${c.courseCode})',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textMuted,
                                            )),
                                        const SizedBox(width: 10),
                                        Text('v${c.version}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primary,
                                            )),
                                        const SizedBox(width: 10),
                                        Text('${c.numberOfYears}Y · ${c.totalSemesters}S',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textMuted,
                                            )),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text('${c.regulation} · ${c.effectiveFromBatch}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: c.isActive
                                              ? AppColors.success
                                              : AppColors.danger,
                                        )),
                                  ],
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit_rounded,
                                          size: 18, color: AppColors.accent),
                                      onPressed: () => context.push(
                                        '/college/${widget.collegeId}/academic/curriculums/${c.id}/edit',
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.list_alt_rounded,
                                          size: 18, color: AppColors.primary),
                                      onPressed: () => context.push(
                                        '/college/${widget.collegeId}/academic/curriculums/${c.id}/versions?name=${c.name}&version=${c.version}&years=${c.numberOfYears}&semesters=${c.totalSemesters}',
                                      ),
                                    ),
                                  ],
                                ),
                                onTap: () => context.push(
                                  '/college/${widget.collegeId}/academic/curriculums/${c.id}/versions?name=${c.name}&version=${c.version}&years=${c.numberOfYears}&semesters=${c.totalSemesters}',
                                ),
                              ),
                            );
                          },
                        ),
                ),
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(
          '/college/${widget.collegeId}/academic/curriculums/add',
        ),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Add Curriculum',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        backgroundColor: AppColors.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
