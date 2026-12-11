import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/settings_provider.dart';

class AuditLogPage extends ConsumerWidget {
  const AuditLogPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(auditLogProvider);

    return Scaffold(
      backgroundColor: t.background,
      body: RefreshIndicator(
        color: t.primary,
        onRefresh: () async => ref.invalidate(auditLogProvider),
        child: async.when(
          loading: () =>
              Center(child: CircularProgressIndicator(color: t.primary)),
          error: (e, _) =>
              Center(child: Text('$e', style: TextStyle(color: t.danger))),
          data: (page) {
            if (page.items.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 80),
                  Icon(Icons.history, size: 56, color: t.textMuted),
                  const SizedBox(height: 12),
                  Center(
                    child: Text('No audit records',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: t.textPrimary)),
                  ),
                ],
              );
            }
            final totalPages = (page.total / page.limit).ceil();
            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: page.items.length + 1,
              itemBuilder: (_, i) {
                if (i == page.items.length) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          onPressed: page.page <= 1
                              ? null
                              : () => ref
                                  .read(auditLogPageProvider.notifier)
                                  .state = page.page - 1,
                          icon: Icon(Icons.chevron_left, color: t.textPrimary),
                        ),
                        Text(
                            'Page ${page.page} of $totalPages Â· ${page.total} total',
                            style: TextStyle(fontSize: 12, color: t.textMuted)),
                        IconButton(
                          onPressed: page.page >= totalPages
                              ? null
                              : () => ref
                                  .read(auditLogPageProvider.notifier)
                                  .state = page.page + 1,
                          icon: Icon(Icons.chevron_right, color: t.textPrimary),
                        ),
                      ],
                    ),
                  );
                }
                final log = page.items[i];
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: t.border, width: 1.2),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: t.primary.withOpacity(0.1),
                        child: Icon(Icons.bolt, size: 14, color: t.primary),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(log.action,
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                    color: t.textPrimary)),
                            Text(
                              '${log.actorName}${log.actorRole.isNotEmpty ? ' (${log.actorRole})' : ''}',
                              style:
                                  TextStyle(fontSize: 10.5, color: t.textMuted),
                            ),
                            if (log.metadata != null)
                              Text(
                                log.metadata.toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 10,
                                    color: t.textMuted,
                                    fontStyle: FontStyle.italic),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        DateFormat.MMMd().add_Hm().format(log.createdAt),
                        style: TextStyle(fontSize: 10, color: t.textMuted),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
