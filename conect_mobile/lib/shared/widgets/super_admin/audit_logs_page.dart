import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../../../../core/network/dio_client.dart';

// ─── Provider for Audit Logs ───
final auditLogsProvider = FutureProvider<List<dynamic>>((ref) async {
  final res = await DioClient.instance.client.get('/audit-logs');
  return res.data as List;
});

class AuditLogsPage extends ConsumerWidget {
  const AuditLogsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(auditLogsProvider);

    // ✅ Removed Scaffold to use SuperAdminShell header
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Audit Logs & Activity',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: SuperAdminTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Track all administrative actions across the platform.',
            style: TextStyle(color: SuperAdminTheme.textMuted),
          ),
          const SizedBox(height: 24),
          logsAsync.when(
            loading: () => const Center(
                child: Padding(
                    padding: EdgeInsets.all(48),
                    child: CircularProgressIndicator(
                        color: SuperAdminTheme.maroonPrimary))),
            error: (e, _) => Center(child: Text('Error loading logs: $e')),
            data: (logs) {
              if (logs.isEmpty) {
                return const Center(
                    child: Text('No activity recorded yet.',
                        style: TextStyle(color: SuperAdminTheme.textMuted)));
              }

              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SuperAdminTheme.border),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: logs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final log = logs[index];
                    final date = DateTime.parse(log['createdAt']);
                    final isMobile = MediaQuery.of(context).size.width < 768;

                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: SuperAdminTheme.maroonPrimary
                                  .withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.history,
                                color: SuperAdminTheme.maroonPrimary, size: 20),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  log['action'].toString().replaceAll('_', ' '),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Entity: ${log['entity']} (ID: ${log['entityId'] ?? 'N/A'})',
                                  style: const TextStyle(
                                      color: SuperAdminTheme.textMuted,
                                      fontSize: 12),
                                ),
                                if (log['details'] != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    log['details'],
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                                if (isMobile) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    DateFormat('MMM dd, hh:mm a').format(date),
                                    style: const TextStyle(
                                        color: SuperAdminTheme.textMuted,
                                        fontSize: 11),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (!isMobile) ...[
                            Text(
                              DateFormat('MMM dd, hh:mm a').format(date),
                              style: const TextStyle(
                                  color: SuperAdminTheme.textMuted,
                                  fontSize: 11),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
