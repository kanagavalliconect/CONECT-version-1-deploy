import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/super_admin_theme.dart';

final platformModStatsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final res =
      await DioClient.instance.client.get('/admin/super/moderation/stats');
  return res.data as Map<String, dynamic>;
});

class ModerationPlatformPage extends ConsumerWidget {
  const ModerationPlatformPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(platformModStatsProvider);

    return Container(
      color: SuperAdminTheme.background,
      child: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (s) => SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Platform Overview',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: SuperAdminTheme.textPrimary)),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _Kpi('Total Reports', s['totalReports'] ?? 0,
                      SuperAdminTheme.textPrimary),
                  _Kpi(
                      'Escalated', s['escalated'] ?? 0, SuperAdminTheme.danger),
                  _Kpi('Active Restrictions', s['activeRestrictions'] ?? 0,
                      SuperAdminTheme.warning),
                  _Kpi('Pending Appeals', s['pendingAppeals'] ?? 0,
                      SuperAdminTheme.warning),
                ],
              ),
              const SizedBox(height: 30),
              const Text('Quick Actions',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: SuperAdminTheme.textPrimary)),
              const SizedBox(height: 12),
              _QuickAction(
                'Review Escalated Reports',
                'Handle serious violations escalated by schools',
                Icons.priority_high,
                SuperAdminTheme.danger,
                () {},
              ),
              _QuickAction(
                'Manage User Restrictions',
                'View and lift active restrictions',
                Icons.block,
                SuperAdminTheme.warning,
                () {},
              ),
              _QuickAction(
                'Review Appeals',
                'Accept or reject user appeals',
                Icons.gavel,
                SuperAdminTheme.warning,
                () {},
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  const _Kpi(this.label, this.count, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 200,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$count',
              style: TextStyle(
                  fontSize: 24, fontWeight: FontWeight.w900, color: color)),
          Text(label,
              style: const TextStyle(
                  fontSize: 12, color: SuperAdminTheme.textMuted)),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _QuickAction(
      this.title, this.subtitle, this.icon, this.color, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: SuperAdminTheme.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 14)),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 12, color: SuperAdminTheme.textMuted)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: SuperAdminTheme.textMuted),
          ],
        ),
      ),
    );
  }
}
