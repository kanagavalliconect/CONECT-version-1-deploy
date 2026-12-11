import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../../shared/widgets/admin/admin_ui.dart';
import '../../data/models/dashboard_v3_models.dart';

class StrengthCardRow extends ConsumerWidget {
  final StudentStrength students;
  final TeacherStrength teachers;
  const StrengthCardRow({
    super.key,
    required this.students,
    required this.teachers,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AdminStatGrid(
      desktopColumns: 4,
      tabletColumns: 2,
      mobileColumns: 2,
      children: [
        AdminStatCard(
          title: 'Total Students',
          value: '${students.total}',
          icon: Icons.groups_outlined,
          tone: AdminTone.primary,
          supportingText: '${students.inactive} inactive',
          onTap: () => context.push('/admin/students'),
        ),
        AdminStatCard(
          title: 'Boys / Girls',
          value: '${students.boys} / ${students.girls}',
          icon: Icons.people_alt_outlined,
          tone: AdminTone.info,
          onTap: () => context.push('/admin/students'),
        ),
        AdminStatCard(
          title: 'New Admissions',
          value: '${students.newAdmissions}',
          icon: Icons.person_add_alt_1_outlined,
          tone: AdminTone.success,
          supportingText: 'in this period',
          onTap: () => context.push('/admin/students'),
        ),
        AdminStatCard(
          title: 'Teachers',
          value: '${teachers.active} / ${teachers.total}',
          icon: Icons.school_outlined,
          tone: AdminTone.warning,
          supportingText: '${teachers.inactive} inactive',
          onTap: () => context.push('/admin/teachers'),
        ),
      ],
    );
  }
}
