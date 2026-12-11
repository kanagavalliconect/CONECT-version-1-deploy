import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/theme_tokens.dart';

final reportDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, id) async {
  final res =
      await DioClient.instance.client.get('/admin/moderation/reports/$id');
  return res.data as Map<String, dynamic>;
});

class ModerationReportDetailPage extends ConsumerWidget {
  final String reportId;
  const ModerationReportDetailPage({super.key, required this.reportId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(reportDetailProvider(reportId));

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        title: const Text('Report Detail'),
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (data) {
          final r = data['report'] ?? {};
          final post = r['post'] ?? {};
          final author = post['author'] ?? {};
          final related = (data['relatedReports'] as List?) ?? [];

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Post content
                _section(t, 'Post Content', [
                  Text((post['content'] ?? '').toString(),
                      style: TextStyle(fontSize: 14, color: t.textPrimary)),
                ]),

                // Author info
                _section(t, 'Post Author', [
                  _row('Name', (author['name'] ?? '-').toString()),
                  _row('Email', (author['email'] ?? '-').toString()),
                  _row('Role', (author['role'] ?? '-').toString()),
                  _row('Phone', (author['phone'] ?? 'N/A').toString()),
                ]),

                // Report info
                _section(t, 'This Report', [
                  _row('Reason',
                      (r['reason'] ?? '').toString().replaceAll('_', ' ')),
                  _row('Details', (r['details'] ?? 'None').toString()),
                  _row('Reference', (r['referenceId'] ?? '').toString()),
                  _row('Severity', (r['severity'] ?? 'LOW').toString()),
                  _row('Total Reports', '${post['_count']?['reports'] ?? 1}'),
                ]),

                // Other reports on same post
                if (related.isNotEmpty)
                  _section(t, 'Other Reports (${related.length})', [
                    ...related.map((rr) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                              '• ${rr['reason']?.toString().replaceAll('_', ' ')} — ${rr['status']}',
                              style:
                                  TextStyle(fontSize: 12, color: t.textMuted)),
                        )),
                  ]),

                const SizedBox(height: 24),
                Text('Actions',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: t.textPrimary)),
                const SizedBox(height: 12),

                // Action buttons
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _actionBtn(ref, context, t, 'Hide Post', t.warning,
                        () => _confirmAction(ref, context, 'HIDE', t)),
                    _actionBtn(ref, context, t, 'Remove Post', t.danger,
                        () => _confirmAction(ref, context, 'REMOVE', t)),
                    _actionBtn(ref, context, t, 'Restore Post', t.success,
                        () => _confirmAction(ref, context, 'RESTORE', t)),
                    _actionBtn(ref, context, t, 'Warn Author', t.accent,
                        () => _confirmAction(ref, context, 'WARN', t)),
                    _actionBtn(
                        ref,
                        context,
                        t,
                        'Escalate to Super Admin',
                        t.danger,
                        () => _confirmAction(ref, context, 'ESCALATE', t)),
                    _actionBtn(ref, context, t, 'Dismiss Report', t.textMuted,
                        () => _confirmAction(ref, context, 'DISMISS', t)),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _section(dynamic t, String title, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: t.textPrimary)),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
                width: 100,
                child: Text(label,
                    style: const TextStyle(fontSize: 12, color: Colors.grey))),
            Expanded(child: Text(value, style: const TextStyle(fontSize: 12))),
          ],
        ),
      );

  Widget _actionBtn(WidgetRef ref, BuildContext context, dynamic t,
      String label, Color color, VoidCallback onTap) {
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(backgroundColor: color),
      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }

  Future<void> _confirmAction(
      WidgetRef ref, BuildContext context, String action, dynamic t) async {
    final noteCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Confirm: $action'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Are you sure you want to $action this report?'),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: t.primary),
            child: Text('Confirm $action'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await DioClient.instance.client.put(
        '/admin/moderation/reports/$reportId/action',
        data: {'action': action, 'note': noteCtrl.text.trim()},
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('$action successful'), backgroundColor: t.success),
        );
        context.pop();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e'), backgroundColor: t.danger),
        );
      }
    }
  }
}
