import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../providers/managers_provider.dart';

class ManagersReportsPage extends ConsumerWidget {
  const ManagersReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(managerStatsProvider);
    final managersAsync = ref.watch(managersListProvider);
    final isMobile = MediaQuery.of(context).size.width < 768;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Manager Reports',
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: SuperAdminTheme.textPrimary),
          ),
          const SizedBox(height: 4),
          const Text(
            'Overview of manager distribution and assignments.',
            style: TextStyle(color: SuperAdminTheme.textMuted),
          ),
          const SizedBox(height: 24),
          statsAsync.when(
            loading: () => const Center(
                child: CircularProgressIndicator(
                    color: SuperAdminTheme.maroonPrimary)),
            error: (e, _) => Text('Error: $e'),
            data: (stats) {
              final cards = [
                _statCard('Total Managers', '${stats['total'] ?? 0}',
                    Icons.people, SuperAdminTheme.maroonPrimary),
                _statCard('Assigned', '${stats['assigned'] ?? 0}',
                    Icons.check_circle, SuperAdminTheme.success),
                _statCard('Unassigned', '${stats['unassigned'] ?? 0}',
                    Icons.warning, SuperAdminTheme.warning),
              ];

              if (isMobile) {
                return Column(
                  children: cards
                      .map((c) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: c,
                          ))
                      .toList(),
                );
              }

              return Row(
                children: cards
                    .map((c) => Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: c,
                          ),
                        ))
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 32),
          const Text('Manager Distribution',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          managersAsync.when(
            loading: () => const Center(
                child: CircularProgressIndicator(
                    color: SuperAdminTheme.maroonPrimary)),
            error: (e, _) => Text('Error: $e'),
            data: (managers) {
              final bySchool = <String, int>{};
              for (final m in managers) {
                final name = m.schoolName ?? 'Unassigned';
                bySchool[name] = (bySchool[name] ?? 0) + 1;
              }

              if (bySchool.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: SuperAdminTheme.border),
                  ),
                  child: const Center(
                    child: Text('No managers yet',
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
                  children: bySchool.entries
                      .map((e) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            decoration: const BoxDecoration(
                              border: Border(
                                  bottom: BorderSide(
                                      color: SuperAdminTheme.border)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    e.key,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  '${e.value} manager${e.value == 1 ? '' : 's'}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: SuperAdminTheme.maroonPrimary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ))
                      .toList(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SuperAdminTheme.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: color.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                      color: SuperAdminTheme.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
