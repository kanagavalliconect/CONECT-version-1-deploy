import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:conect_college_erp/features/student/data/student_dashboard_model.dart';
import 'package:conect_college_erp/features/student/data/student_dashboard_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shows the teachers assigned to the student's enrolled classes,
/// grouped by department. Self-scoped — only the student's own teachers.
class StudentTeachersPage extends ConsumerStatefulWidget {
  const StudentTeachersPage({super.key});

  @override
  ConsumerState<StudentTeachersPage> createState() => _StudentTeachersPageState();
}

class _StudentTeachersPageState extends ConsumerState<StudentTeachersPage> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = StudentDashboardRepository().getMyTeachers();
  }

  Future<void> _refresh() async {
    setState(() => _future = StudentDashboardRepository().getMyTeachers());
    await _future;
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).take(2).toList();
    final s = parts.map((w) => w.isEmpty ? '' : w[0].toUpperCase()).join();
    return s.isEmpty ? 'T' : s;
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
        title: const Text('My Teachers',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _refresh,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _refresh,
        child: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary));
            }
            final data = snapshot.data ?? {};
            final departments = (data['departments'] as List?) ?? [];
            if (departments.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.school_outlined,
                        size: 48, color: AppColors.textMuted),
                    SizedBox(height: 12),
                    Text('No teachers found',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary)),
                    SizedBox(height: 6),
                    Text('Your teachers will appear here once your classes are assigned.',
                        style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
                  ],
                ),
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                for (final dept in departments)
                  _departmentSection((dept as Map).cast<String, dynamic>()),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _departmentSection(Map<String, dynamic> dept) {
    final deptName = dept['department']?.toString() ?? 'Department';
    final teachers = (dept['teachers'] as List?) ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 10),
          child: Row(
            children: [
              Container(
                width: 6,
                height: 18,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 10),
              Text(deptName,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary)),
            ],
          ),
        ),
        if (teachers.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text('No teachers in this department',
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted)),
          ),
        ...teachers.map((t) => _teacherCard(t as Map<String, dynamic>)),
      ],
    );
  }

  Widget _teacherCard(Map<String, dynamic> t) {
    final info = TeacherInfo.fromJson(t);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.primary.withOpacity(0.12),
            backgroundImage: info.photoUrl != null && info.photoUrl!.isNotEmpty
                ? NetworkImage(info.photoUrl!)
                : null,
            child: info.photoUrl == null || info.photoUrl!.isEmpty
                ? Text(_initials(info.name),
                    style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 16))
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(info.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary)),
                    ),
                    if (info.employeeId != null && info.employeeId!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(info.employeeId!,
                            style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary)),
                      ),
                  ],
                ),
                if (info.designation != null && info.designation!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(info.designation!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.textMuted)),
                ],
                if (info.department.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(Icons.groups_rounded,
                          size: 12, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text(info.department,
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted)),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (info.email != null && info.email!.isNotEmpty)
                _contactChip(Icons.email_outlined, info.email!),
              const SizedBox(height: 6),
              if (info.phone != null && info.phone!.isNotEmpty)
                _contactChip(Icons.phone_outlined, info.phone!),
            ],
          ),
        ],
      ),
    );
  }

  Widget _contactChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.textMuted),
        const SizedBox(width: 3),
        Flexible(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
        ),
      ],
    );
  }
}
