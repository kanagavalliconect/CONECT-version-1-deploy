import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../staff/data/models/staff_model.dart';
import '../providers/teacher_workspace_provider.dart';

/// Read-only list of the subjects currently assigned to the signed-in teacher.
/// Backed by real data (GET teaching assignments). No create/assign actions —
/// assigning subjects is done from Staff Management (admin side).
class TeacherMySubjectsPage extends ConsumerStatefulWidget {
  const TeacherMySubjectsPage({super.key});

  @override
  ConsumerState<TeacherMySubjectsPage> createState() =>
      _TeacherMySubjectsPageState();
}

class _TeacherMySubjectsPageState
    extends ConsumerState<TeacherMySubjectsPage> {
  late Future<List<TeachingAssignmentModel>> _future;

  String get _staffId => ref.read(authProvider).user?.staffId ?? '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<TeachingAssignmentModel>> _load() async {
    final ws = ref.read(teacherWorkspaceProvider);
    final staffId = _staffId;
    if (staffId.isEmpty) return [];
    return ws.loadAssignments(staffId);
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    await next;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('My Subjects',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
      ),
      body: SafeArea(
        child: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<TeachingAssignmentModel>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary));
            }
            final items = snapshot.data ?? const [];
            if (items.isEmpty) {
              return _emptyState();
            }
            return ListView.builder(
              padding: EdgeInsets.fromLTRB(
                16, 14, 16, 14 + MediaQuery.of(context).padding.bottom,
              ),
              itemCount: items.length,
              itemBuilder: (_, i) => _subjectCard(items[i]),
            );
          },
        ),
      ),
      ),
    );
  }

  Widget _subjectCard(TeachingAssignmentModel a) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(Icons.menu_book_rounded,
                color: AppColors.primary, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.subjectName,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 4),
                Text('${a.subjectCode} · Year ${a.yearOfStudy}',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _pill(a.semesterName, AppColors.accent),
                    if (a.isPrimary) _pill('Primary', AppColors.success),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color)),
    );
  }

  Widget _emptyState() {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        28, 28, 28, 28 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        const SizedBox(height: 60),
        const Icon(Icons.menu_book_outlined,
            size: 46, color: AppColors.textMuted),
        const SizedBox(height: 14),
        const Text('No subjects assigned yet',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
        const SizedBox(height: 6),
        const Text(
            'Subjects assigned to you by the college appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AppColors.textMuted)),
      ],
    );
  }
}