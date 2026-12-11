import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../shared/widgets/admin/admin_ui.dart';
import '../../../data/models/teacher_model.dart';
import '../../providers/teachers_provider.dart';

class TeachersListPage extends ConsumerStatefulWidget {
  const TeachersListPage({super.key});

  @override
  ConsumerState<TeachersListPage> createState() => _TeachersListPageState();
}

class _TeachersListPageState extends ConsumerState<TeachersListPage> {
  String _search = '';

  void _applySearch(String v) {
    setState(() => _search = v.trim());
    ref.read(teachersSearchProvider.notifier).state = v.trim();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(teachersListProvider);

    return AdminPage(
      onRefresh: () async => ref.invalidate(teachersListProvider),
      header: AdminPageHeader(
        title: 'Teachers',
        subtitle: 'Manage teacher records, subjects, and assignments.',
        // ✅ Bulk Import as secondary action
        secondaryActions: [
          AdminAction(
            label: 'Replace Teacher',
            icon: Icons.swap_horiz,
            onPressed: () => context.push('/admin/teachers/replacement'),
          ),
          AdminAction(
            label: 'Bulk Import',
            icon: Icons.upload_file,
            onPressed: () => context.push('/admin/teachers/bulk-import'),
          ),
        ],
        // ✅ Add Teacher as primary action
        primaryAction: AdminAction(
          label: 'Add Teacher',
          icon: Icons.person_add,
          onPressed: () async {
            final created = await context.push<bool>('/admin/teachers/create');
            if (created == true) ref.invalidate(teachersListProvider);
          },
        ),
      ),
      children: [
        // Filter bar with search
        AdminFilterBar(
          searchHint: 'Search by name, email or employee no...',
          initialQuery: _search,
          onSearchChanged: _applySearch,
          hasActiveFilters: _search.isNotEmpty,
          onClear: () {
            setState(() => _search = '');
            ref.read(teachersSearchProvider.notifier).state = '';
          },
        ),

        // Data table
        async.when(
          loading: () => const AdminSkeletonList(),
          error: (e, _) => AdminErrorState(
            message: e.toString(),
            onRetry: () => ref.invalidate(teachersListProvider),
          ),
          data: (list) {
            return AdminDataTable<TeacherModel>(
              columns: [
                AdminColumn<TeacherModel>(
                  label: 'Teacher',
                  flex: 2,
                  cell: (c, t) => AdminPersonCell(
                    name: t.name,
                    subtitle: 'Emp: ${t.employeeNo}',
                    photoUrl: t.avatarUrl,
                  ),
                ),
                AdminColumn<TeacherModel>(
                  label: 'Specialization',
                  cell: (c, t) => AdminCellText(t.specialization ?? '-'),
                ),
                AdminColumn<TeacherModel>(
                  label: 'Subjects',
                  cell: (c, t) => AdminCellText(
                    t.subjects.isEmpty ? '-' : t.subjects.take(3).join(', '),
                  ),
                ),
                AdminColumn<TeacherModel>(
                  label: 'Status',
                  cell: (c, t) => AdminStatusBadge.fromStatus(t.status),
                ),
              ],
              rows: list,
              onRowTap: (t) async {
                final changed =
                    await context.push<bool>('/admin/teachers/${t.id}');
                if (changed == true) ref.invalidate(teachersListProvider);
              },
              actions: [
                AdminRowAction<TeacherModel>(
                  label: 'View Profile',
                  icon: Icons.visibility_outlined,
                  onTap: (t) async {
                    final changed =
                        await context.push<bool>('/admin/teachers/${t.id}');
                    if (changed == true) {
                      ref.invalidate(teachersListProvider);
                    }
                  },
                ),
                AdminRowAction<TeacherModel>(
                  label: 'Edit',
                  icon: Icons.edit_outlined,
                  onTap: (t) async {
                    final changed = await context
                        .push<bool>('/admin/teachers/${t.id}/edit');
                    if (changed == true) {
                      ref.invalidate(teachersListProvider);
                    }
                  },
                ),
              ],
              emptyTitle: 'No teachers found',
              emptySubtitle: 'Try adjusting your search or add a new teacher.',
              emptyActionLabel: 'Add Teacher',
              onEmptyAction: () async {
                final created =
                    await context.push<bool>('/admin/teachers/create');
                if (created == true) ref.invalidate(teachersListProvider);
              },
            );
          },
        ),
      ],
    );
  }
}
