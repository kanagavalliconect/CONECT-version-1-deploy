import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../../../../core/network/dio_client.dart';
import '../../providers/managers_provider.dart';

class ManagersListPage extends ConsumerStatefulWidget {
  const ManagersListPage({super.key});

  @override
  ConsumerState<ManagersListPage> createState() => _ManagersListPageState();
}

class _ManagersListPageState extends ConsumerState<ManagersListPage> {
  String _search = '';
  final Set<String> _selected = {};
  bool _bulkLoading = false;

  Future<void> _exportCsv() async {
    try {
      final res =
          await DioClient.instance.client.get('/users/managers/export/csv');
      final csv = res.data['csv'] as String;

      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('CSV Export Ready'),
            content: SizedBox(
              width: 600,
              height: 300,
              child: SingleChildScrollView(
                child: SelectableText(csv,
                    style:
                        const TextStyle(fontFamily: 'monospace', fontSize: 12)),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close')),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Export failed: $e'),
              backgroundColor: SuperAdminTheme.danger),
        );
      }
    }
  }

  Future<void> _bulkStatus(String status) async {
    if (_selected.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
            '${status == 'ACTIVE' ? 'Activate' : 'Deactivate'} ${_selected.length} managers?'),
        content: Text(status == 'ACTIVE'
            ? 'They will regain access to their institutions.'
            : 'They will lose access until reactivated.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: status == 'ACTIVE'
                  ? SuperAdminTheme.success
                  : SuperAdminTheme.danger,
            ),
            child: Text(status == 'ACTIVE' ? 'Activate All' : 'Deactivate All'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _bulkLoading = true);
    try {
      await DioClient.instance.client
          .patch('/users/managers/bulk-status', data: {
        'ids': _selected.toList(),
        'status': status,
      });
      ref.invalidate(managersListProvider);
      if (mounted) {
        setState(() => _selected.clear());
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Bulk update successful'),
              backgroundColor: SuperAdminTheme.success),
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
      if (mounted) setState(() => _bulkLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final managersAsync = ref.watch(managersListProvider);
    final isMobile = MediaQuery.of(context).size.width < 768;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ─── Header ───
          if (isMobile)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Manager Management',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: SuperAdminTheme.textPrimary)),
                const SizedBox(height: 4),
                const Text(
                    'View and manage all institution managers across the platform.',
                    style: TextStyle(color: SuperAdminTheme.textMuted)),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _exportCsv,
                        icon: const Icon(Icons.download, size: 16),
                        label: const Text('Export CSV'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: SuperAdminTheme.maroonPrimary,
                          side: const BorderSide(
                              color: SuperAdminTheme.maroonPrimary),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => context.push('/admin/managers/create'),
                        style: FilledButton.styleFrom(
                          backgroundColor: SuperAdminTheme.maroonPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add Manager'),
                      ),
                    ),
                  ],
                ),
              ],
            )
          else
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Manager Management',
                          style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: SuperAdminTheme.textPrimary)),
                      SizedBox(height: 4),
                      Text(
                          'View and manage all institution managers across the platform.',
                          style: TextStyle(color: SuperAdminTheme.textMuted)),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _exportCsv,
                  icon: const Icon(Icons.download, size: 16),
                  label: const Text('Export CSV'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: SuperAdminTheme.maroonPrimary,
                    side:
                        const BorderSide(color: SuperAdminTheme.maroonPrimary),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 16),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: () => context.push('/admin/managers/create'),
                  style: FilledButton.styleFrom(
                    backgroundColor: SuperAdminTheme.maroonPrimary,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 16),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add Manager'),
                ),
              ],
            ),

          const SizedBox(height: 24),

          // ─── Search ───
          TextField(
            onChanged: (v) => setState(() => _search = v.toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Search by name or email...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: SuperAdminTheme.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: SuperAdminTheme.border),
              ),
            ),
          ),

          // ─── Bulk action bar ───
          if (_selected.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: SuperAdminTheme.maroonPrimary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: SuperAdminTheme.maroonPrimary.withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    Text('${_selected.length} selected',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: SuperAdminTheme.maroonPrimary)),
                    const Spacer(),
                    TextButton(
                      onPressed: () => setState(() => _selected.clear()),
                      child: const Text('Clear'),
                    ),
                    const SizedBox(width: 8),
                    _bulkLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : FilledButton.icon(
                            onPressed: () => _bulkStatus('ACTIVE'),
                            icon: const Icon(Icons.play_arrow, size: 16),
                            label: const Text('Activate'),
                            style: FilledButton.styleFrom(
                                backgroundColor: SuperAdminTheme.success),
                          ),
                    const SizedBox(width: 8),
                    _bulkLoading
                        ? const SizedBox.shrink()
                        : FilledButton.icon(
                            onPressed: () => _bulkStatus('INACTIVE'),
                            icon: const Icon(Icons.pause, size: 16),
                            label: const Text('Deactivate'),
                            style: FilledButton.styleFrom(
                                backgroundColor: SuperAdminTheme.danger),
                          ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 24),

          // ─── List ───
          managersAsync.when(
            loading: () => const Center(
                child: Padding(
              padding: EdgeInsets.all(48),
              child: CircularProgressIndicator(
                  color: SuperAdminTheme.maroonPrimary),
            )),
            error: (e, _) => Text('Error: $e'),
            data: (managers) {
              final filtered = managers
                  .where((m) =>
                      m.name.toLowerCase().contains(_search) ||
                      m.email.toLowerCase().contains(_search))
                  .toList();

              if (filtered.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(48),
                    child: Text('No managers found',
                        style: TextStyle(color: SuperAdminTheme.textMuted)),
                  ),
                );
              }

              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SuperAdminTheme.border),
                ),
                child: Column(
                  children:
                      filtered.map((m) => _row(m, context, isMobile)).toList(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _row(ManagerItem m, BuildContext context, bool isMobile) {
    final isSelected = _selected.contains(m.id);

    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: SuperAdminTheme.border)),
      ),
      child: InkWell(
        onTap: () => context.push('/admin/managers/${m.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Checkbox(
                          value: isSelected,
                          activeColor: SuperAdminTheme.maroonPrimary,
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _selected.add(m.id);
                            } else {
                              _selected.remove(m.id);
                            }
                          }),
                        ),
                        CircleAvatar(
                          backgroundColor:
                              SuperAdminTheme.maroonPrimary.withOpacity(0.1),
                          child: Text(
                              m.name.isNotEmpty ? m.name[0].toUpperCase() : '?',
                              style: const TextStyle(
                                  color: SuperAdminTheme.maroonPrimary,
                                  fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(m.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15)),
                              Text(m.email,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: SuperAdminTheme.textMuted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('Institution: ${m.schoolName ?? "Not Assigned"}'),
                    const SizedBox(height: 4),
                    Text(
                        'Joined: ${DateFormat('MMM dd, yyyy').format(m.createdAt)}',
                        style: const TextStyle(
                            fontSize: 12, color: SuperAdminTheme.textMuted)),
                  ],
                )
              : Row(
                  children: [
                    Checkbox(
                      value: isSelected,
                      activeColor: SuperAdminTheme.maroonPrimary,
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          _selected.add(m.id);
                        } else {
                          _selected.remove(m.id);
                        }
                      }),
                    ),
                    CircleAvatar(
                      backgroundColor:
                          SuperAdminTheme.maroonPrimary.withOpacity(0.1),
                      child: Text(
                          m.name.isNotEmpty ? m.name[0].toUpperCase() : '?',
                          style: const TextStyle(
                              color: SuperAdminTheme.maroonPrimary,
                              fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          Text(m.email,
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: SuperAdminTheme.textMuted)),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(m.schoolName ?? 'Not Assigned',
                          style: TextStyle(
                            color: m.schoolName == null
                                ? SuperAdminTheme.danger
                                : SuperAdminTheme.textPrimary,
                            fontStyle: m.schoolName == null
                                ? FontStyle.italic
                                : FontStyle.normal,
                          )),
                    ),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: (m.status == 'ACTIVE'
                                  ? SuperAdminTheme.success
                                  : SuperAdminTheme.textMuted)
                              .withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(m.status ?? 'ACTIVE',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                              color: m.status == 'ACTIVE'
                                  ? SuperAdminTheme.success
                                  : SuperAdminTheme.textMuted,
                            )),
                      ),
                    ),
                    Expanded(
                      child: Text(
                          DateFormat('MMM dd, yyyy').format(m.createdAt),
                          style: const TextStyle(
                              fontSize: 12, color: SuperAdminTheme.textMuted)),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
