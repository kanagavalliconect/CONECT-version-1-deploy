import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../providers/managers_provider.dart';

class AllAssignmentsPage extends ConsumerStatefulWidget {
  const AllAssignmentsPage({super.key});

  @override
  ConsumerState<AllAssignmentsPage> createState() => _AllAssignmentsPageState();
}

class _AllAssignmentsPageState extends ConsumerState<AllAssignmentsPage> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(allAssignmentsProvider);

    return dataAsync.when(
      loading: () => const Center(
          child:
              CircularProgressIndicator(color: SuperAdminTheme.maroonPrimary)),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (data) {
        final assignments = (data['assignments'] as List?) ?? [];
        final unassigned = (data['unassignedSchools'] as List?) ?? [];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Institution Assignments',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: SuperAdminTheme.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Manage which managers are assigned to which institutions.',
                    style: TextStyle(color: SuperAdminTheme.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                      value: 0, label: Text('All (${assignments.length})')),
                  ButtonSegment(
                      value: 1,
                      label: Text('Unassigned Schools (${unassigned.length})')),
                ],
                selected: {_tabIndex},
                onSelectionChanged: (s) => setState(() => _tabIndex = s.first),
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: SuperAdminTheme.maroonPrimary,
                  selectedForegroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: _tabIndex == 0
                    ? _buildAssignmentsList(assignments)
                    : _buildUnassignedList(unassigned),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAssignmentsList(List assignments) {
    if (assignments.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(
            child: Text('No assignments yet',
                style: TextStyle(color: SuperAdminTheme.textMuted))),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SuperAdminTheme.border),
      ),
      child: Column(
        children: assignments.map<Widget>((a) {
          final user = a['user'] as Map?;
          final school = a['school'] as Map?;
          final isActive = a['status'] == 'ACTIVE';

          return Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: SuperAdminTheme.border)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      SuperAdminTheme.maroonPrimary.withOpacity(0.1),
                  child: Text(
                    (user?['name'] ?? '?')[0].toUpperCase(),
                    style: const TextStyle(
                        color: SuperAdminTheme.maroonPrimary,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?['name'] ?? 'Manager',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(user?['email'] ?? '',
                          style: const TextStyle(
                              fontSize: 12, color: SuperAdminTheme.textMuted)),
                    ],
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(school?['name'] ?? 'School',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(
                          '${school?['code'] ?? ''} • ${school?['institutionType'] ?? ''}',
                          style: const TextStyle(
                              fontSize: 12, color: SuperAdminTheme.textMuted)),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isActive
                          ? SuperAdminTheme.success.withOpacity(0.1)
                          : SuperAdminTheme.textMuted.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      a['status'] ?? '',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: isActive
                            ? SuperAdminTheme.success
                            : SuperAdminTheme.textMuted,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    a['assignedAt'] != null
                        ? DateFormat('MMM dd, yyyy')
                            .format(DateTime.parse(a['assignedAt']))
                        : '',
                    style: const TextStyle(
                        fontSize: 12, color: SuperAdminTheme.textMuted),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_forward,
                      size: 18, color: SuperAdminTheme.textMuted),
                  onPressed: () =>
                      context.push('/admin/managers/${user?['id']}'),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildUnassignedList(List unassigned) {
    if (unassigned.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(
            child: Text('All schools have managers assigned 🎉',
                style: TextStyle(color: SuperAdminTheme.textMuted))),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SuperAdminTheme.border),
      ),
      child: Column(
        children: unassigned.map<Widget>((s) {
          return ListTile(
            leading:
                const Icon(Icons.warning_amber, color: SuperAdminTheme.warning),
            title: Text(s['name'] ?? 'School',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle:
                Text('${s['code'] ?? ''} • ${s['institutionType'] ?? ''}'),
            trailing: FilledButton.icon(
              onPressed: () => context.push('/admin/managers/create'),
              icon: const Icon(Icons.person_add, size: 16),
              label: const Text('Add Manager'),
              style: FilledButton.styleFrom(
                  backgroundColor: SuperAdminTheme.maroonPrimary),
            ),
          );
        }).toList(),
      ),
    );
  }
}
