import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../shared/widgets/admin/admin_ui.dart';
import '../providers/admin_analytics_provider.dart';

class AlertsCenterPage extends ConsumerWidget {
  const AlertsCenterPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(smartAlertsProvider);

    return AdminPage(
      onRefresh: () async => ref.invalidate(smartAlertsProvider),
      header: const AdminPageHeader(
        title: 'Action Center',
        subtitle: 'Prioritized items that need your attention',
        includeHome: false,
      ),
      children: [
        async.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => AdminErrorState(
            message: '$e',
            onRetry: () => ref.invalidate(smartAlertsProvider),
          ),
          data: (alerts) {
            if (alerts.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.check_circle_outline,
                          size: 48, color: t.success),
                      const SizedBox(height: 12),
                      Text('All caught up', style: AdminText.bodyStrong(t)),
                      const SizedBox(height: 4),
                      Text('No items need your attention right now',
                          style: AdminText.caption(t)),
                    ],
                  ),
                ),
              );
            }
            return Column(
              children: alerts.map((a) {
                final m = Map<String, dynamic>.from(a as Map);
                final priority = m['priority']?.toString() ?? 'LOW';
                final tone = priority == 'HIGH'
                    ? t.danger
                    : priority == 'MEDIUM'
                        ? t.warning
                        : t.primary;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(AdminSpacing.lg),
                  decoration: BoxDecoration(
                    color: tone.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(AdminRadius.card),
                    border: Border.all(color: tone.withOpacity(0.25)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: tone,
                          borderRadius: BorderRadius.circular(AdminRadius.pill),
                        ),
                        child: Text(priority,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m['title']?.toString() ?? '',
                                style: AdminText.bodyStrong(t)),
                            if (m['description'] != null)
                              Text(m['description'].toString(),
                                  style: AdminText.caption(t)),
                          ],
                        ),
                      ),
                      if (m['actionPath'] != null)
                        TextButton(
                          onPressed: () =>
                              context.push(m['actionPath'].toString()),
                          child: Text('Open',
                              style: TextStyle(color: t.primary, fontSize: 12)),
                        ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
