import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../../core/network/dio_client.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../providers/managers_provider.dart';

class ManagerProfilePage extends ConsumerWidget {
  final String managerId;
  const ManagerProfilePage({super.key, required this.managerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final managerAsync = ref.watch(managerDetailProvider(managerId));

    return managerAsync.when(
      loading: () => const Center(
          child:
              CircularProgressIndicator(color: SuperAdminTheme.maroonPrimary)),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (manager) {
        return DefaultTabController(
          length: 4,
          child: Column(
            children: [
              // ─── Header Card ───
              Container(
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SuperAdminTheme.border),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor:
                          SuperAdminTheme.maroonPrimary.withOpacity(0.1),
                      child: Text(
                        (manager['name'] ?? '?')[0].toUpperCase(),
                        style: const TextStyle(
                            fontSize: 24,
                            color: SuperAdminTheme.maroonPrimary,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(manager['name'] ?? 'Manager',
                              style: const TextStyle(
                                  fontSize: 22, fontWeight: FontWeight.w800)),
                          Text(manager['email'] ?? '',
                              style: const TextStyle(
                                  color: SuperAdminTheme.textMuted)),
                          Text('ID: ${manager['id']}',
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: SuperAdminTheme.textMuted)),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        _StatusToggleButton(
                          managerId: managerId,
                          currentStatus: manager['status'] ?? 'ACTIVE',
                          onChanged: () {
                            // ignore: unused_result
                            ref.refresh(managerDetailProvider(managerId));
                          },
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () =>
                              context.push('/admin/managers/$managerId/edit'),
                          icon: const Icon(Icons.edit, size: 16),
                          label: const Text('Edit'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: SuperAdminTheme.maroonPrimary,
                            side: const BorderSide(
                                color: SuperAdminTheme.maroonPrimary),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: () =>
                              context.push('/admin/managers/$managerId/assign'),
                          icon: const Icon(Icons.school, size: 16),
                          label: const Text('Assign'),
                          style: FilledButton.styleFrom(
                              backgroundColor: SuperAdminTheme.maroonPrimary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // ─── Tabs ───
              Container(
                color: Colors.white,
                child: const TabBar(
                  labelColor: SuperAdminTheme.maroonPrimary,
                  unselectedLabelColor: SuperAdminTheme.textMuted,
                  indicatorColor: SuperAdminTheme.maroonPrimary,
                  isScrollable: true,
                  tabs: [
                    Tab(text: 'Overview'),
                    Tab(text: 'Assignment'),
                    Tab(text: 'Permissions'),
                    Tab(text: 'Activity'),
                  ],
                ),
              ),

              Expanded(
                child: TabBarView(
                  children: [
                    _buildOverview(manager),
                    _buildAssignment(manager),
                    _buildPermissions(manager, context),
                    _buildActivity(context, manager),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOverview(Map<String, dynamic> m) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: SuperAdminTheme.border)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Manager Information',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            _row('Name', m['name'] ?? 'N/A'),
            _row('Email', m['email'] ?? 'N/A'),
            _row('Phone', m['phone'] ?? 'N/A'),
            _row('Status', m['status'] ?? 'ACTIVE'),
            _row(
                'Created',
                m['createdAt'] != null
                    ? DateFormat('MMM dd, yyyy')
                        .format(DateTime.parse(m['createdAt']))
                    : 'N/A'),
            _row('Role', m['role'] ?? 'ADMIN'),
          ],
        ),
      ),
    );
  }

  Widget _buildAssignment(Map<String, dynamic> m) {
    final assignments = (m['managerAssignments'] as List?) ?? [];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: SuperAdminTheme.border)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Assignment History',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            if (assignments.isEmpty)
              const Text('No assignments yet',
                  style: TextStyle(color: SuperAdminTheme.textMuted)),
            ...assignments.map((a) {
              final school = a['school'] as Map?;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.apartment,
                    color: SuperAdminTheme.maroonPrimary),
                title: Text(school?['name'] ?? 'School'),
                subtitle: Text('${a['status']} • ${a['assignedAt']}'),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildActivity(BuildContext context, Map<String, dynamic> m) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Text('Recent Activity',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const Spacer(),
              FilledButton.icon(
                onPressed: () => GoRouter.of(context)
                    .push('/admin/managers/$managerId/activity'),
                icon: const Icon(Icons.open_in_new, size: 14),
                label: const Text('View Full Log'),
                style: FilledButton.styleFrom(
                    backgroundColor: SuperAdminTheme.maroonPrimary),
              ),
            ],
          ),
        ),
        // ... rest of the existing activity list
      ],
    );
  }

  Widget _buildPermissions(Map<String, dynamic> m, BuildContext context) {
    final perms = (m['managerPermissions'] as List?) ?? [];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: SuperAdminTheme.border)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Permissions',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const Spacer(),
                FilledButton.icon(
                  onPressed: () =>
                      context.push('/admin/managers/$managerId/permissions'),
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('Edit'),
                  style: FilledButton.styleFrom(
                      backgroundColor: SuperAdminTheme.maroonPrimary),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (perms.isEmpty)
              const Text('No permissions configured',
                  style: TextStyle(color: SuperAdminTheme.textMuted)),
            ...perms.map((p) => SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(p['moduleKey'] ?? 'Module'),
                  value: p['enabled'] == true,
                  activeColor: SuperAdminTheme.maroonPrimary,
                  onChanged: (_) {},
                )),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          SizedBox(
              width: 140,
              child: Text(label,
                  style: const TextStyle(
                      color: SuperAdminTheme.textMuted,
                      fontWeight: FontWeight.w600))),
          Expanded(
              child: Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}

class _StatusToggleButton extends ConsumerStatefulWidget {
  final String managerId;
  final String currentStatus;
  final VoidCallback onChanged;

  const _StatusToggleButton({
    required this.managerId,
    required this.currentStatus,
    required this.onChanged,
  });

  @override
  ConsumerState<_StatusToggleButton> createState() =>
      _StatusToggleButtonState();
}

class _StatusToggleButtonState extends ConsumerState<_StatusToggleButton> {
  bool _loading = false;

  Future<void> _toggle() async {
    final isActive = widget.currentStatus == 'ACTIVE';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isActive ? 'Deactivate Manager?' : 'Resume Manager?'),
        content: Text(isActive
            ? 'This manager will lose access to their institution until reactivated.'
            : 'This manager will regain access to their assigned institution.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor:
                  isActive ? SuperAdminTheme.danger : SuperAdminTheme.success,
            ),
            child: Text(isActive ? 'Deactivate' : 'Resume'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _loading = true);
    try {
      await DioClient.instance.client.patch(
        '/users/managers/${widget.managerId}/status',
        data: {'status': isActive ? 'INACTIVE' : 'ACTIVE'},
      );
      widget.onChanged();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isActive ? 'Manager deactivated' : 'Manager resumed'),
            backgroundColor: SuperAdminTheme.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed: $e'),
              backgroundColor: SuperAdminTheme.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isActive = widget.currentStatus == 'ACTIVE';
    return OutlinedButton.icon(
      onPressed: _loading ? null : _toggle,
      icon: _loading
          ? const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2))
          : Icon(isActive ? Icons.pause : Icons.play_arrow, size: 16),
      label: Text(isActive ? 'Deactivate' : 'Resume'),
      style: OutlinedButton.styleFrom(
        foregroundColor:
            isActive ? SuperAdminTheme.danger : SuperAdminTheme.success,
        side: BorderSide(
            color: isActive ? SuperAdminTheme.danger : SuperAdminTheme.success),
      ),
    );
  }
}
