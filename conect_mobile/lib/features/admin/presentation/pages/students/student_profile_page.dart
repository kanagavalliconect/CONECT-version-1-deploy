import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../../../../shared/widgets/admin/admin_ui.dart';
import '../../../data/models/student_model.dart';
import '../../providers/students_provider.dart';

class StudentProfilePage extends ConsumerStatefulWidget {
  final String studentId;
  const StudentProfilePage({super.key, required this.studentId});

  @override
  ConsumerState<StudentProfilePage> createState() => _StudentProfilePageState();
}

class _StudentProfilePageState extends ConsumerState<StudentProfilePage> {
  Future<void> _archive(BuildContext context) async {
    final ok = await showAdminConfirmDialog(
      context: context,
      title: 'Archive student?',
      message:
          'The student will be marked INACTIVE and removed from active lists.',
      confirmLabel: 'Archive',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(studentsRepositoryProvider).archive(widget.studentId);
      ref.invalidate(studentsListProvider);
      if (mounted) {
        AdminSnack.success(context, 'Student archived');
        context.pop(true);
      }
    } catch (e) {
      if (mounted) AdminSnack.error(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(studentDetailProvider(widget.studentId));

    return AdminPage(
      onRefresh: () async =>
          ref.invalidate(studentDetailProvider(widget.studentId)),
      header: AdminPageHeader(
        title: 'Student Profile',
        subtitle: 'View and manage student information.',
        breadcrumbs: const [
          AdminCrumb('Students', route: '/admin/students'),
          AdminCrumb('Profile'),
        ],
        secondaryActions: [
          AdminAction(
            label: 'Archive',
            icon: Icons.archive_outlined,
            onPressed: () => _archive(context),
          ),
        ],
      ),
      children: [
        async.when(
          loading: () => const AdminSkeletonList(),
          error: (e, _) => AdminErrorState(
            message: e.toString(),
            onRetry: () =>
                ref.invalidate(studentDetailProvider(widget.studentId)),
          ),
          data: (s) => _StudentProfileContent(student: s),
        ),
      ],
    );
  }
}

class _StudentProfileContent extends ConsumerWidget {
  final StudentModel student;
  const _StudentProfileContent({required this.student});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminProfileHeader(
          name: student.name,
          identifier: 'Adm: ${student.admissionNo}',
          photoUrl: student.avatarUrl,
          statusLabel: student.status,
          info: [
            AdminInfoItem(Icons.email_outlined, 'Email', student.email),
            AdminInfoItem(Icons.phone_outlined, 'Guardian Phone',
                student.guardianPhone ?? '-'),
            AdminInfoItem(
                Icons.class_outlined, 'Class', student.classLabel ?? '-'),
          ],
          onEdit: () async {
            final changed =
                await context.push<bool>('/admin/students/${student.id}/edit');
            if (changed == true) {
              ref.invalidate(studentDetailProvider(student.id));
              ref.invalidate(studentsListProvider);
            }
          },
          extraActions: [
            AdminButton(
              label: 'ID Card',
              icon: Icons.badge_outlined,
              variant: AdminButtonVariant.secondary,
              onPressed: () =>
                  context.push('/admin/students/${student.id}/id-card'),
            ),
          ],
        ),
        const SizedBox(height: AdminSpacing.lg),
        _Section(
          title: 'Personal Information',
          children: [
            _Row(label: 'Date of Birth', value: _fmtDate(student.dob)),
            _Row(label: 'Gender', value: student.gender ?? '-'),
            _Row(label: 'Blood Group', value: student.bloodGroup ?? '-'),
          ],
        ),
        const SizedBox(height: AdminSpacing.lg),
        _Section(
          title: 'Guardian Information',
          children: [
            _Row(label: 'Name', value: student.guardianName ?? '-'),
            _Row(label: 'Phone', value: student.guardianPhone ?? '-'),
            _Row(label: 'Email', value: student.guardianEmail ?? '-'),
            _Row(label: 'Address', value: student.address ?? '-'),
          ],
        ),
      ],
    );
  }

  String _fmtDate(String? iso) {
    if (iso == null || iso.isEmpty) return '-';
    return iso.split('T').first;
  }
}

class _Section extends ConsumerWidget {
  final String title;
  final List<Widget> children;
  const _Section({required this.title, required this.children});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AdminSectionCard(
      title: title,
      child: Column(children: children),
    );
  }
}

class _Row extends ConsumerWidget {
  final String label;
  final String value;
  const _Row({required this.label, required this.value});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.read(themeTokensProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AdminSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(label, style: AdminText.caption(t)),
          ),
          Expanded(
            child: Text(value, style: AdminText.bodyStrong(t)),
          ),
        ],
      ),
    );
  }
}
