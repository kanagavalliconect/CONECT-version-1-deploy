import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/theme_tokens.dart';

final moderationDashboardProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final res =
      await DioClient.instance.client.get('/admin/moderation/dashboard');
  return res.data as Map<String, dynamic>;
});

final reportsListProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, filter) async {
  final res = await DioClient.instance.client.get(
    '/admin/moderation/reports',
    queryParameters: filter.isEmpty ? {} : {'status': filter},
  );
  return (res.data['items'] as List)
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
});

class ModerationDashboardPage extends ConsumerStatefulWidget {
  const ModerationDashboardPage({super.key});
  @override
  ConsumerState<ModerationDashboardPage> createState() =>
      _ModerationDashboardPageState();
}

class _ModerationDashboardPageState
    extends ConsumerState<ModerationDashboardPage> {
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final statsAsync = ref.watch(moderationDashboardProvider);
    final reportsAsync = ref.watch(reportsListProvider(_filter));

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        title: const Text('Feed Moderation'),
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
      ),
      body: RefreshIndicator(
        color: t.primary,
        onRefresh: () async {
          ref.invalidate(moderationDashboardProvider);
          ref.invalidate(reportsListProvider(_filter));
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Stats row
              statsAsync.when(
                loading: () => const SizedBox(height: 80),
                error: (e, _) => Text('$e'),
                data: (s) => Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _StatCard('Pending', s['pending'] ?? 0, t.warning,
                        () => setState(() => _filter = 'PENDING')),
                    _StatCard('Under Review', s['underReview'] ?? 0, t.primary,
                        () => setState(() => _filter = 'UNDER_REVIEW')),
                    _StatCard('Escalated', s['escalated'] ?? 0, t.danger,
                        () => setState(() => _filter = 'ESCALATED')),
                    _StatCard('Resolved', s['resolved'] ?? 0, t.success,
                        () => setState(() => _filter = 'ACTION_TAKEN')),
                    _StatCard('Dismissed', s['dismissed'] ?? 0, t.textMuted,
                        () => setState(() => _filter = 'DISMISSED')),
                    _StatCard('All', s['total'] ?? 0, t.textPrimary,
                        () => setState(() => _filter = '')),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Reports list
              reportsAsync.when(
                loading: () => const Center(
                    child: Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator())),
                error: (e, _) => Text('$e', style: TextStyle(color: t.danger)),
                data: (reports) {
                  if (reports.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(40),
                        child: Text('No reports',
                            style: TextStyle(color: t.textMuted)),
                      ),
                    );
                  }
                  return Column(
                    children: reports.map((r) => _ReportTile(r, t)).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final VoidCallback onTap;
  const _StatCard(this.label, this.count, this.color, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 110,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$count',
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w900, color: color)),
            Text(label,
                style: TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }
}

class _ReportTile extends StatelessWidget {
  final Map<String, dynamic> r;
  final dynamic t;
  const _ReportTile(this.r, this.t);

  @override
  Widget build(BuildContext context) {
    final post = r['post'] ?? {};
    final status = (r['status'] ?? 'PENDING').toString();
    final reason = (r['reason'] ?? '').toString();

    return GestureDetector(
      onTap: () => context.push('/admin/moderation/reports/${r['id']}'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _statusColor(status, t).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(status.replaceAll('_', ' '),
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: _statusColor(status, t))),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: t.danger.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(reason.replaceAll('_', ' '),
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: t.danger)),
                ),
                const Spacer(),
                Text(
                    'Ref: ${(r['referenceId'] ?? '').toString().substring(0, 8)}',
                    style: TextStyle(fontSize: 10, color: t.textMuted)),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              (post['content'] ?? '').toString(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.person_outline, size: 12, color: t.textMuted),
                const SizedBox(width: 4),
                Text((post['author']?['name'] ?? '-').toString(),
                    style: TextStyle(fontSize: 11, color: t.textMuted)),
                const SizedBox(width: 12),
                Icon(Icons.schedule, size: 12, color: t.textMuted),
                const SizedBox(width: 4),
                Text(
                    DateFormat('MMM dd, HH:mm')
                        .format(DateTime.parse(r['createdAt'])),
                    style: TextStyle(fontSize: 11, color: t.textMuted)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(String s, dynamic t) {
    switch (s) {
      case 'PENDING':
        return t.warning;
      case 'UNDER_REVIEW':
        return t.primary;
      case 'ESCALATED':
        return t.danger;
      case 'ACTION_TAKEN':
        return t.success;
      case 'DISMISSED':
        return t.textMuted;
      default:
        return t.textMuted;
    }
  }
}
